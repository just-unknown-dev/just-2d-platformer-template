// The player, end to end: a sheet and atlas as the Sprite Studio exports
// them, the shipped animator graph, and clips chosen from how the character
// moves — with no animation code in the game.
//
// The art is made here rather than read from assets/sprites/pip.png: that
// file is the artist's to redraw, and this is about the wiring, not the
// drawing. The graph is the shipped one.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/painting.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';
import 'package:just_sprite_editor/document.dart';

/// Reads the project's asset files, as the asset bundle would serve them.
class _DiskLoader extends SpriteAssetLoader {
  @override
  Future<ui.Image> loadImage(String path) async {
    final codec = await ui.instantiateImageCodec(
      await File(path).readAsBytes(),
    );
    return (await codec.getNextFrame()).image;
  }

  @override
  Future<SpriteAtlas> loadAtlas(String path) async => SpriteAtlas.fromJson(
    jsonDecode(await File(path).readAsString()) as Map<String, dynamic>,
    basePath: '${File(path).parent.path.replaceAll('\\', '/')}/',
    jsonPath: path,
    loadImage: loadImage,
  );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('the shipped files are what pubspec.yaml bundles', () {
    final pubspec = File('pubspec.yaml').readAsStringSync();
    expect(pubspec, contains('- assets/sprites/'));
    expect(pubspec, contains('- assets/animators/'));
    for (final f in const ['pip.png', 'pip.json', 'pip.jsprite']) {
      expect(File('assets/sprites/$f').existsSync(), isTrue, reason: f);
    }
    final graph = AnimatorGraph.parse(
      File('assets/animators/pip.animator.json').readAsStringSync(),
    );
    expect(graph.validate(), isEmpty);
    // Every binding the graph names exists once the kit is installed.
    final context = EngineContext(extensions: GameBoot.extensions);
    addTearDown(context.dispose);
    for (final p in graph.parameters) {
      // `stunned` is the game's to set (LevelEffects2DSystem), not bound.
      if (p.binding == null) continue;
      expect(
        context.animatorBindings.of(p.binding!),
        isNotNull,
        reason: p.name,
      );
    }
  });

  /// A sprite with the clips the graph names, exported as the studio would.
  String writeSprite(Directory dir) {
    final doc = SpriteDocument(width: 16, height: 24);
    final layer = doc.addLayer(name: 'Player');
    for (var i = 0; i < 9; i++) {
      final frame = doc.addFrame(durationMs: 100);
      doc.ensureCel(layer.id, frame.id).fill(0xFF000000 | (i + 1) * 25);
    }
    doc.tags.addAll([
      SpriteTag(name: 'idle', from: 0, to: 1),
      SpriteTag(name: 'run', from: 2, to: 3),
      SpriteTag(name: 'jump', from: 4, to: 4, loop: false),
      SpriteTag(name: 'fall', from: 5, to: 5, loop: false),
      SpriteTag(name: 'land', from: 6, to: 6, loop: false),
      SpriteTag(name: 'double_jump', from: 7, to: 7, loop: false),
      SpriteTag(name: 'hurt', from: 8, to: 8, loop: false),
    ]);
    final export = SheetExporter.export(
      doc,
      name: 'pip',
      imageFile: 'pip.png',
      // As tool/make_2d_sprites.dart exports it: 2×, so a 24-pixel-tall
      // character is 48 tall in the world.
      options: const SheetExportOptions(padding: 1, scale: 2),
    );
    File('${dir.path}/pip.png').writeAsBytesSync(export.pngBytes);
    File('${dir.path}/pip.json').writeAsStringSync(export.jsonText);
    return '${dir.path.replaceAll(r'\', '/')}/pip.json';
  }

