import 'package:flutter/material.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine/widgets.dart';
import 'package:just_signals/just_signals.dart';

import '../state/game_signals.dart';

/// [child] at the size its slot gives it, or at [fallback] where the slot
/// leaves a side open — a widget in a row is not told how wide to be.
Widget _sized(Size fallback, Widget child) => LayoutBuilder(
  builder: (context, box) => SizedBox(
    width: box.hasBoundedWidth ? box.maxWidth : fallback.width,
    height: box.hasBoundedHeight ? box.maxHeight : fallback.height,
    child: child,
  ),
);

/// One player's corner of the HUD: their colour and number, their health,
/// what they play with — or, for a seat nobody has taken, how to take it.
///
/// Placed in the scene as `UiCustom(player_card)` with `player` 1 to 4.
class PlayerCard extends StatelessWidget {
  const PlayerCard({super.key, required this.player, required this.input});

  final PlayerSignals player;
  final InputService input;

  @override
  Widget build(BuildContext context) => _sized(const Size(220, 84), _card());

  Widget _card() => SignalConsumer(
    signals: [
      player.joined,
      player.health,
      player.maxHealth,
      player.isDead,
      player.device,
    ],
    builder: (context, _) {
      final colour = GamePlayers.colour(player.index);
      final joined = player.joined.value;
      return AnimatedOpacity(
        opacity: joined ? 1 : 0.45,
        duration: const Duration(milliseconds: 200),
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: const Color(0xAA101020),
            borderRadius: BorderRadius.circular(10),
            border: Border.all(
              color: colour.withValues(alpha: joined ? 0.9 : 0.4),
              width: 2,
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            child: Row(
              children: [
                _Badge(label: GamePlayers.label(player.index), colour: colour),
                const SizedBox(width: 10),
                Expanded(child: joined ? _playing() : _seat()),
              ],
            ),
          ),
        ),
      );
    },
  );

  Widget _playing() => Column(
    mainAxisAlignment: MainAxisAlignment.center,
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Row(
        children: [
          for (var i = 0; i < player.maxHealth.value; i++)
            Padding(
              padding: const EdgeInsets.only(right: 4),
              child: Icon(
                i < player.health.value
                    ? Icons.favorite
                    : Icons.favorite_border,
                size: 18,
                color: const Color(0xFFFF6B6B),
              ),
            ),
        ],
      ),
      const SizedBox(height: 4),
      Text(
        player.device.value,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(color: Color(0xCCFFFFFF), fontSize: 12),
      ),
    ],
  );

  /// How to join: the join action's own binding, in the glyphs of the pad
  /// used last.
  Widget _seat() => ValueListenableBuilder(
    valueListenable: input.lastUsedDevice,
    builder: (context, device, _) {
      final display = BindingDisplay.forDevice(
        device,
        keyboard: input.keyboard,
        asset: input.asset,
      );
      final join = input.asset.players.joinActions.firstOrNull;
      final how = join == null ? '' : display.action(input.actions, join);
      final text = player.index == 0
          ? 'Press any key to play'
          : how.isEmpty
          ? 'Join in'
          : 'Hold $how to join';
      return Text(
        text,
        maxLines: 2,
        style: const TextStyle(color: Color(0xDDFFFFFF), fontSize: 13),
      );
    },
  );
}

class _Badge extends StatelessWidget {
  const _Badge({required this.label, required this.colour});

  final String label;
  final Color colour;

  @override
  Widget build(BuildContext context) => Container(
    width: 40,
    height: 40,
    alignment: Alignment.center,
    decoration: BoxDecoration(color: colour, shape: BoxShape.circle),
    child: Text(
      label,
      style: const TextStyle(
        color: Color(0xFF101020),
        fontWeight: FontWeight.w800,
      ),
    ),
  );
}

/// The Controls screen's body: the bindings of whoever opened the menu,
/// each one changeable — press it, press the new key or button — with a
/// tab for each other player.
///
/// Placed in the scene as `UiCustom(controls_list)`; `maps` narrows which
/// action maps it offers (`player,ui`).
class ControlsList extends StatelessWidget {
  const ControlsList({
    super.key,
    required this.input,
    required this.signals,
    this.maps,
  });

  final InputService input;
  final GameSignals signals;
  final List<String>? maps;

  static const _text = TextStyle(color: Color(0xFFFFFFFF), fontSize: 15);

  @override
  Widget build(BuildContext context) => _sized(const Size(580, 380), _list());

  Widget _list() => SignalBuilder<int>(
    signal: signals.menuPlayer,
    builder: (context, index, _) {
      final players = input.players.players;
      if (players.isEmpty) {
        return const Center(
          child: Text('Press a key or a button to play first.', style: _text),
        );
      }
      final player = input.players[index] ?? players.first;
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (players.length > 1)
            Padding(
              padding: const EdgeInsets.only(bottom: 8),
              child: Wrap(
                spacing: 8,
                children: [
                  for (final p in players)
                    ChoiceChip(
                      label: Text(p.label),
                      selected: identical(p, player),
                      selectedColor: GamePlayers.colour(p.index),
                      onSelected: (_) => signals.menuPlayer.value = p.index,
                    ),
                ],
              ),
            ),
          Expanded(
            child: SingleChildScrollView(
              child: RebindList(
                // A new player is a new list: nothing of the last one's
                // listening carries over.
                key: ValueKey(player.index),
                player: player,
                maps: maps,
                labelStyle: _text,
              ),
            ),
          ),
        ],
      );
    },
  );
}
