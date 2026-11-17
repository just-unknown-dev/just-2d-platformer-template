// The shipped interface: the HUD with a card per player, the pause menu,
// the Controls screen, the lost-controller screen and the banner are all
// screens in assets/ui/, listed in screens.json — and this is what makes
// them mean something.

import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_inputs/testing.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';
import 'package:just_2d_platformer_template/game/input/game_input.dart';
import 'package:just_2d_platformer_template/game/state/game_signals.dart';
import 'package:just_2d_platformer_template/game/ui/game_ui.dart';
import 'package:just_ui_editor/editor.dart' show UiChecks;
import 'package:just_ui_editor/just_ui_editor.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // What the interface reads, does and places is each engine's own
  // (UiBindings.of, UiActions.of, UiWidgets.of): every test's engine starts
  // with none.

  /// The 2D level, as the game loads it: through the asset bundle, its
  /// prefabs and tile map with it.
  Future<World> loadLevel([World? into]) async {
    final world = into ?? (World()..initialize());
    if (into == null) addTearDown(world.dispose);
    world.context.installAll(GameBoot.extensions);
    await SceneLoader.loadAsset(world, SceneAssets.pathFor('platformer_2d'));
    return world;
  }

  UiScreenManifest manifest() => UiScreenManifest.fromJson(
    jsonDecode(File(UiScreenManifest.defaultPath).readAsStringSync())
        as Map<String, dynamic>,
  );

  /// Every screen the game lists, read from disk and built — the way the
  /// game builds them at start. Given the game's [engine], they are built
  /// on its world's context, so they read what the game registered there.
  UiScreens loadScreens([Engine? engine]) {
    final screens = UiScreens(gameWorld: engine?.world);
    addTearDown(screens.dispose);
    for (final entry in manifest().screens) {
      screens.add(
        UiDocument.fromJson(
          jsonDecode(File(entry.path).readAsStringSync())
              as Map<String, dynamic>,
        ),
        startOpen: entry.startOpen,
      );
    }
    return screens;
  }

  Future<String> readFile(String path) => File(path).readAsString();

  /// An engine with the game's input, and what the interface may read, do
  /// and place — registered by the game's own code, not a copy of it.
  Future<(Engine, GameSignals)> game() async {
    final engine = Engine();
    addTearDown(engine.dispose);
    await engine.initialize();
    await GameInput.install(engine, gamepads: FakeGamepadSource());
    final signals = GameSignals();
    addTearDown(() {
      signals.dispose();
    });
    GameUi.register(
      engine: engine,
      signals: signals,
      onRestart: () {},
      onPaused: (_) {},
      onDropLostPlayer: () {},
    );
    return (engine, signals);
  }

  Map<String, UiCanvasComponent> canvases(World world) => {
    for (final entity in world.query([UiCanvasComponent]))
      entity.name!: entity.getComponent<UiCanvasComponent>()!,
  };

  group("the game's screens", () {
    test("the level holds none: they are the game's, not a level's", () async {
      expect(canvases(await loadLevel()), isEmpty);
    });

    test('the list names a file for every screen, and each one exists', () {
      final list = manifest();

      expect(list.theme, 'assets/ui/default.uitheme.json');
      expect(list.screens.map((s) => s.path), [
        'assets/ui/hud.ui.json',
        'assets/ui/pause.ui.json',
        'assets/ui/controls.ui.json',
        'assets/ui/device_lost.ui.json',
        'assets/ui/complete.ui.json',
      ]);
      expect(list.screens.where((s) => s.startOpen).map((s) => s.path), [
        'assets/ui/hud.ui.json',
      ]);
      for (final entry in list.screens) {
        expect(File(entry.path).existsSync(), isTrue, reason: entry.path);
      }
    });

    test('a HUD layer and five screens, each usable without a pointer', () {
      final all = canvases(loadScreens().world);

      expect(
        all.keys,
        containsAll(['Hud', 'Pause', 'Controls', 'DeviceLost', 'Complete']),
      );
      expect(all['Hud']!.isScreen, isFalse);
      expect(all['Hud']!.visible, isTrue);
      for (final (name, focus) in [
        ('Pause', 'PauseResume'),
        ('Controls', 'ControlsBack'),
        ('DeviceLost', 'DeviceLostDrop'),
        ('Complete', 'CompleteAgain'),
      ]) {
        final c = all[name]!;
        expect(c.isScreen, isTrue, reason: name);
        expect(c.visible, isFalse, reason: name);
        expect(c.modal, isTrue, reason: name);
        expect(c.initialFocus, focus, reason: name);
      }
      expect(
        all['DeviceLost']!.sortOrder,
        greaterThan(all['Pause']!.sortOrder),
        reason: 'a lost controller shows over everything',
      );
    });

    test('every canvas names the theme the template ships', () {
      final world = loadScreens().world;
      for (final entity in world.query([UiCanvasComponent])) {
        expect(
          entity.getComponent<UiCanvasComponent>()!.theme,
          'assets/ui/default.uitheme.json',
          reason: entity.name,
        );
      }
      expect(File('assets/ui/default.uitheme.json').existsSync(), isTrue);
    });

    test('the theme parses, with the roles the HUD asks for', () {
      final theme = UiTheme.parse(
        File('assets/ui/default.uitheme.json').readAsStringSync(),
      );

      expect(theme.name, 'default');
      for (final role in ['title', 'body', 'caption', 'button']) {
        expect(theme.textStyles[role], isNotNull, reason: role);
      }
      expect(theme.textStyle('title').size, 28);
    });

    test('everything the interface reads, the game offers', () async {
      final (engine, _) = await game();
      final world = loadScreens(engine).world;
      expect(UiChecks.missingBindings(world), isEmpty);
    });

    test('every action a button does is one that exists', () async {
      final (engine, _) = await game();
      final world = loadScreens(engine).world;
      final actions = UiActions.of(engine.context);
      for (final entity in world.query([UiButtonComponent])) {
        for (final action
            in entity.getComponent<UiButtonComponent>()!.onPressed.actions) {
          final custom = action.customName;
          if (custom != null) {
            expect(actions.has(custom), isTrue, reason: action.kind);
          } else {
            expect(
              UiActions.builtIns.containsKey(action.kind),
              isTrue,
              reason: action.kind,
            );
          }
        }
      }
    });

    test('every element is linked to the one it sits in', () {
      final world = loadScreens().world;
      final card = world.findEntityByName('PauseCard')!;
      final title = world.findEntityByName('PauseTitle')!;

      // Both ways: the tree, the inspector, focus and saving all walk one
      // direction or the other, and a link with only one end reads as a
      // root wherever it is walked upward.
      expect(title.getComponent<ParentComponent>()?.parentId, card.id);
      expect(
        card.getComponent<ChildrenComponent>()!.childIds,
        contains(title.id),
      );
      expect(
        card.getComponent<ParentComponent>()?.parentId,
        world.findEntityByName('Pause')!.id,
      );
    });

    test('the game\'s own widgets are placed, each one registered', () async {
      final (engine, _) = await game();
      final world = loadScreens(engine).world;
      final custom = {
        for (final e in world.query([UiCustomComponent]))
          e.name!: e.getComponent<UiCustomComponent>()!,
      };
      expect(custom['HudTouch']!.widgetId, 'touch_controls');
      expect(custom['HudTouch']!.props['jumpLabel'], 'JUMP');
      for (var i = 1; i <= 4; i++) {
        expect(custom['HudPlayer$i']!.widgetId, 'player_card');
        expect(custom['HudPlayer$i']!.props['player'], '$i');
      }
      expect(custom['ControlsList']!.widgetId, 'controls_list');
      final widgets = UiWidgets.of(engine.context);
      for (final c in custom.values) {
        expect(widgets.byId(c.widgetId), isNotNull, reason: c.widgetId);
      }
    });
  });

  group('the level', () {
    test('the camera frames every player through the Players group', () async {
      final world = await loadLevel();
      final group = world
          .findEntityByName('Players')!
          .getComponent<CameraTargetGroupComponent>()!;
      expect(group.members.single.target, const EntityTarget.tag('player'));
      final camera = world.findEntityByName('MainCamera')!;
      expect(
        camera.getComponent<VirtualCameraComponent>()!.follow,
        const EntityTarget.name('Players'),
      );
      expect(camera.getComponent<CameraGroupFramingComponent>(), isNotNull);
    });
  });

  group('on screen', () {
    Future<(Engine, GameSignals, GlobalKey<UiLayerState>)> show(
      WidgetTester tester,
    ) async {
      final (engine, signals) = (await tester.runAsync(() async {
        final started = await game();
        await JustGameUi.install(started.$1, read: readFile);
        return started;
      }))!;
      await tester.runAsync(() => loadLevel(engine.world));
      final screens = JustGameUi.of(engine)!.screens;
      final key = GlobalKey<UiLayerState>();
      await tester.pumpWidget(
        MaterialApp(
          home: SizedBox(
            width: 1280,
            height: 720,
            child: UiLayer(
              key: key,
              world: screens.world,
              navigator: screens.navigator,
              gameWorld: engine.world,
            ),
          ),
        ),
      );
      return (engine, signals, key);
    }

    Future<void> push(
      WidgetTester tester,
      Engine engine,
      GlobalKey<UiLayerState> key,
      String screen,
    ) async {
      UiActions.of(
        engine.context,
      ).run(UiAction('ui.push', screen), UiActionContext(world: engine.world));
      key.currentState!.sync();
      await tester.pumpAndSettle();
    }

    testWidgets('the HUD: coins, time, and a card per player', (tester) async {
      final (_, signals, key) = await show(tester);
      signals
        ..collected.value = 3
        ..collectibleTotal.value = 8
        ..levelTime.value = 65
        ..players[1].joined.value = true
        ..players[1].device.value = 'Gamepad';
      // The layer reads bindings when the game loop syncs it.
      key.currentState!.sync();
      await tester.pump();

      expect(find.text('3 / 8', findRichText: true), findsOneWidget);
      expect(find.text('01:05', findRichText: true), findsOneWidget);
      for (final p in ['P1', 'P2', 'P3', 'P4']) {
        expect(find.text(p), findsOneWidget);
      }
      expect(find.text('Gamepad'), findsOneWidget);
      expect(
        find.textContaining('to join'),
        findsNWidgets(2),
        reason: 'P3 and P4',
      );
      expect(find.text('Paused', findRichText: true), findsNothing);
    });

    testWidgets('the pause menu, with its way to the controls', (tester) async {
      final (engine, _, key) = await show(tester);
      await push(tester, engine, key, 'Pause');

      expect(find.text('Paused', findRichText: true), findsOneWidget);
      expect(find.text('Resume', findRichText: true), findsOneWidget);
      expect(find.text('Controls', findRichText: true), findsOneWidget);

      await tester.tap(find.text('Controls', findRichText: true));
      key.currentState!.sync();
      await tester.pumpAndSettle();
      expect(find.text('Back', findRichText: true), findsOneWidget);
    });

    testWidgets('the Controls screen lists player 1\'s bindings', (
      tester,
    ) async {
      final (engine, _, key) = await show(tester);
      engine.input.players.start(); // as the game session does
      InputTester(engine.input).tap(PhysicalKeyboardKey.keyW); // player 1 plays
      await push(tester, engine, key, 'Controls');

      // A row per binding in their scheme: Space, Z and K all jump.
      expect(find.text('Jump'), findsNWidgets(3));
      expect(find.text('Space'), findsOneWidget);
      expect(find.text('K'), findsOneWidget);
      expect(
        find.text('Move Up'),
        findsNWidgets(2),
        reason: 'WASD and the arrows',
      );
      expect(
        find.text('Navigate'),
        findsNothing,
        reason: 'menus are not rebindable',
      );
    });

    testWidgets('a lost controller says whose', (tester) async {
      final (engine, signals, key) = await show(tester);
      signals.lostPlayer.value = 1;
      await push(tester, engine, key, 'DeviceLost');
      expect(
        find.text('P2 lost their controller', findRichText: true),
        findsOneWidget,
      );
      expect(
        find.text('Play on without them', findRichText: true),
        findsOneWidget,
      );
    });

    testWidgets('the banner names the winner', (tester) async {
      final (engine, signals, key) = await show(tester);
      signals.winner.value = 2;
      await push(tester, engine, key, 'Complete');
      expect(
        find.text('P3 reached the goal', findRichText: true),
        findsOneWidget,
      );
    });
  });
}
