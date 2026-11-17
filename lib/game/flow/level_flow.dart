import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_ui_editor/just_ui_editor.dart';

import '../boot/game_session.dart';

/// Which level plays, and the way from one to the next: the level started
/// again, or the one after it.
///
/// The screens' buttons reach it through GameUi's actions — `restart` and
/// `next_level` — so a screen authored in the editor's Interface window can
/// send the player on in [SceneLoader.loadManifest]'s order. The Complete
/// screen's Next level button shows only while `scenes.json` lists more
/// than one level (GameSession shows or hides it as the screen opens).
class LevelFlow {
  LevelFlow({required this.session});

  /// The session playing the levels.
  final GameSession session;

  Engine get engine => session.engine;

  /// The level change under way (a button's — it runs on its own time),
  /// or null.
  Future<void>? get pending => _pending;
  Future<void>? _pending;

  /// Plays [scene] from its start: the level before goes, the screens go
  /// back to how they began, and the game runs.
  Future<void> startLevel(String scene) => _pending = _start(scene);

  Future<void> _start(String scene) async {
    JustGameUi.of(engine)?.screens
      ?..closeAll()
      ..reset();
    engine.world.destroyAllEntities();
    await session.start(sceneName: scene);
    engine.resume();
  }

  /// The level playing, from its start again — keeping the engine, its
  /// systems and every registration, and who is playing.
  Future<void> restart() => _pending = _restart();

  Future<void> _restart() async =>
      _start(session.scene ?? (await SceneLoader.loadManifest()).first);

  /// The level after this one in `scenes.json` — round to the first after
  /// the last.
  Future<void> nextLevel() => _pending = _next();

  Future<void> _next() async {
    final scenes = await SceneLoader.loadManifest();
    final at = scenes.indexOf(session.scene ?? '');
    await _start(scenes[(at + 1) % scenes.length]);
  }
}
