// The Input Actions editor (just_input_editor) in this game's editor: its
// button beside the sprite brush, and a save of the game's own controls
// changing the running game at once. The module's own behaviour is tested
// in its package.

import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine_editor/just_game_engine_editor.dart';
import 'package:just_input_editor/just_input_editor.dart';
import 'package:just_inputs/testing.dart';
import 'package:just_2d_platformer_template/game/input/game_input.dart';
import 'package:just_sprite_editor/editor.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('its button sits right after the sprite brush', () {
    final scope = EditorScope(
      world: World(),
      modules: [
        InputEditorModule(assetPath: GameInput.assetPath),
        SpriteStudioModule(),
      ],
    );
    final ids = scope.toolbarButtons.map((b) => b.id).toList();
    expect(
      ids.indexOf('input_editor.open'),
      ids.indexOf('sprite_studio.open') + 1,
    );
  });

  testWidgets(
    'a save from the workspace changes the running game\'s controls',
    (tester) async {
      final (engine, root) = (await tester.runAsync(() async {
        final engine = Engine();
        addTearDown(engine.dispose);
        await engine.initialize();
        await GameInput.install(engine, gamepads: FakeGamepadSource());
        final root = await Directory.systemTemp.createTemp('input_module');
        final file = File('${root.path}/${GameInput.assetPath}');
        await file.parent.create(recursive: true);
        await File(GameInput.assetPath).copy(file.path);
        return (engine, root);
      }))!;
      addTearDown(() {
        // Windows may still hold the folder for a moment; it is a temp one.
        try {
          root.deleteSync(recursive: true);
        } on FileSystemException catch (_) {}
      });

      final module = InputEditorModule(
        root: root.path,
        assetPath: GameInput.assetPath,
        gamepads: FakeGamepadSource(),
      );
      final scope = EditorScope(engine: engine, modules: [module]);
      tester.view.physicalSize = const Size(1600, 1000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        MaterialApp(
          home: Builder(
            builder: (context) => module.workspaces.single.build(
              context,
              WorkspaceContext(
                scope: scope,
                onClose: () {},
                path: GameInput.assetPath,
              ),
            ),
          ),
        ),
      );
      // The file is read for real: let real time pass until it is in.
      final state = tester.state<InputEditorState>(find.byType(InputEditor));
      for (var i = 0; i < 50 && state.session == null; i++) {
        await tester.runAsync(
          () => Future<void>.delayed(const Duration(milliseconds: 20)),
        );
        await tester.pump();
      }
      expect(state.session!.asset.name, 'game');
      state.session!.edit('Rename jump', (a) {
        final id = a.findAction('player/jump')!.action.id;
        return AssetEdits.updateAction(
          a,
          id,
          (x) => x.copyWith(displayName: 'Hop'),
        );
      });
      await tester.runAsync(state.save);

      expect(
        engine.input.asset.findAction('player/jump')!.action.displayName,
        'Hop',
      );
      final onDisk = InputActionAsset.parse(
        File('${root.path}/${GameInput.assetPath}').readAsStringSync(),
      );
      expect(onDisk.findAction('player/jump')!.action.displayName, 'Hop');
    },
  );
}
