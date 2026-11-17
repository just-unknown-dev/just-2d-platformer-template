// The editor must never reach a release build. A grep of the compiled output
// is the ground truth; this walks the import graph so the check runs with
// every test run instead of only after a full build.

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../tool/check_release_imports.dart';

void main() {
  test('nothing reachable from lib/main.dart imports the editor', () {
    expect(findForbiddenImports(File('lib/main.dart')), isEmpty);
  });

  test('the checker does see the editor from the editor entry point', () {
    // Guards the checker itself: if this were empty, the test above would be
    // passing for the wrong reason.
    expect(findForbiddenImports(File('lib/main_editor.dart')), isNotEmpty);
  });

  test("the store's items say what must not ship, and the checker listens", () {
    // Every installed editor tool, read from just_store.lock.json and each
    // item's just_store.json: installing one guards it with no edit here.
    final banned = storeForbidden(Directory.current);
    expect(
      banned,
      containsAll([
        'just_sprite_editor/',
        'just_animator_editor/',
        'just_rig_editor/',
        'just_input_editor/',
        'just_ui_editor/editor.dart',
        'just_platformer_kit/src/editor/',
      ]),
    );
    // The kits' runtime libraries do ship: they are not banned whole.
    expect(banned, isNot(contains('just_ui_editor/')));
    expect(banned, isNot(contains('just_platformer_kit/')));
  });
}
