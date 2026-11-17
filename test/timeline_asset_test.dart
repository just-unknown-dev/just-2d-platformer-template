// The 2D level's timelines ship, are sound, and play in a world with no
// editor.

import 'dart:io';

import 'package:flutter/painting.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';

TimelineAsset _load(String name) =>
    TimelineAsset.parse(File('assets/timelines/$name.timeline.json').readAsStringSync());

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('every timeline the 2D level plays is sound', () {
    for (final name in ['gem_bob', 'cave_mood', 'dusk', 'shrine_open']) {
      expect(_load(name).validate(), isEmpty, reason: name);
    }
  });

  test('gem_bob bobs any entity, from wherever it stands, and comes back', () {
    final asset = _load('gem_bob');
    expect(asset.wrap, TimelineWrap.loop);

    final world = World();
    registerSpriteSystems(world, timelineLoader: (_) async => asset);
    final gems = [
      for (final y in [100.0, 340.0])
        world.createEntityWithComponents([
          TransformComponent(position: Vector3(0, y, 0)),
          TimelinePlayerComponent(inline: asset, playOnStart: true),
        ]),
    ];
    double yOf(Entity e) => e.getComponent<TransformComponent>()!.position.y;

    world.update(0);
    world.update(0.8);
    expect(yOf(gems[0]), closeTo(94, 1e-6));
    expect(yOf(gems[1]), closeTo(334, 1e-6));
    world.update(0.4);
    expect(yOf(gems[0]), inExclusiveRange(94, 100), reason: 'eased, on the way');
    world.update(0.4);
    world.update(1.6);
    expect(yOf(gems[0]), closeTo(100, 1e-6), reason: 'a whole loop later');
  });

  test('cave_mood turns the daylight to the cave\'s', () {
    final asset = _load('cave_mood');
    // A world that knows the game's components, as the game's does: the
    // track finds the light's field through them.
    final world = World()
      ..context.installAll(GameBoot.extensions)
      ..initialize();
    addTearDown(world.dispose);
    registerSpriteSystems(world, timelineLoader: (_) async => asset);
    final light = world.createEntityWithComponents([
      Lighting2DComponent(ambient: const Color(0xFFFFFFFF)),
    ], name: 'Lighting');
    world.createEntityWithComponents([
      TimelinePlayerComponent(inline: asset, playOnStart: true),
    ]);
    world.update(0);
    for (var i = 0; i < 10; i++) {
      world.update(asset.duration / 8);
    }
    final ambient = light.getComponent<Lighting2DComponent>()!.ambient;
    expect(ambient.toARGB32(), isNot(0xFFFFFFFF));
    expect(ambient.r, lessThan(0.5), reason: 'dark in there');
  });
}
