// The way on from a level: the game opens straight into the first, and a
// finished level offers Play again — and Next level when scenes.json lists
// another.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_di/just_di.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_inputs/testing.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';
import 'package:just_2d_platformer_template/game/boot/game_session.dart';
import 'package:just_2d_platformer_template/game/flow/game_flow_plugin.dart';
import 'package:just_2d_platformer_template/game/flow/level_flow.dart';
import 'package:just_2d_platformer_template/game/state/game_signals.dart';
import 'package:just_2d_platformer_template/game/ui/game_ui.dart';
import 'package:just_ui_editor/just_ui_editor.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Engine engine;
  late GameSession session;
  late LevelFlow flow;

  setUp(() async {
    engine = await GameBoot.boot(gamepads: FakeGamepadSource());
    final signals = JustDi.get<GameSignals>();
    session = GameSession(engine: engine, signals: signals);
    await session.start();
    flow = LevelFlow(session: session);
    GameUi.register(
      engine: engine,
      signals: signals,
      onRestart: flow.restart,
      onPaused: (paused) => paused ? engine.pause() : engine.resume(),
      onNextLevel: flow.nextLevel,
    );
    await JustGameUi.install(engine, read: (path) => File(path).readAsString());
    await engine.plugins.register(GameFlowPlugin(session: session));
    engine.start();
  });

  tearDown(() async {
    session.dispose();
    await engine.dispose();
  });

  UiScreens screens() => JustGameUi.of(engine)!.screens;

  Entity? element(String name) {
    for (final e in screens().world.query([UiSlotComponent])) {
      if (e.name == name) return e;
    }
    return null;
  }

  Future<void> press(String kind) async {
    UiActions.of(engine.context).run(UiAction(kind), UiActionContext(world: engine.world));
    // The level loads on its own time.
    await Future<void>.delayed(Duration.zero);
    await flow.pending;
    engine.world.update(1 / 60);
  }

  void finish() {
    final goal = engine.world.query([GoalComponent]).single;
    engine.world.events.fire(LevelCompletedEvent(goalEntity: goal, playerEntity: session.player!));
  }

  test('the game opens straight into the level, running', () {
    expect(session.scene, 'platformer_2d');
    expect(engine.isPaused, isFalse);
    expect(screens().isOpen('Hud'), isTrue);
    expect(screens().isOpen('Complete'), isFalse);
  });

  test('two levels: Complete offers Play again and Next level', () async {
    finish();
    expect(screens().isOpen('Complete'), isTrue);
    expect(engine.isPaused, isTrue);
    expect(element('CompleteAgain')!.getComponent<UiSlotComponent>()!.visible, isTrue);
    expect(element('CompleteNext')!.getComponent<UiSlotComponent>()!.visible, isTrue);

    await press('custom:restart');
    expect(session.scene, 'platformer_2d');
    expect(screens().isOpen('Complete'), isFalse);
    expect(engine.isPaused, isFalse);
  });

  test('Next level goes on to the cove, and round to the first after it', () async {
    await press('custom:next_level');
    expect(session.scene, 'cove_2d');
    expect(screens().isOpen('Complete'), isFalse);
    await press('custom:next_level');
    expect(session.scene, 'platformer_2d');
  });

  test('the Complete screen has its two buttons', () {
    final labels = {
      for (final e in screens().world.query([UiButtonComponent])) e.name: e.getComponent<UiButtonComponent>()!.label,
    };
    expect(labels['CompleteAgain'], 'Play again');
    expect(labels['CompleteNext'], 'Next level');
  });
}
