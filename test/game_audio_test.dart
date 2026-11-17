// The game's sound: what the 2D level plays (the music, the waterwheel's
// whirr), and the sounds the play makes (GameAudioSystem) — jumps, a jump
// in the air, landings, steps, coins, bounces, a hurt, the level's end.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_inputs/testing.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';
import 'package:just_2d_platformer_template/game/audio/game_audio.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';

/// What was played, and nothing heard.
typedef _Played = ({String path, double volume, double pitch, Audio3DPosition? at});

class _RecordingAudio extends AudioEngine {
  final List<_Played> played = [];

  @override
  Future<void> preload(List<String> paths) async {}

  @override
  Future<String?> playSfx(
    String path, {
    double volume = 1.0,
    bool loop = false,
    double pan = 0.0,
    double pitch = 1.0,
    double speed = 1.0,
    List<AudioEffect> effects = const [],
    Audio3DPosition? position3D,
    Audio3DSettings settings3D = const Audio3DSettings(),
    AudioChannel channel = AudioChannel.sfx,
  }) async {
    played.add((path: path, volume: volume, pitch: pitch, at: position3D));
    return 'sfx-${played.length}';
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('platformer_2d', () {
    late Engine engine;
    setUp(() async {
      engine = Engine(config: GameBoot.config);
      addTearDown(engine.dispose);
      await engine.initialize();
      await SceneLoader.loadAsset(engine.world, SceneAssets.pathFor('platformer_2d'));
    });

    test('plays music, heard the same everywhere', () {
      final music = engine.world.findEntityByName('Music')!.getComponent<AudioStreamComponent>()!;
      expect((music.path, music.loop), (GameSounds.music, true));
    });

    test('the waterwheel whirrs where it is, in pixels', () {
      final whirr = engine.world.findEntityByName('Wheel Sound')!.getComponent<AudioSourceComponent>()!;
      expect((whirr.clipPath, whirr.loop, whirr.is3D), (GameSounds.whirr, true, true));
      expect(whirr.maxDistance, greaterThan(500), reason: 'a 2-D level is measured in pixels');
    });

    test('no listener: the camera hears', () {
      expect(engine.world.query([AudioListenerComponent]), isEmpty);
    });
  });

  test('every sound the game names is a file it ships', () {
    for (final path in [...GameSounds.all, GameSounds.whirr, GameSounds.music]) {
      expect(File(path).existsSync(), isTrue, reason: '$path (dart run tool/make_sounds.dart)');
    }
    expect(File('pubspec.yaml').readAsStringSync(), contains('- assets/audio/'));
  });

  test('the booted game runs GameAudioSystem', () async {
    final pads = FakeGamepadSource();
    addTearDown(pads.dispose);
    final engine = await GameBoot.boot(gamepads: pads);
    addTearDown(engine.dispose);
    expect(engine.world.systems.whereType<GameAudioSystem>(), hasLength(1));
  });

  group('GameAudioSystem', () {
    late World world;
    late _RecordingAudio audio;
    late Entity player;
    late PlayerControlComponent control;
    late RigidBody2DComponent body;

    setUp(() {
      audio = _RecordingAudio();
      world = World()..initialize();
      addTearDown(world.dispose);
      world.addSystem(GameAudioSystem(audio));
      control = PlayerControlComponent();
      body = RigidBody2DComponent();
      player = world.createEntityWithComponents([TransformComponent(position: Vector3(100, 50, 0)), control, body]);
    });

    void step([int count = 1]) {
      for (var i = 0; i < count; i++) {
        world.update(1 / 60);
        control.justLanded = false;
      }
    }

    Iterable<String> paths() => audio.played.map((p) => p.path);

    test('a jump, then one in the air, each heard once', () {
      step();
      control.jumpsUsed = 1;
      step(3);
      control.jumpsUsed = 2;
      step(3);
      expect(paths(), [GameSounds.jump, GameSounds.doubleJump]);
      expect(audio.played.every((p) => p.at == null), isTrue, reason: 'the player hears itself flat');
    });

    test('a landing as loud as the fall; a hop is quiet', () {
      body.linearVelocity = const Offset(0, 1200);
      step();
      body.linearVelocity = Offset.zero;
      control
        ..isGrounded = true
        ..justLanded = true;
      world.update(1 / 60);
      expect(paths(), [GameSounds.land]);
      expect(audio.played.single.volume, closeTo(0.75, 1e-9));

      control.isGrounded = false;
      body.linearVelocity = const Offset(0, 100);
      step();
      control
        ..isGrounded = true
        ..justLanded = true;
      world.update(1 / 60);
      expect(paths(), hasLength(1), reason: 'slower than a landing');
    });

    test('running makes steps, never the same twice running', () {
      control.isGrounded = true;
      body.linearVelocity = const Offset(420, 0);
      step(60); // 420 px
      final steps = audio.played.where((p) => GameSounds.footsteps.contains(p.path)).toList();
      // The first soon after setting off, then every 126 px.
      expect(steps, hasLength(3));
      for (var i = 1; i < steps.length; i++) {
        expect(steps[i].path, isNot(steps[i - 1].path));
      }
    });

    test('a coin where it was taken; a hurt and the level\'s end flat', () {
      final coin = world.createEntityWithComponents([TransformComponent(position: Vector3(-300, 20, 0))]);
      world.events.fire(CollectiblePickedUpEvent(collectibleEntity: coin, collectorEntity: player, kind: 'coin', value: 1));
      world.events.fire(EntityDamagedEvent(entity: player, amount: 1));
      world.events.fire(LevelCompletedEvent(goalEntity: coin, playerEntity: player));
      expect(paths(), [GameSounds.coin, GameSounds.hurt, GameSounds.levelComplete]);
      expect([audio.played.first.at!.x, audio.played.first.at!.y], [-300, 20]);
      expect(audio.played[1].at, isNull);
      expect(audio.played[2].at, isNull);
    });

    test('balls bounce as hard as they hit, where they hit — not the player', () {
      final ball = world.createEntityWithComponents([TransformComponent(), RigidBody2DComponent()]);
      final floor = world.createEntityWithComponents([TransformComponent(), RigidBody2DComponent(bodyType: Body2DType.static)]);
      ball.getComponent<RigidBody2DComponent>()!.linearVelocity = const Offset(0, 620);
      step(); // how fast it came in
      CollisionEnter2DEvent hit(Entity a) =>
          CollisionEnter2DEvent(entityA: a, entityB: floor, point: const Offset(40, 240), normal: const Offset(0, 1));
      world.events.fire(hit(ball));
      world.events.fire(hit(ball)); // settling at once: no rattle
      world.events.fire(hit(player)); // the player's own landing: heard as a landing
      final bounces = audio.played.where((p) => p.path == GameSounds.bounce).toList();
      expect(bounces, hasLength(1));
      expect(bounces.single.volume, closeTo(0.5, 1e-9));
      expect([bounces.single.at!.x, bounces.single.at!.y], [40, 240]);
    });
  });
}
