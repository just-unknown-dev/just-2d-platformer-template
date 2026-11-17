// The editor's view of the game, made again after each hot reload.
//
// A hot reload runs nothing again — not main, not a constructor — so what
// lib/main_editor.dart hands the editor from code goes through
// EditorWiring, which the editor runs after every reload. Running it again
// must add what the code added and change nothing else.

import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine_editor/just_game_engine_editor.dart';
import 'package:just_inputs/testing.dart';
import 'package:just_2d_platformer_template/editor/editor_wiring.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';
import 'package:just_ui_editor/just_ui_editor.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Engine engine;
  late JustGameEditorPlugin plugin;
  var wired = 0;

  setUp(() async {
    final pads = FakeGamepadSource();
    addTearDown(pads.dispose);
    engine = await GameBoot.boot(gamepads: pads);
    addTearDown(engine.dispose);
    EditorWiring.registerInterface(engine);
    wired = 0;
    plugin = JustGameEditorPlugin(
      engine: engine,
      modules: EditorWiring.modules(),
      spawners: GameBoot.spawners,
      onReassemble: (p) {
        wired++;
        EditorWiring.wire(engine, p);
      },
    );
    addTearDown(plugin.dispose);
  });

  test('wiring again changes nothing that did not change', () {
    final systems = [...engine.world.systems];
    final modules = [...plugin.scope.modules.all];

    EditorWiring.wire(engine, plugin);
    EditorWiring.wire(engine, plugin);

    expect(engine.world.systems, systems, reason: 'no system twice');
    expect(plugin.scope.modules.all, modules, reason: 'the same instances');
    expect(plugin.spawners.map((s) => s.id), [GameSpawners.player]);
    expect(UiBindings.of(engine.context).has('coins'), isTrue);
  });

  test('a system the game added since launch starts running', () {
    // As if HealthSystem had been added to GameBoot.systems after launch.
    final health = engine.world.systems.whereType<HealthSystem>().single;
    engine.world.removeSystem(health);

    EditorWiring.wire(engine, plugin);

    expect(engine.world.systems.whereType<HealthSystem>(), hasLength(1));
  });

  test("a module taken out of the code leaves; one put back joins", () {
    final ids = [for (final m in plugin.scope.modules.all) m.id];
    final last = ids.last;
    plugin.scope.modules.unregister(last);

    EditorWiring.wire(engine, plugin);

    expect([for (final m in plugin.scope.modules.all) m.id], ids);
  });

  test("the editor's hot reload runs the wiring", () {
    plugin.scope.spawners.value = const [];

    plugin.reassemble();

    expect(wired, 1);
    expect(plugin.spawners.map((s) => s.id), [GameSpawners.player]);
  });
}
