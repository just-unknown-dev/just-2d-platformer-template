// Draws the 2D level's sprites and writes what the editor would on Save:
//
// - animated sheets as the Sprite Studio exports them (a .jsprite project,
//   the PNG sheet and its atlas JSON, clips as tags): Pip, the slimes, the
//   bat, the coin, the checkpoint lantern and the shrine's portal;
// - single pictures as PNGs: props, platforms, crystals, trees, ruins, the
//   waterfall, clouds and the distant layers, and the cave wall with its
//   normal map;
// - the golem: its parts atlas, its .skeleton2d.json (as Rig Studio keeps
//   it) and its animator graph;
// - the animator graphs for Pip, the slimes and the bat.
//
//     flutter test tool/make_2d_sprites.dart
//
// Everything is drawn in art pixels and written two screen pixels to one,
// so a sprite's size in the world is its PNG's size. Open any of these in
// the editor to change it; this script is only how they got here.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine_editor/materials.dart';

import 'art/backdrops.dart';
import 'art/creatures.dart';
import 'art/golem.dart';
import 'art/pip.dart';
import 'art/pixel_kit.dart';
import 'art/props.dart';

const _sprites = 'assets/sprites';
const _animators = 'assets/animators';
const _skeletons = 'assets/skeletons';

void main() {
  setUpAll(() {
    Directory(_sprites).createSync(recursive: true);
    Directory(_animators).createSync(recursive: true);
    Directory(_skeletons).createSync(recursive: true);
  });

  test('pip', () {
    _sheet('pip', {
      for (final e in pipClips.entries)
        e.key: ([for (final p in e.value.$1) drawPip(p)], e.value.$2, e.value.$3),
      'double_jump': (pipRoll(), 70, false),
    });
    _graph('pip', _pipGraph());
  });

  test('creatures and pickups', () {
    _sheet('slime_green', {'walk': (slimeHop(greenSlime), 140, true)});
    _sheet('slime_ember', {'walk': (slimeHop(emberSlime, angry: true), 100, true)});
    _sheet('bat', {'fly': (batFlap(), 80, true)});
    _sheet('coin', {'spin': (coinSpin(), 90, true)});
    _sheet('checkpoint', {
      'off': ([drawCheckpoint(null)], 200, true),
      'lit': ([drawCheckpoint(0), drawCheckpoint(1), drawCheckpoint(2)], 140, true),
    });
    _sheet('portal', {
      'swirl': ([for (var i = 0; i < 4; i++) drawPortal(i)], 120, true),
    });
    _graph('slime_green', _single('assets/sprites/slime_green.json', 'walk'));
    _graph('slime_ember', _single('assets/sprites/slime_ember.json', 'walk'));
    _graph('bat', _single('assets/sprites/bat.json', 'fly'));
  });

  test('props', () {
    _png('gem', drawGem());
    _png('shrine', drawShrine());
    _png('mushroom_pad', drawMushroomPad());
    _png('crate', drawCrate());
    _png('platform_wood', drawWoodPlatform());
    _png('platform_stone', drawStonePlatform());
    _png('bridge_plank', drawBridgePlank());
    _png('log', drawLog());
    _png('swing', drawSwing());
    _png('wheel', drawWheel());
    _png('paddle', drawPaddle());
    _png('lantern', drawLantern());
    _png('crystal_blue', drawCrystals());
    _png('crystal_pink', drawCrystals(pink: true));
    _png('sign', drawSign());
    _png('bush', drawBush(seed: 3));
    _png('tree', drawTree(seed: 5));
    _png('pillar', drawPillar(48));
    _png('pillar_broken', drawPillar(28, broken: true));
    _png('statue', drawStatue());
    _png('waterfall', drawWaterfall());
  });

  test('distant layers', () async {
    _png('cloud_1', drawCloud(64, 22, 1));
    _png('cloud_2', drawCloud(48, 18, 2));
    _png('cloud_3', drawCloud(80, 26, 3));
    _png('mountains', drawMountains());
    _png('hills', drawHills());
    _png('forest', drawForest());
    _png('ruins_skyline', drawRuinsSkyline());
    final wall = _png('cave_wall', drawCaveWall());
    await NormalMaps.of(
      ImagePixels(wall.width, wall.height, wall.toRgbaBytes()),
      options: const NormalMapOptions.tiling(strength: 3),
    ).writePng('$_sprites/cave_wall_normal.png');
  });

  test('golem', () {
    final (page, frames) = golemAtlas();
    File('$_sprites/golem.png').writeAsBytesSync(PngEncoder.encode(page.buffer));
    File('$_sprites/golem.json').writeAsStringSync(
      '${const JsonEncoder.withIndent('  ').convert({
        'frames': {
          for (final MapEntry(key: name, value: f) in frames.entries)
            name: {
              'frame': {'x': f.$1, 'y': f.$2, 'w': f.$3, 'h': f.$4},
              'rotated': false,
              'trimmed': false,
              'spriteSourceSize': {'x': 0, 'y': 0, 'w': f.$3, 'h': f.$4},
              'sourceSize': {'w': f.$3, 'h': f.$4},
            },
        },
        'meta': {
          'image': 'golem.png',
          'size': {'w': page.width, 'h': page.height},
          'scale': '1',
        },
      })}\n',
    );
    const skeletonPath = '$_skeletons/golem.skeleton2d.json';
    final skeleton = golemSkeleton('$_sprites/golem.json');
    expect(skeleton.validate(), isEmpty);
    File(skeletonPath).writeAsStringSync('${skeleton.encode()}\n');
    _graph('golem', golemAnimator(skeletonPath));
  });
}

