import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show AssetBundle, rootBundle;
import 'package:just_game_engine/just_game_engine.dart';

/// Action names the game reads. Strings because that is what the input
/// asset names them; collected here so a typo is a compile error at the one
/// place they are defined rather than a silently dead control.
abstract final class GameActions {
  /// Movement (vector2), in the player map.
  static const String move = 'move';

  /// Jump (button), in the player map.
  static const String jump = 'jump';

  /// Pause (button), in the ui map.
  static const String pause = 'ui/pause';

  /// The map the player's controls live in.
  static const String playerMap = 'player';

  /// The map menus read.
  static const String uiMap = 'ui';
}

/// The game's input: every action and binding is in [assetPath], edited in
/// the editor's Input Actions window — there are no bindings in code.
abstract final class GameInput {
  /// The input asset the game runs on.
  static const String assetPath = 'assets/input/game.input.json';

  /// Loads the asset into [engine]'s input, plugs in the gamepads and reads
  /// every player's saved bindings.
  ///
  /// There is deliberately no fallback in code: two sources of bindings is
  /// how an edited file ends up ignored. A test keeps the asset loadable.
  static Future<void> install(
    Engine engine, {
    AssetBundle? bundle,
    GamepadSource? gamepads,
  }) async {
    engine.input.loadAsset(await load(bundle: bundle));
    // Opt-in: attaching gamepads starts platform channels.
    await engine.input.attachGamepads(gamepads);
    await engine.input.players.preloadOverrides();
  }

  /// Reads [assetPath]. A file that does not parse is a broken build: it
  /// asserts in debug, and in release the game runs with no actions rather
  /// than not at all.
  static Future<InputActionAsset> load({AssetBundle? bundle}) async {
    final text = await (bundle ?? rootBundle).loadString(
      assetPath,
      cache: false,
    );
    try {
      return InputActionAsset.parse(text);
    } on FormatException catch (e) {
      assert(false, '$assetPath does not load: ${e.message}');
      debugPrint('$assetPath does not load: ${e.message}');
      return InputActionAsset.empty;
    }
  }
}