  testWidgets('idle, run, jump, fall — from velocity and the ground alone', (
    tester,
  ) async {
    final dir = Directory.systemTemp.createTempSync('player_anim');
    addTearDown(() => dir.deleteSync(recursive: true));
    final atlasPath = writeSprite(dir);

    final world = World()..context.installAll(GameBoot.extensions);
    addTearDown(world.dispose);
    registerSpriteSystems(
      world,
      loader: _DiskLoader(),
      graphLoader: (path) async =>
          AnimatorGraph.parse(await File(path).readAsString()),
    );
    final player = GameBoot.spawnPlayer(world, Offset.zero);
    final sprite = player.getComponent<SpriteAnimationComponent>()!
      // The art lives in the test's own folder; the graph is the real one.
      ..atlasPath = atlasPath;
    final animator = player.getComponent<AnimatorComponent>()!;
    final control = player.getComponent<PlayerControlComponent>()!;
    final velocity = player.getComponent<VelocityComponent>()!.velocity;

    // Real files, real image decoding: the loads have to start — and finish
    // — on the real clock, not the test's fake one.
    await tester.runAsync(() async {
      world.update(0);
      for (var i = 0; i < 100; i++) {
        await Future<void>.delayed(const Duration(milliseconds: 20));
        final system = world.systems.whereType<SpriteAnimationSystem>().single;
        final animators = world.systems.whereType<AnimatorSystem>().single;
        if (system.atlasOf(player) != null &&
            animators.graphOf(player) != null) {
          break;
        }
      }
    });
    world.update(0);

    final atlas = world.systems
        .whereType<SpriteAnimationSystem>()
        .single
        .atlasOf(player)!;
    expect(atlas.clipNames, containsAll(['idle', 'run', 'jump', 'fall', 'land']));
    // Exported at 2×: the character is 32 × 48 in the world, as its body is.
    expect(atlas.requireRegion('pip 0').sourceSize, const Size(32, 48));
    expect(
      animator.graphPath,
      'assets/animators/pip.animator.json',
      reason: 'the shipped graph, not one made up here',
    );
    expect(atlas.requireClip('jump').loop, isFalse);

    void step() => world.update(1 / 60);
    control.isGrounded = true;
    step();
    expect(animator.currentState, 'idle');

    velocity.x = -180;
    final steps = <String>[];
    final sub = world.systems
        .whereType<AnimatorSystem>()
        .single
        .events
        .listen((e) => steps.add(e.name));
    addTearDown(sub.cancel);
    step();
    expect((animator.currentState, sprite.playingClip), ('run', 'run'));
    expect(
      sprite.playingFlipX,
      isTrue,
      reason: 'drawn facing right, running left',
    );
    // Each foot as it lands, on the animator's own clock: two a loop.
    for (var i = 0; i < 60; i++) {
      step();
    }
    expect(steps, isNotEmpty);
    expect(steps.toSet(), {'footstep'});

    // The Action slot plays a clip over the run, then gives it back.
    animator.playAction('jump', fadeOut: 0);
    step();
    expect(animator.isPlayingAction(slot: 'Action'), isTrue);
    expect(sprite.playingClip, 'jump');
    expect(animator.currentState, 'run', reason: 'the states go on below');
    for (var i = 0; i < 60; i++) {
      step();
    }
    expect(animator.isPlayingAction(), isFalse);
    expect(sprite.playingClip, 'run');

    control.isGrounded = false;
    velocity.y = -600; // screen space: up
    step();
    expect(animator.currentState, 'jump');
    velocity.y = 300;
    step();
    expect(animator.currentState, 'fall');

    control.isGrounded = true;
    velocity
      ..x = 0
      ..y = 0;
    step();
    expect(animator.currentState, 'land', reason: 'a landing first');
    for (var i = 0; i < 30; i++) {
      step();
    }
    expect(animator.currentState, 'idle');

    // A second jump rolls.
    control
      ..isGrounded = false
      ..jumpsUsed = 2;
    velocity.y = -600;
    step();
    expect(animator.currentState, 'double_jump');

    // A hit shows: the game sets `stunned` for a moment.
    animator.parameters['stunned'] = true;
    step();
    expect(animator.currentState, 'hurt');

    final renderable = player.getComponent<RenderableComponent>()!.renderable;
    expect((renderable as Sprite).image, isNotNull);
    expect(
      renderable.filterQuality,
      ui.FilterQuality.none,
      reason: 'pixel art',
    );
  });
}
