// Brings the project's scene and timeline files up to the engine's current
// formats, in place.
//
//     flutter test tool/migrate_assets.dart
//
// (The Flutter test runner, not `dart run`: the engine uses dart:ui.)
//
// Loading already migrates in memory — the game and the editor both read old
// files — so this is only for keeping the files in the repository current:
// run it after the engine's format moves on, or after a kit renames one of
// its saved components, and review the diff. A file already current that
// names nothing a kit renamed is left untouched. What a migration noticed
// along the way (a parent offset that disagreed with where its entity was,
// say) is printed.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';

const _pretty = JsonEncoder.withIndent('  ');

void main() {
  test('migrate the project\'s scenes and timelines', () {
    // A kit brings its own migration rules with its extension.
    final context = EngineContext(extensions: const [PlatformerKit.extension]);
    addTearDown(context.dispose);

    var changed = 0;
    for (final file in _files('assets/scenes', '.scene.json')) {
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final from = SceneFormat.versionOf(json);
      if (from > SceneFormat.current) continue;
      final migration = SceneFormat.migrateWithReport(
        json,
        hooks: context.migrations,
      );
      // Renames apply at every format: a current scene can change too.
      if (!migration.migrated) continue;
      final out = migration.scene;
      file.writeAsStringSync(_pretty.convert(out));
      changed++;
      stdout.writeln(
        from < SceneFormat.current
            ? '${file.path}: scene format $from → ${out['version']}'
            : '${file.path}: renamed components',
      );
      for (final note in migration.notes) {
        stdout.writeln('  $note');
      }
      for (final name in migration.needsAtlas) {
        stdout.writeln('  $name: export an atlas for its sprite sheet');
      }
    }
    for (final file in _files('assets/timelines', '.timeline.json')) {
      final json = jsonDecode(file.readAsStringSync()) as Map<String, dynamic>;
      final from = TimelineFormat.versionOf(json);
      if (from > TimelineFormat.current) continue;
      final out = TimelineFormat.migrate(json, hooks: context.migrations);
      // A current timeline naming nothing a kit renamed comes back as is.
      if (identical(out, json)) continue;
      final text = file.readAsStringSync();
      final onlyVersion =
          jsonEncode({...out, 'formatVersion': null}) ==
          jsonEncode({...json, 'formatVersion': null});
      // A timeline whose tracks did not change keeps its own layout —
      // samples are laid out by hand, a key to a line.
      file.writeAsStringSync(
        onlyVersion && text.contains(RegExp(r'"formatVersion":\s*\d+'))
            ? text.replaceFirst(
                RegExp(r'"formatVersion":\s*\d+'),
                '"formatVersion": ${out['formatVersion']}',
              )
            : _pretty.convert(out),
      );
      changed++;
      stdout.writeln(
        from < TimelineFormat.current
            ? '${file.path}: timeline format $from → ${out['formatVersion']}'
            : '${file.path}: renamed components',
      );
    }
    stdout.writeln('$changed file(s) migrated.');
  });
}

Iterable<File> _files(String dir, String suffix) {
  final d = Directory(dir);
  if (!d.existsSync()) return const [];
  return d
      .listSync()
      .whereType<File>()
      .where((f) => f.path.endsWith(suffix))
      .toList()
    ..sort((a, b) => a.path.compareTo(b.path));
}