// ── Writers ──────────────────────────────────────────────────────────────

/// A Sprite Studio document of [clips] (name → frames, ms a frame, loops),
/// written as the studio saves it: project, sheet and atlas.
void _sheet(String name, Map<String, (List<Px>, int, bool)> clips) {
  final first = clips.values.first.$1.first;
  final doc = SpriteDocument(width: first.width, height: first.height);
  final layer = doc.addLayer(name: name);
  // Twice the size on the sheet: two world units to an art pixel.
  doc.exportOptions = const SheetExportOptions(padding: 1, scale: 2);
  for (final MapEntry(key: clip, value: (frames, ms, loop)) in clips.entries) {
    final from = doc.frames.length;
    for (final f in frames) {
      doc.setCel(layer.id, doc.addFrame(durationMs: ms).id, f.buffer);
    }
    doc.tags.add(SpriteTag(name: clip, from: from, to: doc.frames.length - 1, loop: loop));
  }
  final export = SheetExporter.export(
    doc,
    name: name,
    imageFile: '$name.png',
    options: doc.exportOptions,
  );
  File('$_sprites/$name.jsprite').writeAsStringSync(JspriteCodec.encode(doc));
  File('$_sprites/$name.png').writeAsBytesSync(export.pngBytes);
  File('$_sprites/$name.json').writeAsStringSync(export.jsonText);
}

/// A single picture, written two to a pixel; returns what was written.
PixelBuffer _png(String name, Px art) {
  final image = art.scaled(2);
  File('$_sprites/$name.png').writeAsBytesSync(PngEncoder.encode(image));
  return image;
}

void _graph(String name, AnimatorGraph graph) {
  expect(graph.validate(), isEmpty, reason: graph.validate().join('\n'));
  File('$_animators/$name.animator.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(graph.toJson())}\n',
  );
}

/// One looping clip, and the graph exists so the creature turns to face
/// the way it moves (AnimatorComponent.faceVelocity).
AnimatorGraph _single(String atlas, String clip) => AnimatorGraph(
  atlasPath: atlas,
  entry: clip,
  states: [AnimatorState(name: clip, x: 300, y: 40)],
);

// ── Pip's graph ──────────────────────────────────────────────────────────

