// The game's sound on the real audio plugin:
//   flutter test integration_test/audio_test.dart -d windows
// The 2D level plays its music from the start; Pip's run, jump and the
// coins he takes make their sounds; and by the mill the waterwheel whirrs.
// (What it sounds like is for ears: run the game.)
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:just_di/just_di.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_inputs/testing.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';
import 'package:just_2d_platformer_template/game/audio/game_audio.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';
import 'package:just_2d_platformer_template/game/boot/game_session.dart';
import 'package:just_2d_platformer_template/game/state/game_signals.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the 2D level sounds, and the play makes its sounds', (tester) async {
    final engine = (await tester.runAsync(GameBoot.boot))!;
    final session = GameSession(engine: engine, signals: JustDi.get<GameSignals>());
    await tester.runAsync(() => session.start(sceneName: 'platformer_2d'));
    final audio = engine.audio;
    expect(audio.isInitialized, isTrue, reason: 'the audio plugin started');
    final world = engine.world;
    final keys = InputTester(engine.input);

    // Steps the game as its loop would — fixed update, frame, the audio's
    // placing — at 60 a second, in real time, collecting what is heard.
    final heard = <String>{};
    var clock = 0.0;
    Future<void> play(int frames) => tester.runAsync(() async {
      for (var i = 0; i < frames; i++) {
        clock += 1 / 60;
        engine.input.update(clock);
        world.update(1 / 60);
        world.frame(1 / 60, 1);
        audio.update(dt: 1 / 60);
        heard.addAll(audio.debugActiveSfx.values);
        await Future<void>.delayed(const Duration(milliseconds: 16));
      }
    });

    await play(60); // Pip lands
    final music = world.findEntityByName('Music')!.getComponent<AudioStreamComponent>()!;
    expect(music.isPlaying, isTrue, reason: 'the music streams');

    // Run right, then jump.
    keys.keyDown(PhysicalKeyboardKey.keyD);
    await play(45);
    keys.keyDown(PhysicalKeyboardKey.space);
    await play(10);
    keys
      ..keyUp(PhysicalKeyboardKey.space)
      ..keyUp(PhysicalKeyboardKey.keyD);
    await play(60);

    // Over to the mill, by the waterwheel.
    session.player!.getComponent<TransformComponent>()!.setPositionXY(2760, -40);
    await play(90);
    final whirr = world.findEntityByName('Wheel Sound')!.getComponent<AudioSourceComponent>()!;
    expect(whirr.handle, isNotNull, reason: 'the waterwheel whirrs');
    expect(audio.isSfxPlaying(whirr.handle! as String), isTrue);

    final player = session.player!.getComponent<PlayerControlComponent>()!;
    // ignore: avoid_print
    print('AUDIO heard ${heard.map((p) => p.split('/').last).toList()..sort()}; '
        'player grounded ${player.isGrounded}, jumps used ${player.jumpsUsed}');
    expect(heard, contains(GameSounds.coin), reason: 'the coins on the way');
    expect(heard, contains(GameSounds.whirr));
    expect(heard.any(GameSounds.footsteps.contains), isTrue, reason: 'steps');
    expect(heard, contains(GameSounds.jump));

    await tester.runAsync(engine.dispose);
  });
}
