// Up to four at once, on the real level: joining, dying alone, losing a
// pad, restarting, and winning for everyone.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_di/just_di.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_inputs/testing.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';
import 'package:just_ui_editor/just_ui_editor.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';
import 'package:just_2d_platformer_template/game/boot/game_session.dart';
import 'package:just_2d_platformer_template/game/state/game_signals.dart';

final _start = GamepadControls.buttonIndex['start']!;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Engine engine;
  late GameSession session;
  late GameSignals signals;
  late FakeGamepadSource pads;
  late InputTester t;

  setUp(() async {
    pads = FakeGamepadSource();
    engine = await GameBoot.boot(gamepads: pads);
    signals = JustDi.get<GameSignals>();
    await JustGameUi.install(engine, read: (path) => File(path).readAsString());
    session = GameSession(engine: engine, signals: signals);
    await session.start(sceneName: 'platformer_2d');
    engine.start();
    t = InputTester(engine.input);
  });

  tearDown(() {
    session.dispose();
    pads.dispose();
  });

  /// Player 1 on the keyboard, player 2 on a pad held to join.
  void twoPlayers() {
    t.tap(PhysicalKeyboardKey.keyD);
    pads.connect('p', name: 'Pad', vendorId: 1, productId: 1);
    pads.press('p', _start);
    t.step(0.05);
    t.step(0.7);
    pads.release('p');
    t.step();
  }

  Offset at(Entity e) =>
      e.getComponent<TransformComponent>()!.position.toOffset();

  test('player 1 is there from the start, whoever plays', () {
    final p1 = session.player!;
    expect(p1.name, 'Player');
    expect(p1.hasTag('player'), isTrue);
    expect(p1.getComponent<InputComponent>()!.playerIndex, 0);
    expect(engine.input.players.isStarted, isTrue);
    t.tap(PhysicalKeyboardKey.keyD);
    expect(engine.input.players.players.single.index, 0);
    expect(session.players, hasLength(1), reason: 'no second character');
    expect(signals.players[0].joined.value, isTrue);
    expect(signals.players[0].device.value, 'Keyboard & Mouse');
  });

  test('holding Start on a pad brings player 2 in at the checkpoint', () {
    final spawn = at(session.player!);
    twoPlayers();
    final p2 = session.players[1]!;
    expect(p2.name, 'Player2');
    expect(p2.getComponent<InputComponent>()!.playerIndex, 1);
    expect(
      p2.getComponent<SpriteAnimationComponent>()!.tint,
      GamePlayers.colour(1),
    );
    expect(at(p2).dx, closeTo(spawn.dx + 36, 1e-6));
    expect(signals.players[1].joined.value, isTrue);
    expect(signals.players[1].device.value, 'Gamepad');
  });

  test('a player who dies comes back alone; the others stay put', () {
    twoPlayers();
    final p1 = session.players[0]!, p2 = session.players[1]!;
    p1.getComponent<TransformComponent>()!.setPositionXY(400, 0);
    p2.getComponent<TransformComponent>()!.setPositionXY(900, 0);
    final deaths = signals.deaths.value;

    engine.world.events.fire(FellOutOfWorldEvent(entity: p2));

    expect(at(p1), const Offset(400, 0));
    expect(at(p2), isNot(const Offset(900, 0)));
    expect(signals.deaths.value, deaths + 1);
    expect(signals.players[1].isDead.value, isFalse, reason: 'back already');
  });

  test('damage shows on the right player\'s card', () {
    twoPlayers();
    final p2 = session.players[1]!;
    p2.getComponent<HealthComponent>()!.health = 1;
    engine.world.events.fire(EntityDamagedEvent(entity: p2, amount: 2));
    expect(signals.players[1].health.value, 1);
    expect(signals.players[0].health.value, 3);
    expect(signals.health.value, 3, reason: 'the single readout is player 1');
  });

  test('a pulled pad pauses the game; dropping its player plays on', () {
    twoPlayers();
    pads.disconnect('p');
    expect(signals.lostPlayer.value, 1);
    expect(engine.isPaused, isTrue);

    session.dropLostPlayer();
    expect(signals.lostPlayer.value, isNull);
    expect(session.players.keys, [0]);
    expect(engine.world.findEntityByName('Player2'), isNull);
    expect(signals.players[1].joined.value, isFalse);
  });

  test('the pad back, the wait is over', () {
    twoPlayers();
    pads.disconnect('p');
    pads.connect('p2', name: 'Pad', vendorId: 1, productId: 1);
    expect(signals.lostPlayer.value, isNull);
    expect(session.players.keys, [0, 1]);
  });

  test('a restart keeps who is playing', () async {
    twoPlayers();
    engine.world.destroyAllEntities();
    await session.start(sceneName: 'platformer_2d');
    expect(session.players.keys, [0, 1]);
    expect(engine.world.findEntityByName('Player2'), isNotNull);
    expect(signals.players[1].joined.value, isTrue);
  });

  test('the first to the goal wins for everyone', () {
    twoPlayers();
    final goal = engine.world.createEntityWithComponents([
      TransformComponent(),
    ]);
    engine.world.events.fire(
      LevelCompletedEvent(goalEntity: goal, playerEntity: session.players[1]!),
    );
    expect(signals.isComplete.value, isTrue);
    expect(signals.winner.value, 1);
    expect(engine.isPaused, isTrue);
    expect(engine.input.players.joiningEnabled, isFalse);
    expect(engine.input.players[0]!.action('player/jump').isEnabled, isFalse);
  });
}
