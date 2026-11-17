// What the editor needs from the game, made where a hot reload can redo it.
//
// lib/main_editor.dart runs once. A hot reload swaps the code but runs
// nothing again — not main, not a constructor, not a static initializer — so
// anything main hands the editor from code (the modules, the spawners, the
// interface's bindings, the game's systems) would stay as it was at launch.
// The editor calls EditorWiring.wire after every hot reload instead
// (JustGameEditorPlugin.register's onReassemble), and main uses the same
// functions, so both see the code as it now is.
//
// Developer-only, like everything under lib/editor/: lib/main.dart never
// imports it (test/release_imports_test.dart checks), so none of it ships.
//
// ignore_for_file: depend_on_referenced_packages

import 'package:just_di/just_di.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine_editor/just_game_engine_editor.dart';

import '../game/boot/game_boot.dart';
import '../game/state/game_signals.dart';
import '../game/ui/game_ui.dart';
import 'store_modules.g.dart';

/// The editor's view of the game, for launch and for every hot reload.
abstract final class EditorWiring {
  /// The editor's modules, as the code now makes them.
  ///
  /// The Asset Store (the shop button under the transform tools, or
  /// Ctrl+Shift+G), to install art, sound, editor tools and kits, is part of
  /// the editor itself, so a broken generated file can never take it down.
  ///
  /// storeModules() is every module the installed store items bring, in
  /// the order their manifests ask for (lib/editor/store_modules.g.dart,
  /// generated from just_store.lock.json). Out of the box:
  /// - PlatformerModule teaches the Level Designer this genre: platforms,
  ///   hazards, enemies and their inspector fields, a moving-platform path
  ///   tool, and overlays for level bounds and camera zones.
  /// - SpriteStudioModule adds the sprite editor and animator: the brush
  ///   button, and "Edit in Sprite Studio" on images in the Assets dock.
  /// - InputEditorModule adds the Input Actions editor: the pad button, and
  ///   "Edit input actions" on .input.json files — a save of the game's own
  ///   asset changes the running game's controls at once.
  /// - UiEditorModule adds the Interface editor for the game's screens
  ///   (assets/ui/*.ui.json) and themes, and shows them during Play.
  ///
  /// Your own game's module goes here too, alongside them.
  static List<EditorModule> modules() => [...storeModules()];

  /// What the game's screens read and the widgets it places in them, so the
  /// Interface editor draws them as the game does. Not what their buttons
  /// do: in the editor a button says what it would do rather than doing it.
  static void registerInterface(Engine engine) {
    final signals = JustDi.get<GameSignals>();
    GameUi.registerBindings(engine, signals);
    GameUi.registerWidgets(engine, signals);
  }

  /// After a hot reload: everything main set up from code, set up again
  /// from the code as it now is. Each step adds or replaces by key, so
  /// running it again changes nothing that did not change.
  ///
  /// Still needs a hot restart (R): taking an interface binding or widget
  /// away (they are only ever added or replaced), a changed argument of a
  /// system or module that is already running, and anything in
  /// [GameBoot.config] other than its extensions.
  static void wire(Engine engine, JustGameEditorPlugin plugin) {
    // An extension added to the game since launch (one already installed is
    // refreshed by the editor itself).
    engine.context.installAll(GameBoot.extensions);
    registerInterface(engine);
    GameBoot.addMissingSystems(engine);
    plugin.syncModules(modules());
    plugin.scope.spawners.value = GameBoot.spawners;
  }
}
