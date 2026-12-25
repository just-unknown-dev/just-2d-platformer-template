// The game's controls are a file, not code: this is what stops the file
// from quietly breaking them.

import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_inputs/just_inputs.dart';
import 'package:just_inputs/testing.dart';
import 'package:just_2d_platformer_template/game/input/game_input.dart';

InputActionAsset _asset() =>
    InputActionAsset.parse(File(GameInput.assetPath).readAsStringSync());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the asset loads, and has nothing wrong with it', () {
    final asset = _asset();
    final errors = validateAsset(asset).where((i) => i.isError);
    expect(errors, isEmpty, reason: errors.join('\n'));
    expect(findBindingConflicts(asset), isEmpty);
    // A binding with no control is an empty row on the Controls screen.
    for (final map in asset.maps) {
      for (final action in map.actions) {
        for (final binding in action.bindings) {
          final paths = switch (binding) {
            ControlBindingDef(:final path) => [path],
            CompositeBindingDef(:final parts) => [for (final p in parts) p.path],
          };
          expect(
            paths,
            everyElement(isNotEmpty),
            reason: '${map.name}/${action.name} ${binding.id}',
          );
        }
      }
    }
  });

  test('it is shipped: the pubspec lists its folder', () {
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('- assets/input/'),
    );
  });

  test('every action the game reads is there, of the right kind', () {
    final asset = _asset();
    ActionValueType type(String path) => asset.findAction(path)!.action.type;
    expect(type('player/${GameActions.move}'), ActionValueType.vector2);
    expect(type('player/${GameActions.jump}'), ActionValueType.button);
    expect(type(GameActions.pause), ActionValueType.button);
    expect(type('ui/navigate'), ActionValueType.vector2);
    expect(type('ui/submit'), ActionValueType.button);
    expect(type('ui/cancel'), ActionValueType.button);
  });

  test('every scheme can move and jump', () {
    final asset = _asset();
    for (final scheme in asset.schemes) {
      for (final action in ['player/move', 'player/jump']) {
        final bindings = asset
            .findAction(action)!
            .action
            .bindings
            .where((b) => b.inGroup(scheme.group));
        expect(bindings, isNotEmpty, reason: '${scheme.name} has no $action');
      }
    }
  });

  test('players join by holding, up to four', () {
    final asset = _asset();
    expect(asset.players.maxPlayers, 4);
    expect(asset.players.joining, JoinBehavior.onJoinAction);
    final join = asset.findAction(asset.players.joinActions.single)!.action;
    expect(join.interactions.single.type, 'hold');
    expect(join.rebindable, isFalse);
  });

  test(
    'the touch stick moves the player through the same action as the keys',
    () {
      final service = InputService()..loadAsset(_asset());
      addTearDown(service.dispose);
      service.onScreen.setStick('moveStick', const Offset(-1, 0));
      service.update(1);
      expect(
        service.actions.action('player/move').readVector2(),
        const Offset(-1, 0),
      );
    },
  );

  test('WASD and the arrows both move; the pad does too', () async {
    final service = InputService()..loadAsset(_asset());
    addTearDown(service.dispose);
    final pads = FakeGamepadSource();
    await service.attachGamepads(pads);
    pads.connect('p');
    final t = InputTester(service);
    final move = service.actions.action('player/move');

    t.keyDown(PhysicalKeyboardKey.arrowLeft);
    t.step();
    expect(move.readVector2(), const Offset(-1, 0));
    t.keyUp(PhysicalKeyboardKey.arrowLeft);
    t.keyDown(PhysicalKeyboardKey.keyD);
    t.step();
    expect(move.readVector2(), const Offset(1, 0));
    t.keyUp(PhysicalKeyboardKey.keyD);
    pads.press('p', 15); // d-pad right
    t.step();
    expect(move.readVector2(), const Offset(1, 0));
  });

  test('GameInput.install loads it from the bundle into the engine', () async {
    final engine = Engine();
    addTearDown(engine.dispose);
    await engine.initialize();
    await GameInput.install(engine, gamepads: FakeGamepadSource());
    expect(engine.input.asset.name, 'game');
    expect(engine.input.actions.tryAction('player/jump'), isNotNull);
  });
}
