// A player hit flashes white and fades back; anyone else hit does not, and
// the material file the flash is drawn through is one the game ships.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';
import 'package:just_2d_platformer_template/game/fx/hit_flash.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late World world;

  setUp(() {
    world = World()..initialize();
    world.addSystem(HitFlashSystem());
    addTearDown(world.dispose);
  });

  test('a player hit flashes at once and fades to nothing', () {
    final player = world.createEntityWithComponents([
      TransformComponent(),
      PlayerControlComponent(),
      Material2DComponent(material: HitFlashSystem.material),
    ]);
    final m = player.getComponent<Material2DComponent>()!;
    world.events.fire(EntityDamagedEvent(entity: player, amount: 1));
    expect(m[HitFlashSystem.key], 1.0);
    world.update(HitFlashSystem.fade / 2);
    final half = m[HitFlashSystem.key]! as double;
    expect(half, inExclusiveRange(0, 1));
    world.update(HitFlashSystem.fade);
    expect(m[HitFlashSystem.key], isNull, reason: "the material's own again");
    expect(m.overrides, isEmpty);
  });

  test('something else hit does not flash', () {
    final crate = world.createEntityWithComponents([
      TransformComponent(),
      Material2DComponent(material: HitFlashSystem.material),
    ]);
    world.events.fire(EntityDamagedEvent(entity: crate, amount: 1));
    expect(crate.getComponent<Material2DComponent>()!.overrides, isEmpty);
  });

  test('every player is drawn through the flash, a file the game ships', () {
    final w = World()..initialize();
    addTearDown(w.dispose);
    final player = GameBoot.spawnPlayer(w, Offset.zero);
    expect(
      player.getComponent<Material2DComponent>()?.material,
      HitFlashSystem.material,
    );
    final file = Material2DFile.parse(
      File(HitFlashSystem.material).readAsStringSync(),
    );
    expect(file.isOn('flash'), isTrue);
    expect(file.number(HitFlashSystem.key), 0, reason: 'off until a hit');
    expect(
      File('pubspec.yaml').readAsStringSync(),
      contains('- assets/materials/'),
    );
  });
}
