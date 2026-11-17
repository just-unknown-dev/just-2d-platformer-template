// Pins the camera wiring for ECS rendering.
//
// RenderingEngine calls canvas.restore() — ending the camera transform —
// *before* invoking its overlayHooks, which is where world.render runs. So a
// RenderSystem constructed without a camera draws every entity with its world
// coordinates used as raw screen pixels: the level piles into the top-left and
// nothing responds to panning or zooming.
//
// That failure is invisible to every other test here, because physics,
// gameplay and serialization all work perfectly on entities that are simply
// drawn in the wrong place. Hence this test.

import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';

void main() {
  // The engine's cache and audio subsystems need a binding to initialize.
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the ECS render system applies the camera itself', () async {
    // Built as the game builds it: the engine's standard systems, then the
    // game's own.
    final engine = Engine(config: GameBoot.config);
    addTearDown(engine.dispose);
    await engine.initialize();

    GameBoot.registerSystems(engine);

    final render = engine.world.getSystem<RenderSystem>();
    expect(
      render,
      isNotNull,
      reason: "GameBoot's engine should have a RenderSystem",
    );
    expect(
      render!.camera,
      isNotNull,
      reason:
          'without a camera, entities render in screen space — see '
          'registerDefaultSystems',
    );
    expect(
      render.cameraAppliedExternally,
      isFalse,
      reason: 'nothing applies the camera before world.render',
    );

    // Every other system that draws in world space needs the same camera,
    // or what it draws lands at world coordinates read as screen pixels. The
    // collider outlines did exactly that once: a stray outline in the corner
    // of the viewport for any platform at positive coordinates.
    final worldDrawers = <String, GameCamera?>{
      'CheckpointSystem': engine.world.getSystem<CheckpointSystem>()?.camera,
      'ParallaxRectSystem': engine.world
          .getSystem<ParallaxRectSystem>()
          ?.camera,
    };
    worldDrawers.forEach((system, camera) {
      expect(
        camera,
        same(render.camera),
        reason: '$system draws in world space and needs the render camera',
      );
    });

    engine.dispose();
  });
}
