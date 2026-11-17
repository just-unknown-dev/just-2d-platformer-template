// The release-build check (tool/check_release_build.dart) itself: what it
// looks for still exists, and it tells a clean build from one the editor
// reached. The check of a real build is run by hand after building; see the
// tool's header.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/check_release_build.dart';

/// Where the package and plugin checkouts live (see pubspec_overrides.yaml).
const _workspace = '../../JustGameEngine/just_game_engine_workspace';

/// Every Dart source in the editor's packages and plugins, read once.
final _editorSources = [
  for (final dir in [
    'packages/just_game_engine_editor',
    'packages/just_editor_core',
    'plugins/just_sprite_editor',
    'plugins/just_animator_editor',
    'plugins/just_rig_editor',
    'plugins/just_input_editor',
    'plugins/just_platformer_kit',
    'plugins/just_ui_editor',
  ])
    for (final f in Directory(
      '$_workspace/$dir/lib',
    ).listSync(recursive: true))
      if (f is File && f.path.endsWith('.dart')) f.readAsStringSync(),
].join('\n');

void main() {
  group('what it looks for', () {
    test('each class it names is still declared in an editor package', () {
      for (final name in editorClassNames) {
        expect(
          RegExp(r'\bclass ' + name + r'\b').hasMatch(_editorSources),
          isTrue,
          reason: '$name: rename it here too, or the check finds nothing',
        );
      }
    });

    test('each string it names is still in an editor package', () {
      for (final s in editorStrings) {
        expect(
          _editorSources.contains("'$s'"),
          isTrue,
          reason: '"$s": change it here too, or the check finds nothing',
        );
      }
    });

    test('the game marker is in the game', () {
      expect(File('lib/main.dart').readAsStringSync(), contains(gameMarker));
    });
  });

  group('reading a build', () {
    test('finds editor names; only string literals on the web', () {
      const code = 'xx Runtime editor initialized. xx LevelDesignerSession xx';
      expect(editorMarkersIn(code, classNames: true), [
        'Runtime editor initialized.',
        'LevelDesignerSession',
      ]);
      expect(editorMarkersIn(code, classNames: false), [
        'Runtime editor initialized.',
      ]);
      expect(editorMarkersIn('GameUi MaterialApp', classNames: true), isEmpty);
    });

    test('tells an obfuscated snapshot', () {
      expect(looksObfuscated('a MaterialApp b'), isFalse);
      expect(looksObfuscated('a xQ3 b'), isTrue);
    });

    test('reads the plugins a CMake build links', () {
      const cmake = '''
list(APPEND FLUTTER_PLUGIN_LIST
  just_audio_engine
  just_gamepads
)

list(APPEND FLUTTER_FFI_PLUGIN_LIST
  jni
)
''';
      expect(linkedPlugins(cmake), {
        'just_audio_engine',
        'just_gamepads',
        'jni',
      });
    });

    test(
      "knows this project's dev-only plugins: the editor's file dialogs",
      () {
        expect(
          devOnlyPlugins(Directory.current, 'windows'),
          contains('file_selector_windows'),
        );
        expect(
          devOnlyPlugins(Directory.current, 'windows'),
          isNot(contains('just_gamepads')),
        );
      },
    );
  });

  group('a web build', () {
    late Directory root;
    setUp(() {
      root = Directory.systemTemp.createTempSync('release_check');
      Directory('${root.path}/build/web').createSync(recursive: true);
    });
    tearDown(() => root.deleteSync(recursive: true));

    void build(String js) =>
        File('${root.path}/build/web/main.dart.js').writeAsStringSync(js);

    test('without the editor passes', () {
      build('a("$gameMarker");b()');
      expect(checkReleaseBuild(root, 'web').ok, isTrue);
    });

    test('with the editor fails, naming what it found', () {
      build('a("$gameMarker");b("Just Runtime Editor")');
      final report = checkReleaseBuild(root, 'web');
      expect(report.ok, isFalse);
      expect(report.errors.single, contains('Just Runtime Editor'));
    });

    test('that is not this app is refused', () {
      build('a("another game")');
      expect(
        checkReleaseBuild(root, 'web').errors.single,
        contains(gameMarker),
      );
    });

    test('missing is refused, saying how to make one', () {
      root.deleteSync(recursive: true);
      root.createSync();
      expect(
        checkReleaseBuild(root, 'web').errors.single,
        contains('flutter build web --release'),
      );
    });
  });
}
