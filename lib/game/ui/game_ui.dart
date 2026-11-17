/// What the game's screens can read, do and place.
///
/// The HUD is not written here — it is a screen in `assets/ui/`, built in
/// the editor. This is the other half of that: the values the screens read
/// (`{coins}`, `{p2.health}`), the things their buttons do
/// (`custom:restart`), and the widgets this game brings that the interface
/// could not (`touch_controls`, `player_card`, `controls_list`).
library;

import 'package:flutter/material.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/widgets.dart';
import 'package:just_ui_editor/just_ui_editor.dart';

import '../state/game_signals.dart';
import 'player_widgets.dart';

abstract final class GameUi {
  /// Everything the interface may read, and everything it may do.
  ///
  /// Called once, after the session exists. Registering is what makes a
  /// name typed in the editor mean something at runtime — and what makes
  /// the editor's Problems dock able to say a name means nothing.
  static void register({
    required Engine engine,
    required GameSignals signals,
    required VoidCallback onRestart,
    required void Function(bool paused) onPaused,
    VoidCallback? onDropLostPlayer,
    VoidCallback? onNextLevel,
  }) {
    registerBindings(engine, signals);
    registerActions(
      engine: engine,
      signals: signals,
      onRestart: onRestart,
      onPaused: onPaused,
      onDropLostPlayer: onDropLostPlayer,
      onNextLevel: onNextLevel,
    );
    registerWidgets(engine, signals);
  }

  /// What the screens may read, on [engine]: each engine has its own.
  /// Safe in the editor: it only reads.
  static void registerBindings(Engine engine, GameSignals signals) {
    final bindings = UiBindings.of(engine.context);
    bindings.register('health', () => signals.health.value);
    bindings.register('maxHealth', () => signals.maxHealth.value);
    bindings.register('coins', () => signals.collected.value);
    bindings.register('coinsTotal', () => signals.collectibleTotal.value);
    bindings.register('time', () => signals.levelTime.value);
    bindings.register('deaths', () => signals.deaths.value);
    bindings.register('isComplete', () => signals.isComplete.value);
    bindings.register('isDead', () => signals.isDead.value);
    // One binding rather than two and a slash: "3 / 8".
    bindings.register(
      'coinsOfTotal',
      () => '${signals.collected.value} / ${signals.collectibleTotal.value}',
    );
    // Each player's own: {p1.health} … {p4.device}.
    for (final p in signals.players) {
      final n = 'p${p.index + 1}';
      bindings.register('$n.joined', () => p.joined.value);
      bindings.register('$n.health', () => p.health.value);
      bindings.register('$n.maxHealth', () => p.maxHealth.value);
      bindings.register('$n.isDead', () => p.isDead.value);
      bindings.register('$n.device', () => p.device.value);
    }
    bindings.register('lostPlayerName', () {
      final i = signals.lostPlayer.value;
      return i == null ? '' : GamePlayers.label(i);
    });
    bindings.register('winnerName', () {
      final i = signals.winner.value;
      return i == null ? 'Someone' : GamePlayers.label(i);
    });
  }

  /// What the screens' buttons may do. The game's alone: the editor shows
  /// what a button would run rather than running it.
  static void registerActions({
    required Engine engine,
    required GameSignals signals,
    required VoidCallback onRestart,
    required void Function(bool paused) onPaused,
    VoidCallback? onDropLostPlayer,
    VoidCallback? onNextLevel,
  }) {
    final actions = UiActions.of(engine.context);
    actions.register('restart', (_) => onRestart());
    // The Complete screen: on to the next level in scenes.json.
    actions.register('next_level', (_) => onNextLevel?.call());
    // The DeviceLost screen: give up waiting for the pad.
    actions.register('drop_lost_player', (_) => onDropLostPlayer?.call());
    // The Controls screen: everything back as the game ships it, for
    // whoever's controls are showing.
    actions.register('controls_reset', (_) {
      final players = engine.input.players;
      final player =
          players[signals.menuPlayer.value] ?? players.players.firstOrNull;
      player?.resetOverrides();
    });
    actions.register('pause', (_) => onPaused(true));
    actions.register('resume', (_) => onPaused(false));
    // The built-ins reach the game through the host. `ui.push`, `ui.back`
    // and `ui.show` are left out: the installed screens answer those, and a
    // game that takes them over stops its screens animating.
    actions.host = UiActionHost(
      pause: () => onPaused(true),
      resume: () => onPaused(false),
      quit: () => onPaused(true),
    );
  }

  /// The widgets this game brings, so the editor can place and draw them
  /// exactly as the game does.
  static void registerWidgets(Engine engine, GameSignals signals) {
    final widgets = UiWidgets.of(engine.context);
    widgets.register(
      UiWidgetDefinition(
        id: 'touch_controls',
        label: 'Touch controls',
        icon: Icons.gamepad_outlined,
        description:
            'A joystick and action buttons, on the platforms that have no '
            'keyboard.',
        props: const [
          UiWidgetProp(
            'jumpLabel',
            'Jump label',
            UiPropKind.text,
            defaultValue: 'JUMP',
          ),
        ],
        build: (context) =>
            TouchControls(engine: engine, jumpLabel: context.text('jumpLabel')),
      ),
    );
    widgets.register(
      UiWidgetDefinition(
        id: 'player_card',
        label: 'Player card',
        icon: Icons.person_outline,
        description:
            'One player: colour, health and device — or how to join, for a '
            'seat nobody has taken.',
        props: const [
          UiWidgetProp(
            'player',
            'Player (1–4)',
            UiPropKind.number,
            defaultValue: '1',
          ),
        ],
        build: (context) {
          final n = (context.number('player') ?? 1).round().clamp(
            1,
            GamePlayers.max,
          );
          return PlayerCard(
            player: signals.players[n - 1],
            input: engine.input,
          );
        },
      ),
    );
    widgets.register(
      UiWidgetDefinition(
        id: 'controls_list',
        label: 'Controls list',
        icon: Icons.tune,
        description:
            'Every binding of the player who opened the menu, each one '
            'changeable, with a tab for each other player.',
        props: const [
          UiWidgetProp(
            'maps',
            'Action maps (comma separated)',
            UiPropKind.text,
          ),
        ],
        build: (context) {
          final maps = context
              .text('maps')
              .split(',')
              .map((m) => m.trim())
              .where((m) => m.isNotEmpty)
              .toList();
          return ControlsList(
            input: engine.input,
            signals: signals,
            maps: maps.isEmpty ? null : maps,
          );
        },
      ),
    );
  }
}

/// On-screen controls, shown only where there is no keyboard.
///
/// This is the sample for the seam: a widget a game writes, registered
/// under a name, placed from the editor like any built-in element, and
/// saved in the screen as `UiCustom(touch_controls)`.
///
/// What it draws — the stick, the buttons, where they sit — is the input
/// asset's `onScreen` list; what they do is whatever the asset binds to
/// `<OnScreen>/…`. They are controls like any other, so the stick moves the
/// player through the same `move` action as the keyboard.
class TouchControls extends StatelessWidget {
  const TouchControls({
    super.key,
    required this.engine,
    this.jumpLabel = 'JUMP',
  });

  final Engine engine;
  final String jumpLabel;

  @override
  Widget build(BuildContext context) => OnScreenControls(
    input: engine.input,
    labelFor: (def) => def.id == 'jump' ? jumpLabel : def.label,
  );
}
