import 'package:flutter/painting.dart';
import 'package:just_di/just_di.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';

import '../audio/game_audio.dart';
import '../enemies/skeleton_enemies.dart';
import '../enemies/skeleton_hitbox_system.dart';
import '../fx/ambient_particles.dart';
import '../fx/hit_flash.dart';
import '../fx/level_effects.dart';
import '../input/game_input.dart';
import '../state/game_signals.dart';
import '../store_extensions.g.dart';
import 'game_extension.dart';
import 'collision_layers.dart';

export 'collision_layers.dart';

/// Brings up the engine and registers the systems the platformer needs.
///
/// Shared by both entry points so the game and the editor run **the same**
/// world. A level authored in the editor behaves identically when shipped
/// because there is only one definition of what the world contains.
abstract final class GameBoot {
  /// Makes and initialises an engine, registers systems and services, and
  /// returns it. Each call makes a new engine; the caller disposes it.
  ///
  /// [gamepads] replaces the real pads — for tests.
  static Future<Engine> boot({GamepadSource? gamepads}) async {
    final engine = Engine(config: config);
    await engine.initialize();

    _registerServices(engine);
    _configurePhysics(engine);
    await GameInput.install(engine, gamepads: gamepads);
    registerSystems(engine);

    return engine;
  }

  static void _registerServices(Engine engine) {
    // Reset first: a hot restart re-runs boot() against a container that still
    // holds the previous run's instances, and a stale Engine reference there
    // is far harder to diagnose than a missing one.
    JustDi.reset();
    // Separate statements, not a cascade: JustDi's members are static, so a
    // cascade would be operating on the Type rather than on a container.
    JustDi.registerSingleton<Engine>(engine);
    JustDi.registerSingleton<GameSignals>(GameSignals());
    JustDi.registerLazySingleton<InputService>(() => engine.input);
  }

  /// What the game teaches its engine: every component a level can contain
  /// (the engine's own are always there), with the kit's migrations,
  /// animator bindings and collision kinds.
  ///
  /// A level that uses a component with no definition refuses to load,
  /// naming it — so a game that adds its own components adds an extension
  /// for them here.
  ///
  /// [storeExtensions] is what the installed Asset Store items teach the
  /// engine (lib/game/store_extensions.g.dart, generated from
  /// just_store.lock.json): out of the box the platformer kit's components
  /// and the interface's world-space text and buttons.
  static const extensions = <ContextExtension>[
    ...storeExtensions,
    // The game's own: its components (ambient particles) and the animator
    // bindings its graphs read (`jumpsUsed`).
    GameExtension.extension,
  ];

  /// How the game's engine is built: what it knows ([extensions]) and the
  /// engine's standard systems — input, physics, movement, audio,
  /// rendering, sprites, level maps and their collision, cameras — which
  /// [registerSystems] adds the game's own to.
  static const config = EngineConfig(
    extensions: extensions,
    defaultSystems: DefaultSystems.all,
  );

  static void _configurePhysics(Engine engine) {
    // The physics package is calibrated at 1 unit = 1 cm, so its 981 default
    // is real-world gravity — accurate, and far too floaty for a platformer.
    // Roughly 2200 gives the snappier arc the genre expects. Tune this before
    // tuning jump height: gravity sets the character's whole sense of weight.
    engine.physics.setGravity(0, 2200);
  }

  /// The game's own systems, made for [engine] — what [registerSystems] adds
  /// to the engine's standard ones. A system the game adds goes here.
  static List<System> systems(Engine engine) {
    // Every system that draws in world space gets this camera — the
    // standard render and physics systems already have it. The checkpoint
    // system draws debug outlines, and without it those land in the wrong
    // place.
    final camera = engine.camera.mainCamera;
    return [
      // The kit's systems (player control, platforms, enemies, camera
      // zones, parallax) come from the kit itself, so a new kit system is
      // not a boot edit here.
      ...PlatformerKit.systems(
        physics: engine.physics,
        camera: camera,
        moveAction: GameActions.move,
        jumpAction: GameActions.jump,
      ),
      HealthSystem()..destroyOnDeath = false,
      CheckpointSystem(camera: camera),
      // The play's sounds: steps, jumps, landings, coins, bounces, …
      GameAudioSystem(engine.audio),
      // A player hit flashes white.
      HitFlashSystem(),
      // Golems slam, flinch and fall limp; a slam shakes the camera.
      SkeletonEnemySystem(brain: engine.camera.brain),
      // A skeleton's hitboxes hurt: a crab's snapping claws, a tentacle's
      // tip.
      SkeletonHitboxSystem(),
      // Particles: the engine's emitters, the level's ambient patches
      // (fireflies, spray, leaves …) and the bursts and lamps the level's
      // events set off.
      ParticleSystem(),
      AmbientParticles2DSystem(),
      LevelEffects2DSystem(),
    ];
  }

