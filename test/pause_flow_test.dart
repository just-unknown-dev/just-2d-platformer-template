// Pausing through the pause action, and back: the game's flow between
// playing and its menus, on the game's own screens.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_inputs/testing.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';
import 'package:just_ui_editor/just_ui_editor.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';
import 'package:just_2d_platformer_template/game/boot/game_session.dart';
import 'package:just_2d_platformer_template/game/flow/game_flow_plugin.dart';
import 'package:just_2d_platformer_template/game/input/game_input.dart';
import 'package:just_2d_platformer_template/game/state/game_signals.dart';

typedef K = PhysicalKeyboardKey;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Engine engine;
  late GameSignals signals;
  late GameSession session;
  late InputTester t;
  late FakeGamepadSource pads;

  setUp(() async {
    engine = Engine();
    addTearDown(engine.dispose);
    await engine.initialize();
    pads = FakeGamepadSource();
    await GameInput.install(engine, gamepads: pads);
    engine.context.installAll(GameBoot.extensions);
    await SceneLoader.loadAsset(
      engine.world,
      SceneAssets.pathFor('platformer_2d'),
    );
    // The game's screens, from assets/ui/, answering `ui.push` and
    // `ui.back` — with nothing on screen, as in a headless run.
    await JustGameUi.install(engine, read: (path) => File(path).readAsString());
    signals = GameSignals();
    session = GameSession(engine: engine, signals: signals);
    await engine.plugins.register(GameFlowPlugin(session: session));
    engine.start();
    t = InputTester(engine.input);
  });

  tearDown(() {
    signals.dispose();
    pads.dispose();
  });

  bool pauseOpen() => JustGameUi.of(engine)!.screens.isOpen('Pause');

  /// One frame: input moves, then the plugins.
  void frame([double dt = 1 / 60]) {
    t.step(dt);
    engine.plugins.update(dt);
  }

  test(
    'Escape pauses and opens the pause menu; again closes it and plays on',
    () {
      t.keyDown(K.escape);
      frame();
      expect(engine.isPaused, isTrue);
      expect(pauseOpen(), isTrue);

      t.keyUp(K.escape);
      frame();
      expect(engine.isPaused, isTrue, reason: 'it stays paused');

      t.keyDown(K.escape);
      frame();
      expect(pauseOpen(), isFalse);
      frame();
      expect(engine.isPaused, isFalse);
    },
  );

  test('closed any other way — its Resume button — the game resumes', () {
    t.tap(K.escape);
    engine.plugins.update(1 / 60);
    expect(engine.isPaused, isTrue);
    UiActions.of(engine.context)
        .run(const UiAction('ui.back'), UiActionContext(world: engine.world));
    frame();
    expect(engine.isPaused, isFalse);
  });

  test('a pad\'s Start does the same', () {
    pads.connect('p');
    pads.press('p', GamepadControls.buttonIndex['start']!);
    frame();
    expect(engine.isPaused, isTrue);
    pads.release('p');
    frame();
    pads.press('p', GamepadControls.buttonIndex['start']!);
    frame();
    frame();
    expect(engine.isPaused, isFalse);
  });

  test('once there are players, a pad nobody has cannot pause', () {
    engine.input.players.start();
    t.tap(K.keyD); // player 1, on the keyboard
    pads.connect('p');
    pads
      ..press('p', GamepadControls.buttonIndex['start']!)
      ..press('p', GamepadControls.buttonIndex['start']!);
    frame();
    expect(engine.isPaused, isFalse);
  });

  test(
    'paused, the player map is off; back in play, a held key does not jump',
    () {
      final jump = engine.input.actions.action('player/jump');
      t.keyDown(K.escape);
      frame();
      expect(jump.isEnabled, isFalse);

      // Space held down to press Resume.
      t.keyUp(K.escape);
      t.keyDown(K.space);
      UiActions.of(engine.context)
          .run(const UiAction('ui.back'), UiActionContext(world: engine.world));
      frame();
      frame();
      expect(engine.isPaused, isFalse);
      expect(jump.isEnabled, isTrue);
      expect(jump.isPressed, isFalse);

      t.keyUp(K.space);
      frame();
      t.keyDown(K.space);
      frame();
      expect(jump.isPressed, isTrue);
    },
  );

  test('the HUD clock ticks while playing, and stops while paused', () {
    frame(0.5);
    expect(signals.levelTime.value, closeTo(0.5, 1e-9));
    t.keyDown(K.escape);
    frame(0.5);
    frame(0.5);
    expect(signals.levelTime.value, closeTo(0.5, 1e-9));
  });

  test(
    'no key handler: the game_app no longer listens to the keyboard itself',
    () {
      final source = File('lib/game/game_app.dart').readAsStringSync();
      expect(source, isNot(contains('HardwareKeyboard')));
    },
  );

  group('screens Back does not close', () {
    late GameLayerController view;

    // The level as the game plays it: the session spawns player 1 and
    // listens for the goal and for pads going.
    setUp(() async {
      engine.world.destroyAllEntities();
      await session.start(sceneName: 'platformer_2d');
      addTearDown(session.dispose);
    });

    bool isOpen(String screen) => JustGameUi.of(engine)!.screens.isOpen(screen);

    /// The game's screens drawn as its game widget draws them: a key they
    /// do not want goes on to the game's input.
    Future<void> showScreens(WidgetTester tester) async {
      view = engine.layers
          .byId(UiScreensLayer.layerId)!
          .createController(engine);
      addTearDown(view.dispose);
      await tester.pumpWidget(
        MaterialApp(
          home: Focus(
            canRequestFocus: false,
            skipTraversal: true,
            onKeyEvent: (node, event) {
              engine.input.handleKeyEvent(event);
              return KeyEventResult.ignored;
            },
            child: Builder(builder: view.build),
          ),
        ),
      );
    }

    /// A frame of the game, then of its screens.
    Future<void> settle(WidgetTester tester) async {
      frame();
      view.onFrame();
      await tester.pumpAndSettle();
    }

    testWidgets('Escape or Ⓑ on Complete: it stays, and the game paused', (
      tester,
    ) async {
      await showScreens(tester);
      final goal = engine.world.createEntityWithComponents([
        TransformComponent(),
      ]);
      engine.world.events.fire(
        LevelCompletedEvent(goalEntity: goal, playerEntity: session.player!),
      );
      await settle(tester);
      expect(isOpen('Complete'), isTrue);
      expect(engine.isPaused, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      await settle(tester);
      expect(isOpen('Complete'), isTrue, reason: 'Escape');
      expect(engine.isPaused, isTrue, reason: 'Escape');

      pads.connect('q');
      pads.press('q', GamepadControls.buttonIndex['buttonEast']!);
      await settle(tester);
      await settle(tester);
      expect(isOpen('Complete'), isTrue, reason: 'Ⓑ');
      expect(engine.isPaused, isTrue, reason: 'Ⓑ');
      expect(find.text('Play again', findRichText: true), findsOneWidget);
    });

    testWidgets('Escape on DeviceLost: it stays, and the game paused', (
      tester,
    ) async {
      await showScreens(tester);
      // Player 1 on the keyboard, player 2 on a pad held to join; then the
      // pad goes.
      final start = GamepadControls.buttonIndex['start']!;
      t.tap(K.keyD);
      pads.connect('p', name: 'Pad', vendorId: 1, productId: 1);
      pads.press('p', start);
      t.step(0.05);
      t.step(0.7);
      pads.release('p');
      t.step();
      expect(session.players.keys, [0, 1]);
      pads.disconnect('p');
      await settle(tester);
      expect(isOpen('DeviceLost'), isTrue);
      expect(engine.isPaused, isTrue);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await settle(tester);
      await settle(tester);

      expect(isOpen('DeviceLost'), isTrue);
      expect(engine.isPaused, isTrue);
      expect(
        find.text('Play on without them', findRichText: true),
        findsOneWidget,
      );
    });
  });
}
