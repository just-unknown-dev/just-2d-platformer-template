import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_ui_editor/just_ui_editor.dart';

import '../boot/game_session.dart';
import '../input/game_input.dart';

/// The game's flow between playing and its menus, run every frame — paused
/// frames too, which is the point.
///
/// - The pause action (Escape, Start, the on-screen II) opens the Pause
///   screen and pauses; pressed again with Pause on top, it closes it.
/// - Once no screen that pauses the game is open, the game resumes — however
///   the screen was closed: its Resume button, the UI's own Escape, a pad's
///   B.
/// - While paused, joining is off and the player map is off; back in play,
///   the map comes on ignoring whatever is still held, so the button that
///   pressed Resume does not also jump.
/// - While playing, the HUD clock ticks.
class GameFlowPlugin extends EnginePlugin {
  GameFlowPlugin({
    required this.session,
    this.pausingScreens = const {'Pause', 'Controls', 'DeviceLost', 'Complete'},
  });

  final GameSession session;

  /// Screens the game stays paused under.
  final Set<String> pausingScreens;

  Engine? _engine;
  InputSubscription? _pause;
  bool _wasPaused = false;

  @override
  String get id => 'game.flow';

  @override
  Future<void> attach(Engine engine) async {
    _engine = engine;
    _pause = engine.input.actions
        .tryAction(GameActions.pause)
        ?.onPerformed(_onPause);
  }

  @override
  void detach() {
    _pause?.cancel();
    _pause = null;
    _engine = null;
  }

  @override
  void update(double deltaTime) {
    final engine = _engine;
    if (engine == null) return;
    if (!engine.isPaused) {
      session.update(deltaTime);
    } else if (!_menuOpen(engine)) {
      engine.resume();
    }
    final paused = engine.isPaused;
    if (paused != _wasPaused) {
      _wasPaused = paused;
      _setPlaying(engine, !paused);
    }
  }

  bool _menuOpen(Engine engine) =>
      pausingScreens.any((name) => _isOpen(engine, name));

  /// Whether the screen called [name] is showing. The screens are the
  /// game's, in a world of their own, not the level's.
  static bool _isOpen(Engine engine, String name) =>
      JustGameUi.of(engine)?.screens.isOpen(name) ?? false;

  void _setPlaying(Engine engine, bool playing) {
    final input = engine.input;
    input.players.joiningEnabled = playing;
    for (final actions in [
      input.actions,
      for (final p in input.players.players) p.actions,
    ]) {
      final map = actions.map(GameActions.playerMap);
      if (map == null) continue;
      if (playing) {
        map.enable();
      } else {
        map.disable();
      }
    }
  }

  void _onPause(InputAction action) {
    final engine = _engine;
    if (engine == null) return;
    // Once there are players, only theirs may pause: a pad held to join is
    // not somebody pausing the game.
    final device = action.activeDevice;
    final players = engine.input.players;
    if (device != null &&
        players.players.isNotEmpty &&
        players.ownerOf(device) == null) {
      return;
    }
    final context = UiActionContext(world: engine.world);
    final actions = UiActions.of(engine.context);
    if (!engine.isPaused) {
      // The Controls screen shows whoever opened the menu.
      final owner = device == null ? null : players.ownerOf(device);
      session.signals.menuPlayer.value = owner?.index ?? 0;
      engine.pause();
      actions.run(const UiAction('ui.push', 'Pause'), context);
      return;
    }
    // Pressed again with the pause menu on top — and nothing over it —
    // closes it; the game resumes on the next frame.
    final over = pausingScreens
        .where((n) => n != 'Pause')
        .any((name) => _isOpen(engine, name));
    if (_isOpen(engine, 'Pause') && !over) {
      actions.run(const UiAction('ui.back'), context);
    }
  }
}
