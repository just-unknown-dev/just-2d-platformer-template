// The Asset Store's generated registries — the editor modules and engine
// extensions the installed items bring — must match just_store.lock.json:
// a stale file registers the wrong modules, or misses a kit's components.

import 'package:flutter_test/flutter_test.dart';
import 'package:just_asset_store/just_asset_store.dart';

void main() {
  test("the store's generated files match the lockfile", () {
    expect(
      StoreRegistry.outdated(StoreProject('.')),
      isEmpty,
      reason: 'Run `dart run just_asset_store:just_plugin store generate`.',
    );
  });

  test('the first-party packages are listed as store items', () {
    final items = StoreProject('.').readLock().items;
    expect(
      items.keys,
      containsAll([
        'just_game_engine_editor',
        'just_sprite_editor',
        'just_animator_editor',
        'just_rig_editor',
        'just_input_editor',
        'just_ui_editor',
        'just_platformer_kit',
      ]),
    );
    expect(items['just_game_engine_editor']!.system, isTrue);
    expect(items['just_platformer_kit']!.kind, ItemKind.kit);
    expect(items['just_input_editor']!.kind, ItemKind.editorExtension);
    expect(items['just_input_editor']!.isDevDependency, isTrue);
    expect(items['just_animator_editor']!.kind, ItemKind.editorExtension);
    expect(items['just_animator_editor']!.isDevDependency, isTrue);
    expect(items['just_rig_editor']!.kind, ItemKind.editorExtension);
    expect(items['just_rig_editor']!.isDevDependency, isTrue);
  });
}
