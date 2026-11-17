// Screenshots of the template's levels, in a real window:
//
//     flutter test integration_test/level_shots_test.dart -d windows
//
// Each level is loaded once; Pip is set down at each spot in turn, the game
// runs a moment (the camera arrives, physics settles, particles fill the
// air) and the view is saved as a 1920 × 1080 PNG in build/shots/. For
// looking at a level after changing it, and for the README.

import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:just_di/just_di.dart';
import 'package:just_inputs/testing.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';
import 'package:just_2d_platformer_template/game/boot/game_session.dart';
import 'package:just_2d_platformer_template/game/state/game_signals.dart';

/// Where Pip is set down for a shot of the 2D level, and what it is called.
const _spots2D = [
  ('2d_01_start', 144.0, -40.0),
  ('2d_02_meadow', 1150.0, -330.0),
  ('2d_03_bridge', 2420.0, -60.0),
  ('2d_04_mill', 3200.0, -150.0),
  ('2d_05_cliff', 3760.0, -260.0),
  ('2d_06_cave', 4300.0, -130.0),
  ('2d_07_pit', 4640.0, -130.0),
  ('2d_08_cavern', 5150.0, -260.0),
  ('2d_09_ruins', 6250.0, -400.0),
  ('2d_10_temple', 7180.0, -490.0),
  ('2d_11_swings', 7760.0, -740.0),
  ('2d_12_shrine', 8800.0, -780.0),
];

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('the 2D level', (tester) async {
    tester.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    // No real pads: a controller lying on the desk must not play the shots.
    final engine = (await tester.runAsync(() => GameBoot.boot(gamepads: FakeGamepadSource())))!;
    final session = GameSession(engine: engine, signals: JustDi.get<GameSignals>());
    await tester.runAsync(() => session.start(sceneName: 'platformer_2d'));
    engine.start();

    final key = GlobalKey();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: RepaintBoundary(
          key: key,
          child: GameWidget(engine: engine, showFPS: false),
        ),
      ),
    );
    Future<void> run(double seconds) async {
      for (var i = 0; i < (seconds * 60).round(); i++) {
        await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 16)));
        await tester.pump(const Duration(milliseconds: 16));
      }
    }

    await run(1);
    final pip = session.player!;
    for (final (file, x, y) in _spots2D) {
      pip.getComponent<TransformComponent>()!.setPositionXY(x, y);
      pip.getComponent<VelocityComponent>()?.setVelocityXY(0, 0);
      await run(2.5);
      await _save(tester, key, file);
    }

    await tester.pumpWidget(const SizedBox());
    session.dispose();
    await tester.runAsync(engine.dispose);
  });
}

Future<void> _save(WidgetTester tester, GlobalKey key, String file) async {
  final boundary = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  final bytes = await tester.runAsync(() async {
    final image = await boundary.toImage();
    final data = await image.toByteData(format: ui.ImageByteFormat.png);
    image.dispose();
    return data!.buffer.asUint8List();
  });
  final out = File('build/shots/$file.png')..createSync(recursive: true);
  out.writeAsBytesSync(bytes!);
  // ignore: avoid_print
  print('SHOT ${out.path}');
}
