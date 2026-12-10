// The second 2D level, Tidewrack Cove (assets/scenes/cove_2d.scene.json,
// made by tool/make_cove_level.dart): it comes after the first level, loads
// the way the game loads it with every kind of 2-D bone work in it, and
// plays — the crane's arm follows its cargo, a tentacle reaches for Pip,
// a jellyfish bounces Pip up, and every part of it runs without a fault.

import 'dart:io';
import 'dart:math' as math;

import 'package:flutter_test/flutter_test.dart';
import 'package:just_di/just_di.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_inputs/testing.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';
import 'package:just_2d_platformer_template/game/boot/game_session.dart';
import 'package:just_2d_platformer_template/game/state/game_signals.dart';
import 'package:just_ui_editor/just_ui_editor.dart';

const _scene = 'cove_2d';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('it comes after the first level', () async {
    final scenes = await SceneLoader.loadManifest();
    expect(scenes.indexOf(_scene), scenes.indexOf('platformer_2d') + 1);
  });

  test('it loads from the asset bundle, its bones and all', () async {
    final world = World()
      ..context.installAll(GameBoot.extensions)
      ..initialize();
    addTearDown(world.dispose);
    await SceneLoader.loadAsset(world, SceneAssets.pathFor(_scene));
    int count(List<Type> types) => world.query(types).length;

    expect(count([SpawnComponent]), 1);
    expect(count([LevelMapComponent]), 1);
    expect(count([CollectibleComponent]), greaterThan(60));
    expect(count([CheckpointComponent]), 4);
    expect(count([GoalComponent]), 1);
    // Every crab, tentacle, kelp, jellyfish, lantern, gull, the crane and
    // the keeper is a skeleton.
    expect(count([Skeleton2DComponent]), greaterThan(25));
    expect(count([PatrolEnemyComponent, Skeleton2DComponent]), greaterThanOrEqualTo(8), reason: 'crabs');
    expect(count([ChainIK2DComponent]), 3, reason: 'tentacles');
    expect(count([TwoBoneIK2DComponent]), 1, reason: 'the crane');
    expect(count([LookAt2DComponent]), greaterThanOrEqualTo(6), reason: 'the keeper and the gulls');
    expect(count([FootPlacement2DComponent]), count([PatrolEnemyComponent, Skeleton2DComponent]) * 2, reason: 'each side of each crab');
    expect(count([SpringBones2DComponent]), 5, reason: 'jellyfish and ferry lanterns');
    expect(count([Socket2DComponent]), 3, reason: 'lights on bones');
    expect(count([CameraPlatformSnapComponent]), greaterThanOrEqualTo(3), reason: 'the main camera and the zones');
    final blue = world.query([Skeleton2DComponent]).where((e) => e.getComponent<Skeleton2DComponent>()!.skin.contains('blue'));
    expect(blue, isNotEmpty, reason: 'crabs wearing the blue skin');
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
    Entity named(String name) => engine.world.findEntityByName(name)!;

    /// Runs until every skeleton has read its file and atlas (real time:
    /// pictures decode off the test's clock).
    Future<void> skeletonsLoaded() async {
      final skeletons = [for (final e in engine.world.query([Skeleton2DComponent])) e.getComponent<Skeleton2DComponent>()!];
      for (var i = 0; i < 400 && skeletons.any((s) => s.instance == null); i++) {
        play(1 / 60);
        await Future<void>.delayed(const Duration(milliseconds: 5));
      }
      expect(skeletons.where((s) => s.instance == null), isEmpty);
    }

    /// The world position of [bone]'s tip on [entity]'s skeleton.
    Offset tipOf(Entity entity, String bone) {
      final skeleton = entity.getComponent<Skeleton2DComponent>()!;
      final instance = skeleton.instance!;
      final b = instance.data.boneIndex(bone);
      final w = instance.world;
      final len = instance.data.file.bones[b].length;
      final x = w[b * 6 + 4] + w[b * 6] * len, y = w[b * 6 + 5] + w[b * 6 + 2] * len;
      final p = at(entity);
      // scale is skeleton pixels per world unit.
      return Offset(p.x + x / skeleton.scale, p.y + y / skeleton.scale);
    }

    test('Pip lands at the start', () {
      play(1);
      final pip = session.player!;
      expect(pip.getComponent<PlayerControlComponent>()!.isGrounded, isTrue);
      expect(at(pip).y, closeTo(-24, 4));
    });

    test("the crane's arm keeps its end on the hook as the cargo goes", () async {
      await skeletonsLoaded();
      final crane = named('Crane'), hook = named('Crane Hook');
      final xs = <double>[];
      for (var i = 0; i < 6; i++) {
        play(0.7);
        final tip = tipOf(crane, 'jib');
        final h = at(hook);
        expect((tip - Offset(h.x, h.y)).distance, lessThan(12), reason: 'at ${h.x}');
        xs.add(h.x);
      }
      expect(xs.reduce(math.max) - xs.reduce(math.min), greaterThan(60), reason: 'the cargo moved');
    });

    test('a tentacle reaches for Pip when Pip comes near', () async {
      await skeletonsLoaded();
      final tentacle = engine.world.query([ChainIK2DComponent]).first;
      final base = at(tentacle);
      final pip = session.player!;
      double gap() {
        final tip = tipOf(tentacle, 't8');
        final p = at(pip);
        return (tip - Offset(p.x, p.y)).distance;
      }

      // Far off, then on the dry rock at the pool's edge.
      final edge = base.x - 160;
      pip.getComponent<TransformComponent>()!.setPositionXY(base.x - 600, -40);
      play(1.5);
      final swaying = tipOf(tentacle, 't8');
      final gapAt = (Offset(edge, -24) - swaying).distance;
      pip.getComponent<TransformComponent>()!.setPositionXY(edge, -40);
      play(1.5);
      expect(gap(), lessThan(gapAt - 20), reason: 'it curled toward Pip');
    });

    test('a jellyfish bounces Pip up', () {
      final jelly = engine.world.query([SpringBones2DComponent, PlatformComponent]).first;
      final pip = session.player!;
      final j = at(jelly);
      pip.getComponent<TransformComponent>()!.setPositionXY(j.x, j.y - 80);
      pip.getComponent<VelocityComponent>()?.setVelocityXY(0, 0);
      var fastest = 0.0;
      for (var i = 0; i < 60; i++) {
        play(1 / 60);
        fastest = math.min(fastest, pip.getComponent<VelocityComponent>()!.velocity.y);
      }
      expect(fastest, lessThan(-700), reason: 'thrown upward');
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
        expect(pip.getComponent<PlayerControlComponent>()!.isGrounded, isTrue, reason: 'standing at the checkpoint at ${p.x}');
      }
      expect(engine.world.query([ParticleEmitterComponent]), isNotEmpty);
    });
  });
}
