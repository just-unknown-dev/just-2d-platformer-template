// The level's camera through Pip's jumps: the shipped MainCamera and its
// Players group (read from the scene file, so a re-tuned camera is what is
// tested), Pip as the game spawns them, real physics, flat ground.
//
// A camera that leads with the vertical speed swings up past a jump and
// back down below it; this pins that it holds still instead.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/painting.dart' show Offset, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';

void main() {
  late World world;
  late Physics2DEngine physics;
  late CameraEngine cameras;
  late Entity pip;

  setUp(() {
    physics = PhysicsEngineFactory.create2D()..initialize();
    physics.setGravity(0, 2200);
    world = World()
      ..context.installAll(GameBoot.extensions)
      ..initialize();
    cameras = CameraEngine()..initialize(context: world.context);
    // The game's window, 1280 × 720: at the camera's zoom of 2, a view 360
    // tall, which a full jump (184) rises half of.
    cameras.mainCamera.viewportSize = const Size(1280, 720);
    world
      ..addSystem(PlayerControlSystem())
      ..addSystem(Physics2DSystem(physics))
      ..addSystem(MovementSystem());
    registerCameraSystems(world, cameras);

    // Flat ground, its top at y = 260, wide enough for the whole test.
    world.createEntityWithComponents([
      TransformComponent(position: Vector3(0, 300, 0)),
      RigidBody2DComponent(bodyType: Body2DType.static, lockRotation: true),
      Collider2DComponent(size: Vector2(8000, 80)),
      PlatformComponent(),
    ], name: 'Ground');

    // The level's own camera and group, as saved; the confiner is left
    // out — there are no level bounds here.
    final scene =
        jsonDecode(
              File('assets/scenes/platformer_2d.scene.json').readAsStringSync(),
            )
            as Map<String, dynamic>;
    for (final name in ['Players', 'MainCamera']) {
      final saved = (scene['entities'] as List).cast<Map>().firstWhere(
        (e) => e['name'] == name,
      );
      world.createEntityWithComponents([
        for (final json in (saved['components'] as List).cast<Map>())
          if (json['type'] != 'CameraConfinerComponent')
            world.context.definitions.decode(json.cast<String, dynamic>())!,
      ], name: name);
    }

    pip = GameBoot.spawnPlayer(world, const Offset(0, 200));
    // Landed and settled.
    step(world, 90);
  });

  tearDown(() {
    physics.dispose();
    world.dispose();
  });

  double cameraY() => cameras.mainCamera.position.dy;
  double pipY() => pip.getComponent<TransformComponent>()!.position.y;
  InputComponent input() => pip.getComponent<InputComponent>()!;

  test('the camera holds still through a full jump, and settles back', () {
    final restCamera = cameraY();
    final restPip = pipY();
    var highest = restPip;
    var cameraUp = 0.0, cameraDown = 0.0;
    for (var f = 0; f < 120; f++) {
      input().setDown('jump', f < 30);
      world.update(1 / 60);
      highest = math.min(highest, pipY());
      cameraUp = math.max(cameraUp, restCamera - cameraY());
      cameraDown = math.max(cameraDown, cameraY() - restCamera);
    }

    expect(restPip - highest, greaterThan(150), reason: 'a full jump');
    // The old framing rose 218 (further than Pip) and dipped 66 below.
    expect(cameraUp, lessThan(30), reason: 'it barely rises');
    expect(cameraDown, lessThan(1), reason: 'it never dips below');
    expect(pipY(), closeTo(restPip, 1));
    expect(cameraY(), closeTo(restCamera, 1), reason: 'the same shot');
  });

  test('a double jump lifts the camera, and Pip stays on screen', () {
    final restCamera = cameraY();
    final view = 720 / cameras.mainCamera.zoom;
    var top = 1.0;
    var cameraUp = 0.0;
    for (var f = 0; f < 150; f++) {
      input().setDown('jump', f < 20 || (f >= 26 && f < 46));
      world.update(1 / 60);
      cameraUp = math.max(cameraUp, restCamera - cameraY());
      // Pip's centre from the top of the view, as a fraction of it.
      top = math.min(top, (pipY() - (cameraY() - view / 2)) / view);
    }
    expect(cameraUp, greaterThan(100));
    expect(top, greaterThan(0.12), reason: 'never near the top edge');
    expect(cameraY(), closeTo(restCamera, 1));
  });
}

void step(World world, int frames) {
  for (var i = 0; i < frames; i++) {
    world.update(1 / 60);
  }
}
