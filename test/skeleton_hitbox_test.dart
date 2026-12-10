// SkeletonHitboxSystem: a 2-D skeleton's box parts hurt a player inside
// them — while they are shown, and only then. The Rockclaw crab's claw
// boxes are hidden until its snip shows them.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';
import 'package:just_2d_platformer_template/game/enemies/skeleton_hitbox_system.dart';

/// Atlases read from disk, their pictures blank: boxes need no pixels.
class _Loader extends SpriteAssetLoader {
  @override
  Future<ui.Image> loadImage(String path) async => _image();

  @override
  Future<SpriteAtlas> loadAtlas(String path) async => SpriteAtlas.fromJson(
    jsonDecode(await File(path).readAsString()) as Map<String, dynamic>,
    loadImage: (_) async => _image(),
  );

  static ui.Image _image() {
    final recorder = ui.PictureRecorder();
    ui.Canvas(recorder).drawPaint(ui.Paint());
    return recorder.endRecording().toImageSync(4, 4);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late World world;
  late Entity crab, player;
  final hits = <EntityDamagedEvent>[];

  setUp(() {
    hits.clear();
    final context = EngineContext()..sprites = _Loader();
    // The skeleton files, read from disk rather than the asset bundle.
    context.skeletons2D.readText = (path) => File(path).readAsString();
    world = World(context: context)
      ..context.installAll(GameBoot.extensions)
      ..initialize();
    world
      ..addSystem(Skeleton2DSystem())
      ..addSystem(SkeletonHitboxSystem());
    world.events.on<EntityDamagedEvent>(hits.add);
    crab = world.createEntityWithComponents([
      TransformComponent(position: Vector3(0, 0, 0)),
      Skeleton2DComponent(skeleton: 'assets/skeletons/crab.skeleton2d.json', scale: 0.5),
    ], name: 'Crab');
    player = world.createEntityWithComponents([
      TransformComponent(position: Vector3(500, 0, 0)),
      VelocityComponent(),
      PlayerControlComponent(),
      HealthComponent(maxHealth: 3),
    ], name: 'Player');
  });
  tearDown(() => world.dispose());

  Future<void> ready() async {
    for (var i = 0; i < 50 && crab.getComponent<Skeleton2DComponent>()!.instance == null; i++) {
      world.update(1 / 60);
      await pumpEventQueue();
    }
    expect(crab.getComponent<Skeleton2DComponent>()!.instance, isNotNull);
  }

  /// The middle of the claw box [slot] when it shows.
  Offset boxMiddle(String slot) {
    final box = skeletonBoxes2D(crab)[slot]!;
    var x = 0.0, y = 0.0;
    for (final p in box) {
      x += p.dx;
      y += p.dy;
    }
    return Offset(x / box.length, y / box.length);
  }

  test('the crab file has its claw boxes, hidden until a snip', () {
    final file = jsonDecode(File('assets/skeletons/crab.skeleton2d.json').readAsStringSync()) as Map;
    final slots = [for (final s in file['slots'] as List) (s as Map)['name']];
    expect(slots, containsAll(['clawL hitbox', 'clawR hitbox']));
  });

  test('a hidden box hurts nobody; a shown one hurts whoever is in it', () async {
    await ready();
    expect(skeletonBoxes2D(crab), isEmpty, reason: 'hidden in the setup pose');

    final instance = crab.getComponent<Skeleton2DComponent>()!.instance!;
    instance.setAttachment('clawR hitbox', 'hit');
    world.update(1 / 60);
    final middle = boxMiddle('clawR hitbox');
    // Not in it: nothing.
    world.update(1 / 60);
    expect(hits, isEmpty);

    player.getComponent<TransformComponent>()!.setPositionXY(middle.dx, middle.dy);
    world.update(1 / 60);
    expect(hits, hasLength(1));
    expect(hits.single.entity, player);
    expect(hits.single.sourceEntity, crab);
    expect(player.getComponent<HealthComponent>()!.health, 2);
    // Thrown away from the crab, and safe for a moment.
    expect(player.getComponent<VelocityComponent>()!.velocity.y, lessThan(0));
    world.update(1 / 60);
    expect(hits, hasLength(1), reason: 'a second of safety');

    instance.setAttachment('clawR hitbox', null);
  });
}
