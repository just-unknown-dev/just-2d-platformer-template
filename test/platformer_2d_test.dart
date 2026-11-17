// The 2D platformer, Mossfall Ruins (assets/scenes/platformer_2d.scene.json,
// made by tool/make_2d_level.dart): it loads the way the game loads it,
// holds what each of its parts is made of, and runs — Pip lands, runs, and
// every part of the level plays without a fault.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_di/just_di.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_inputs/testing.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';
import 'package:just_2d_platformer_template/game/boot/game_session.dart';
import 'package:just_2d_platformer_template/game/fx/ambient_particles.dart';
import 'package:just_2d_platformer_template/game/state/game_signals.dart';
import 'package:just_ui_editor/just_ui_editor.dart';

const _scene = 'platformer_2d';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('it is the first scene the game starts on', () async {
    expect((await SceneLoader.loadManifest()).first, _scene);
  });

  test('it loads from the asset bundle, every part in it', () async {
    final world = World()
      ..context.installAll(GameBoot.extensions)
      ..initialize();
    addTearDown(world.dispose);
    await SceneLoader.loadAsset(world, SceneAssets.pathFor(_scene));
    int count(List<Type> types) => world.query(types).length;

    expect(count([SpawnComponent]), 1);
    expect(count([LevelMapComponent]), 1);
    expect(count([CollectibleComponent]), greaterThan(80));
    expect(count([CheckpointComponent]), 4);
    expect(count([GoalComponent]), 1);
    expect(count([PatrolEnemyComponent]), greaterThanOrEqualTo(12));
    expect(count([Skeleton2DComponent]), 2, reason: 'the golems');
    expect(count([MovingPlatform2DComponent]), greaterThanOrEqualTo(4));
    expect(count([HingeJoint2DComponent]), greaterThan(15), reason: 'bridge, seesaw, wheel');
    expect(count([DistanceJoint2DComponent]), 2, reason: 'the swings');
    expect(count([MovingPlatform2DComponent]), greaterThanOrEqualTo(8), reason: 'with the paddles');
    expect(count([Light2DComponent]), greaterThan(8));
    expect(count([Lighting2DComponent]), 1);
    expect(count([TimelineTriggerComponent]), 3);
    expect(count([AmbientParticles2DComponent]), greaterThan(8));
    expect(count([ParallaxRectComponent]), greaterThan(10));
    expect(count([ScreenMaterialComponent]), 1);
    expect(count([CameraTargetGroupComponent]), 1);
  });

  group('played', () {
    late Engine engine;
    late GameSession session;
    late InputTester t;

    setUp(() async {
      engine = await GameBoot.boot();
      await JustGameUi.install(engine, read: (path) => File(path).readAsString());
      session = GameSession(engine: engine, signals: JustDi.get<GameSignals>());
      await session.start(sceneName: _scene);
      engine.start();
      t = InputTester(engine.input);
    });

    tearDown(() async {
      session.dispose();
      await engine.dispose();
    });

    void play(double seconds) {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        t.step();
        engine.world.update(1 / 60);
      }
    }

    Vector3 at(Entity e) => e.getComponent<TransformComponent>()!.position;

    test('Pip lands at the start, runs right and jumps twice', () {
      play(1);
      final pip = session.player!;
      expect(pip.getComponent<PlayerControlComponent>()!.isGrounded, isTrue);
      expect(at(pip).y, closeTo(-24, 4));

      final from = at(pip).x;
      t.keyDown(PhysicalKeyboardKey.keyD);
      play(0.8);
      t.keyUp(PhysicalKeyboardKey.keyD);
      expect(at(pip).x, greaterThan(from + 150));

      t.keyDown(PhysicalKeyboardKey.space);
      play(0.15);
      t.keyUp(PhysicalKeyboardKey.space);
      play(0.1);
      t.keyDown(PhysicalKeyboardKey.space);
      play(0.1);
      t.keyUp(PhysicalKeyboardKey.space);
      expect(pip.getComponent<PlayerControlComponent>()!.jumpsUsed, 2);
    });

    test('Pip walks across the rope bridge without a wetting', () {
      final pip = session.player!;
      var soaked = 0;
      final sub = engine.world.events.on<EntityDamagedEvent>((e) {
        // The water sends you back: a hit that respawns.
        if (e.entity == pip && e.respawn) soaked++;
      });
      addTearDown(sub.cancel);
      pip.getComponent<TransformComponent>()!.setPositionXY(2150, -40);
      play(1);
      t.keyDown(PhysicalKeyboardKey.keyD);
      // About 600 units at a run: from the near bank to the far one.
      play(1.7);
      t.keyUp(PhysicalKeyboardKey.keyD);
      play(0.5);
      expect(soaked, 0);
      expect(at(pip).x, greaterThan(2740), reason: 'over the river');
    });

    test('every part of the level plays: a few seconds at each checkpoint', () {
      final checkpoints = engine.world.query([CheckpointComponent]).toList()
        ..sort((a, b) => at(a).x.compareTo(at(b).x));
      final pip = session.player!;
      for (final c in checkpoints) {
        final p = c.getComponent<CheckpointComponent>()!.respawnPosition;
        pip.getComponent<TransformComponent>()!.setPositionXY(p.x, p.y);
        pip.getComponent<VelocityComponent>()?.setVelocityXY(0, 0);
        play(2.5);
        expect(pip.isAlive, isTrue);
        expect(
          pip.getComponent<PlayerControlComponent>()!.isGrounded,
          isTrue,
          reason: 'standing at the checkpoint at ${p.x}',
        );
      }
      // The particles have their emitters.
      expect(engine.world.query([ParticleEmitterComponent]), isNotEmpty);
    });
  });
}
