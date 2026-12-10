// Screenshots of the second level, Tidewrack Cove, in a real window:
//
//     flutter test integration_test/cove_shots_test.dart -d windows
//
// As level_shots_test.dart does for the first level: Pip is set down at each
// spot in turn, the game runs a moment and the view is saved as a
// 1920 × 1080 PNG in build/shots/.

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

/// Where Pip is set down for a shot of the cove, and what it is called.
const _spots = [
  ('cove_01_keeper', 200.0, -40.0),
  ('cove_02_crabs', 816.0, -100.0),
  ('cove_03_tidepool', 1110.0, -40.0),
  ('cove_04_crane', 2250.0, -40.0),
  ('cove_05_ferry', 2960.0, -40.0),
  ('cove_06_tentacles', 4150.0, -40.0),
  ('cove_07_jellyfish', 4500.0, -40.0),
  ('cove_08_cave_end', 5300.0, -40.0),
  ('cove_09_cliff', 6250.0, -230.0),
  ('cove_10_lighthouse', 7060.0, -420.0),
];

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Tidewrack Cove', (tester) async {
    tester.view
      ..physicalSize = const Size(1920, 1080)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);

    final engine = (await tester.runAsync(() => GameBoot.boot(gamepads: FakeGamepadSource())))!;
    final session = GameSession(engine: engine, signals: JustDi.get<GameSignals>());
    await tester.runAsync(() => session.start(sceneName: 'cove_2d'));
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
    for (final (file, x, y) in _spots) {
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