  /// Adds the game's own systems ([systems]) to the engine's standard ones
  /// ([config]'s `defaultSystems`, added as the engine initialized).
  ///
  /// Priorities decide execution order, not registration order.
  static void registerSystems(Engine engine) =>
      systems(engine).forEach(engine.world.addSystem);

  /// Adds those of [systems] whose kind the engine's world does not have
  /// yet. The editor calls this after a hot reload, so a system just added
  /// to the game runs without a restart; one already there keeps running,
  /// state and all — a changed constructor argument needs a hot restart.
  static void addMissingSystems(Engine engine) {
    final running = {for (final s in engine.world.systems) s.runtimeType};
    for (final system in systems(engine)) {
      if (!running.contains(system.runtimeType)) {
        engine.world.addSystem(system);
      }
    }
  }

  /// Builds player [playerIndex]'s character at [position] — player 1 by
  /// default.
  ///
  /// The [GameSpawners.player] spawner calls this, so the editor's Play
  /// button and the shipped game create the same character from the same
  /// code. Every player is tagged `player` ([PlatformerTags.player]): the
  /// camera group, the checkpoints and the enemies find them all by it.
  static Entity spawnPlayer(
    World world,
    Offset position, {
    int playerIndex = 0,
  }) {
    return world.createEntityWithComponents([
      TransformComponent(position: Vector3(position.dx, position.dy, 0)),
      VelocityComponent(),
      // Pip, drawn and animated in the editor's Sprite Studio: the sheet
      // and its atlas are what Save exports beside assets/sprites/pip.jsprite.
      SpriteAnimationComponent(
        atlasPath: 'assets/sprites/pip.json',
        // Player 1 as drawn; the others in their colour.
        tint: playerIndex == 0 ? null : GamePlayers.colour(playerIndex),
      ),
      // Which clip plays is the graph's business, not this file's: it reads
      // the character's speed and whether it is on the ground through
      // bindings, so there is no animation code in the game.
      AnimatorComponent(
        graphPath: 'assets/animators/pip.animator.json',
        faceVelocity: true,
      ),
      RigidBody2DComponent(
        mass: 1,
        // What the movement is tuned on.
        friction: 0.2,
        restitution: 0,
        linearDamping: 0,
        angularDamping: 0,
        // Without this the player topples over the moment a corner catches on
        // scenery, which looks like a bug and plays like one.
        lockRotation: true,
        // The Player collision layer (assets/project/physics.json).
        layer: CollisionLayers.player,
      ),
      // Rounded corners slide over the seam where a ramp's top tile meets
      // the ground beside it; a sharp corner catches on that buried edge.
      Collider2DComponent(size: Vector2(32, 48), cornerRadius: 4),
      // Two jumps: the second rolls (Pip's `double_jump` clip).
      PlayerControlComponent(maxJumps: 2),
      // Whose input moves it: InputSystem copies that player's actions in.
      InputComponent(playerIndex: playerIndex),
      HealthComponent(maxHealth: 3),
      // Drawn through a 2-D material whose flash HitFlashSystem turns up
      // when they are hit; its colour is the material file's.
      Material2DComponent(material: HitFlashSystem.material),
      TagComponent(PlatformerTags.player),
      LayerComponent(layer: LevelLayers.main, zOrder: 10),
    ], name: playerIndex == 0 ? 'Player' : 'Player${playerIndex + 1}');
  }

  /// What a level's spawn points can create.
  ///
  /// The editor's Play button spawns from these, so play-testing creates
  /// exactly the player the shipped game does. The editor also offers them
  /// in a spawn point's "Spawns" field, and learns from [Spawner.tags] that
  /// what the player spawner makes is tagged `player` — so a camera
  /// following that tag is not a mistake, though no player is in the level.
  static List<Spawner> get spawners => [
    Spawner(
      id: GameSpawners.player,
      label: 'Player',
      description: 'Player 1 starts here; players who join stand beside them.',
      tags: const {PlatformerTags.player},
      spawn: (world, spawnPoint) {
        final transform = spawnPoint.getComponent<TransformComponent>();
        return spawnPlayer(
          world,
          transform == null
              ? Offset.zero
              : Offset(transform.position.x, transform.position.y),
        );
      },
    ),
  ];
}

/// The ids of the game's [Spawner]s, as a level's spawn points name them.
abstract final class GameSpawners {
  /// Where the players start.
  static const String player = 'player';
}
