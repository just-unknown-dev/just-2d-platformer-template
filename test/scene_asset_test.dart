// The shipped levels are the current format and load with nothing but the
// runtime.
//
// This file imports no editor code on purpose; a level the game ships must
// need none.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('platformer_2d is the current scene format and loads editor-free', () async {
    final json = jsonDecode(
      File('assets/scenes/platformer_2d.scene.json').readAsStringSync(),
    ) as Map<String, dynamic>;
    expect(SceneFormat.versionOf(json), SceneFormat.current);
    expect(json['mode'], '2d');
    for (final entity in (json['entities'] as List).cast<Map>()) {
      // An entity is its components, or an instance of a prefab.
      if (entity.containsKey('prefab')) continue;
      for (final c in (entity['components'] as List).cast<Map>()) {
        expect(c.keys.toSet(), {'type', 'fields'}, reason: '${c['type']}');
      }
    }

    final world = World()
      ..context.installAll(GameBoot.extensions)
      ..initialize();
    addTearDown(world.dispose);
    final loaded = await SceneLoader.loadAsset(world, SceneAssets.pathFor('platformer_2d'));
    // Not a fixed count: the level is authored in the editor, and a test
    // that breaks every time a platform is added tests nothing.
    expect(loaded, isNotEmpty);
    // The level carries its own camera: it follows everyone playing,
    // through the Players group.
    final camera = world.findEntityByName('MainCamera')!;
    expect(
      camera.getComponent<VirtualCameraComponent>()!.follow,
      const EntityTarget.name('Players'),
    );
    expect(camera.hasComponent<CameraFramingComponent>(), isTrue);
    // …and holds its height through jumps (test/camera_jump_test.dart).
    expect(camera.hasComponent<CameraPlatformSnapComponent>(), isTrue);
    // Its tile map is a file of its own.
    final map = world.findEntityByName('Level Map')!.getComponent<LevelMapComponent>()!;
    expect(map.mapPath, 'assets/maps/platformer_2d.map.json');
    expect(File(map.mapPath).existsSync(), isTrue);
  });
}
