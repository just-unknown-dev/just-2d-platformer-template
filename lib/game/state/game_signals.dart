import 'package:flutter/painting.dart' show Color;
import 'package:just_signals/just_signals.dart';

/// The most players at once, and each one's colour.
abstract final class GamePlayers {
  static const int max = 4;

  static const List<Color> colours = [
    Color(0xFFFF6B6B),
    Color(0xFF4DABF7),
    Color(0xFF51CF66),
    Color(0xFFFFD43B),
  ];

  static Color colour(int index) => colours[index % colours.length];

  /// "P1", "P2".
  static String label(int index) => 'P${index + 1}';
}

/// One player's corner of the HUD.
class PlayerSignals {
  PlayerSignals(this.index);

  /// 0 for player 1.
  final int index;

  /// Playing now.
  final Signal<bool> joined = Signal(false, debugLabel: 'joined');

  final Signal<int> health = Signal(3, debugLabel: 'health');
  final Signal<int> maxHealth = Signal(3, debugLabel: 'maxHealth');
  final Signal<bool> isDead = Signal(false, debugLabel: 'isDead');

  /// What they play with — the scheme's name: `Keyboard & Mouse`,
  /// `Gamepad`, `Touch`. Empty until they join.
  final Signal<String> device = Signal('', debugLabel: 'device');

  void dispose() {
    joined.dispose();
    health.dispose();
    maxHealth.dispose();
    isDead.dispose();
    device.dispose();
  }
}

/// Session state the HUD reads.
///
/// Signals rather than a ChangeNotifier so each readout rebuilds only when its
/// own value changes — a health bar should not repaint because the coin count
/// went up.
///
/// Nothing here is written per frame. [levelTime] is deliberately throttled
/// (see [tickTime]) because a signal written every tick means a widget rebuild
/// every tick, which defeats the point of using signals at all.
class GameSignals {
  /// Each player's own, player 1 first. [health] and [isDead] mirror
  /// player 1's, for a HUD that shows one.
  final List<PlayerSignals> players = List.generate(
    GamePlayers.max,
    PlayerSignals.new,
  );

  /// The player whose pad went, while the game waits for it.
  final Signal<int?> lostPlayer = Signal(null, debugLabel: 'lostPlayer');

  /// Who reached the goal first.
  final Signal<int?> winner = Signal(null, debugLabel: 'winner');

  /// Whose controls a Controls screen shows — who opened the menu.
  final Signal<int> menuPlayer = Signal(0, debugLabel: 'menuPlayer');

  /// Current health — player 1's.
  final Signal<int> health = Signal(3, debugLabel: 'health');

  /// Maximum health, so the HUD can draw the empty pips too.
  final Signal<int> maxHealth = Signal(3, debugLabel: 'maxHealth');

  /// Collectibles picked up in this level.
  final Signal<int> collected = Signal(0, debugLabel: 'collected');

  /// Collectibles the level contains in total.
  final Signal<int> collectibleTotal = Signal(0, debugLabel: 'collectibles');

  /// Elapsed level time in seconds, updated a few times a second.
  final Signal<double> levelTime = Signal(0, debugLabel: 'levelTime');

  /// Whether the level has been completed.
  final Signal<bool> isComplete = Signal(false, debugLabel: 'isComplete');

  /// Whether the player is dead and waiting to respawn.
  final Signal<bool> isDead = Signal(false, debugLabel: 'isDead');

  /// Deaths this session — the honest difficulty metric.
  final Signal<int> deaths = Signal(0, debugLabel: 'deaths');

  /// True when every collectible has been found.
  late final Computed<bool> allCollected = Computed(
    () =>
        collectibleTotal.value > 0 && collected.value >= collectibleTotal.value,
    debugLabel: 'allCollected',
  );

  double _timeAccumulator = 0;

  /// Advances [levelTime], publishing at most ten times a second.
  ///
  /// The clock only has one decimal place on screen, so writing it every frame
  /// would trigger roughly six rebuilds per visible change.
  void tickTime(double deltaTime) {
    _timeAccumulator += deltaTime;
    if (_timeAccumulator < 0.1) return;
    levelTime.value = levelTime.value + _timeAccumulator;
    _timeAccumulator = 0;
  }

  /// Resets everything for a fresh attempt, in one batch so the HUD rebuilds
  /// once rather than once per field.
  void resetForLevel({required int collectibles, required int startingHealth}) {
    batch(() {
      health.value = startingHealth;
      maxHealth.value = startingHealth;
      collected.value = 0;
      collectibleTotal.value = collectibles;
      levelTime.value = 0;
      isComplete.value = false;
      isDead.value = false;
      winner.value = null;
      for (final p in players) {
        p.health.value = startingHealth;
        p.maxHealth.value = startingHealth;
        p.isDead.value = false;
      }
    });
    _timeAccumulator = 0;
  }

  /// Releases every signal.
  void dispose() {
    health.dispose();
    maxHealth.dispose();
    collected.dispose();
    collectibleTotal.dispose();
    levelTime.dispose();
    isComplete.dispose();
    isDead.dispose();
    deaths.dispose();
    for (final p in players) {
      p.dispose();
    }
    lostPlayer.dispose();
    winner.dispose();
    menuPlayer.dispose();
  }
}