/// Which of Pip's clips plays. Bound parameters read the engine (speeds),
/// the platformer kit (`grounded`) and the game (`jumpsUsed`, the second
/// jump's roll); `stunned` is set by the game for a moment after a hit.
AnimatorGraph _pipGraph() {
  const notStunned = AnimatorCondition(parameter: 'stunned', value: false);
  const airborne = AnimatorCondition(parameter: 'grounded', value: false);
  return const AnimatorGraph(
    atlasPath: 'assets/sprites/pip.json',
    entry: 'idle',
    parameters: [
      AnimatorParameter(name: 'speed', binding: 'speedX'),
      AnimatorParameter(name: 'vy', binding: 'velocityY'),
      AnimatorParameter(name: 'grounded', type: AnimatorParameterType.bool, binding: 'grounded'),
      AnimatorParameter(name: 'jumps', binding: 'jumpsUsed'),
      AnimatorParameter(name: 'stunned', type: AnimatorParameterType.bool),
    ],
    states: [
      AnimatorState(name: 'idle', x: 300, y: 40),
      // Each foot as it lands: the game's audio plays a step.
      AnimatorState(
        name: 'run',
        x: 540,
        y: 40,
        events: [AnimatorEvent(name: 'footstep'), AnimatorEvent(name: 'footstep', at: 0.5)],
      ),
      AnimatorState(name: 'jump', x: 300, y: 200),
      AnimatorState(name: 'double_jump', x: 540, y: 200),
      AnimatorState(name: 'fall', x: 780, y: 200),
      AnimatorState(name: 'land', x: 780, y: 40),
      AnimatorState(name: 'hurt', x: 540, y: 360),
    ],
    transitions: [
      // A hit, from anywhere; back when the moment passes.
      AnimatorTransition(
        from: AnimatorTransition.anyState,
        to: 'hurt',
        conditions: [AnimatorCondition(parameter: 'stunned')],
      ),
      AnimatorTransition(from: 'hurt', to: 'idle', conditions: [notStunned]),
      // Off the ground: the second jump rolls, the first rises, then falls.
      // (Screen space: up is negative.)
      AnimatorTransition(
        from: AnimatorTransition.anyState,
        to: 'double_jump',
        conditions: [
          notStunned,
          airborne,
          AnimatorCondition(parameter: 'jumps', op: AnimatorOp.greaterOrEqual, value: 2),
          AnimatorCondition(parameter: 'vy', op: AnimatorOp.less, value: 0),
        ],
      ),
      AnimatorTransition(
        from: AnimatorTransition.anyState,
        to: 'jump',
        conditions: [
          notStunned,
          airborne,
          AnimatorCondition(parameter: 'jumps', op: AnimatorOp.less, value: 2),
          AnimatorCondition(parameter: 'vy', op: AnimatorOp.less, value: 0),
        ],
      ),
      AnimatorTransition(
        from: AnimatorTransition.anyState,
        to: 'fall',
        conditions: [
          notStunned,
          airborne,
          AnimatorCondition(parameter: 'vy', op: AnimatorOp.greaterOrEqual, value: 0),
        ],
      ),
      AnimatorTransition(from: 'fall', to: 'land', conditions: [AnimatorCondition(parameter: 'grounded')]),
      AnimatorTransition(from: 'jump', to: 'idle', conditions: [AnimatorCondition(parameter: 'grounded')]),
      AnimatorTransition(from: 'double_jump', to: 'idle', conditions: [AnimatorCondition(parameter: 'grounded')]),
      AnimatorTransition(
        from: 'land',
        to: 'run',
        conditions: [AnimatorCondition(parameter: 'speed', op: AnimatorOp.greater, value: 20)],
      ),
      AnimatorTransition(from: 'land', to: 'idle', hasExitTime: true),
      AnimatorTransition(
        from: 'idle',
        to: 'run',
        conditions: [AnimatorCondition(parameter: 'speed', op: AnimatorOp.greater, value: 20)],
      ),
      AnimatorTransition(
        from: 'run',
        to: 'idle',
        conditions: [AnimatorCondition(parameter: 'speed', op: AnimatorOp.lessOrEqual, value: 20)],
      ),
    ],
    // A slot for actions over whatever the states play: game code calls
    // animator.playAction('…') and the states show again when it ends.
    layers: [AnimatorLayer(name: 'Action', slot: true)],
  );
}
