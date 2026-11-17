// End-to-end check that the template actually runs: a level builds, the player
// spawns, physics settles it onto the ground, and the rules fire.
//
// Deliberately does NOT assert the contents of assets/scenes — those files
// are the Level Designer's output and change every time anyone presses
// Ctrl+S, so pinning them would fail the suite whenever someone edits a
// level. They are only checked for "every scene loads, completely". Behaviour
// is tested against a fixture built right here, which nothing in the editor
// can change underneath it.

import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';

/// A world with the platformer systems registered, matching GameBoot's order.
({World world, Physics2DEngine physics}) buildWorld() {
  final physics = PhysicsEngineFactory.create2D()..initialize();
  physics.setGravity(0, 2200);

  final world = World()
    ..context.installAll(GameBoot.extensions)
    ..initialize();
  world
    ..addSystem(PlayerControlSystem())
    ..addSystem(MovingPlatform2DSystem())
    ..addSystem(Physics2DSystem(physics))
    ..addSystem(MovementSystem())
    ..addSystem(PlatformerGameplaySystem())
    ..addSystem(HealthSystem()..destroyOnDeath = false);

  return (world: world, physics: physics);
}

/// A slab of solid ground centred on [Offset(x, y)].
Entity ground(
  World world, {
  double x = 0,
  double y = 300,
  double width = 2000,
}) => world.createEntityWithComponents([
  TransformComponent(position: Vector3(x, y, 0)),
  Rectangle2DComponent(width: width, height: 80),
  RigidBody2DComponent(
    bodyType: Body2DType.static,
    lockRotation: true,
    friction: 0.2,
    restitution: 0,
  ),
  Collider2DComponent(size: Vector2(width, 80)),
  PlatformComponent(),
], name: 'Ground');

void step(World world, {int frames = 60}) {
  for (var i = 0; i < frames; i++) {
    world.update(1 / 60);
  }
}

void main() {
  group('the shipped levels', () {
    TestWidgetsFlutterBinding.ensureInitialized();

    test('every scene in the manifest loads from the asset bundle', () async {
      // Through rootBundle, as the shipped game does — so this also proves
      // pubspec.yaml actually ships the scenes, not just that the JSON parses.
      final scenes = await SceneLoader.loadManifest();
      expect(scenes, isNotEmpty);

      for (final name in scenes) {
        final (:world, :physics) = buildWorld();
        // Throws, naming the component, if the level holds anything no codec
        // is registered for.
        final entities = await SceneLoader.loadAsset(
          world,
          SceneAssets.pathFor(name),
        );
        expect(entities, isNotEmpty, reason: name);
        expect(
          world
              .query([SpawnComponent])
              .where(
                (e) =>
                    e.getComponent<SpawnComponent>()!.spawner ==
                    GameSpawners.player,
              ),
          isNotEmpty,
          reason: '$name has no player spawn point',
        );
        physics.dispose();
        world.dispose();
      }
    });

    test('a loaded level runs', () async {
      final (:world, :physics) = buildWorld();
      await SceneLoader.loadAsset(world, SceneAssets.pathFor('platformer_2d'));
      expect(() => step(world), returnsNormally);
      physics.dispose();
      world.dispose();
    });
  });

  group('gameplay', () {
    test('the player falls and comes to rest on the ground', () {
      final (:world, :physics) = buildWorld();
      ground(world);

      final player = GameBoot.spawnPlayer(world, const Offset(0, 0));
      final transform = player.getComponent<TransformComponent>()!;

      step(world, frames: 120);

      expect(
        player.getComponent<RigidBody2DComponent>()!.isGrounded,
        isTrue,
        reason: 'should have landed',
      );
      expect(transform.position.y, closeTo(236, 5), reason: 'resting on top');

      physics.dispose();
      world.dispose();
    });

    test('a spawned player can jump', () {
      final (:world, :physics) = buildWorld();
      ground(world);

      final player = GameBoot.spawnPlayer(world, const Offset(0, 0));
      final transform = player.getComponent<TransformComponent>()!;
      final input = player.getComponent<InputComponent>()!;

      step(world, frames: 120);
      final restingY = transform.position.y;

      input.setDown('jump', true);
      step(world, frames: 12);

      expect(
        transform.position.y,
        lessThan(restingY - 20),
        reason: 'jump should lift the player off the ground',
      );

      physics.dispose();
      world.dispose();
    });

    test('moving platforms travel along their paths', () {
      final (:world, :physics) = buildWorld();

      final platform = world.createEntityWithComponents([
        TransformComponent(position: Vector3(0, 100, 0)),
        VelocityComponent(),
        Rectangle2DComponent(width: 180, height: 28),
        RigidBody2DComponent(
          bodyType: Body2DType.kinematic,
          lockRotation: true,
          friction: 0.2,
        ),
        Collider2DComponent(size: Vector2(180, 28)),
        MovingPlatform2DComponent(
          waypoints: const [Offset(0, 100), Offset(400, 100)],
          speed: 130,
        ),
      ], name: 'MovingPlatform');

      final transform = platform.getComponent<TransformComponent>()!;
      step(world, frames: 60);

      expect(transform.position.x, greaterThan(50));

      physics.dispose();
      world.dispose();
    });

    test('teleporting the player takes effect — the respawn path', () {
      // The regression the physics work exists for: before setBodyTransform
      // reached native, this silently did nothing on desktop and mobile.
      final (:world, :physics) = buildWorld();
      ground(world);

      final player = GameBoot.spawnPlayer(world, const Offset(0, 0));
      final transform = player.getComponent<TransformComponent>()!;
      step(world, frames: 60);

      transform.setPositionXY(900, 100);
      player.getComponent<VelocityComponent>()!.setVelocityXY(0, 0);
      step(world, frames: 2);

      expect(transform.position.x, closeTo(900, 30));

      physics.dispose();
      world.dispose();
    });
  });
}
