// Draws Tidewrack Cove's sprites and writes what the editor would on Save:
//
// - every 2-D skeleton as Rig Studio keeps it — the parts atlas (PNG and
//   JSON) and the .skeleton2d.json: the crab, the tidepool tentacle, kelp,
//   the jellyfish, the dock crane, the hanging lantern, the lighthouse
//   keeper and the gull;
// - the animator graphs that drive the crab and the tentacle;
// - the cove's single pictures (props and distant layers) as PNGs.
//
//     flutter test tool/make_cove_sprites.dart
//
// Run tool/make_cove_tilesets.dart too; tool/make_cove_level.dart places
// all of it. Parts are drawn in art pixels: a skeleton draws them two
// world units to a pixel (scale 0.5), a single picture is written two
// screen pixels to one.

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';

import 'art/cove/crab.dart';
import 'art/cove/dock_rigs.dart';
import 'art/cove/folk.dart';
import 'art/cove/sea_life.dart';
import 'art/cove_props.dart';
import 'art/pixel_kit.dart';
import 'art/rig_kit.dart';

const _sprites = 'assets/sprites';
const _animators = 'assets/animators';
const _skeletons = 'assets/skeletons';

void main() {
  setUpAll(() {
    for (final d in [_sprites, _animators, _skeletons]) {
      Directory(d).createSync(recursive: true);
    }
  });

  test('crab', () {
    _rig('crab', crabAtlasParts(), crabSkeleton);
    _graph('crab', crabAnimator('$_skeletons/crab.skeleton2d.json'));
  });
  test('tentacle', () {
    _rig('tentacle', tentacleAtlasParts(), tentacleSkeleton);
    _graph('tentacle', tentacleAnimator('$_skeletons/tentacle.skeleton2d.json'));
  });
  test('kelp', () => _rig('kelp', kelpAtlasParts(), kelpSkeleton));
  test('jellyfish', () => _rig('jellyfish', jellyAtlasParts(), jellySkeleton));
  test('crane', () => _rig('crane', craneAtlasParts(), craneSkeleton));
  test('hanging lantern', () => _rig('hanging_lantern', lanternAtlasParts(), lanternSkeleton));
  test('keeper', () => _rig('keeper', keeperAtlasParts(), keeperSkeleton));
  test('gull', () => _rig('gull', gullAtlasParts(), gullSkeleton));

  test('props and distant layers', () {
    _png('cove_sea', drawSea());
    _png('cove_cliffs', drawFarCliffs());
    _png('cove_dunes', drawDunes());
    _png('lighthouse', drawLighthouse());
    _png('pier_post', drawPierPost());
    _png('barrel', drawBarrel());
    _png('buoy', drawBuoy());
    _png('rowboat', drawRowboat());
    _png('rope_coil', drawRopeCoil());
    _png('fish_net', drawFishNet());
    _png('shack', drawShack());
  });
}

/// A skeleton's parts atlas (assets/sprites/[name].png and .json, one
/// pixel to a pixel) and its file (assets/skeletons/[name].skeleton2d.json).
void _rig(String name, Map<String, Px> parts, Skeleton2DFile Function(String atlas) skeleton) {
  final (page, frames) = packAtlas(parts);
  File('$_sprites/$name.png').writeAsBytesSync(PngEncoder.encode(page.buffer));
  File('$_sprites/$name.json').writeAsStringSync(atlasJson('$name.png', page, frames));
  final file = skeleton('$_sprites/$name.json');
  expect(file.validate(), isEmpty, reason: file.validate().join('\n'));
  // Every part a skin names is in the atlas.
  for (final skin in file.skins) {
    for (final byName in skin.attachments.values) {
      for (final a in byName.values) {
        if (a.kind == Attachment2DKind.box) continue;
        for (final image in [a.image, ...a.sequence]) {
          expect(frames, contains(image), reason: '$name: $image');
        }
      }
    }
  }
  File('$_skeletons/$name.skeleton2d.json').writeAsStringSync('${file.encode()}\n');
}

/// A single picture, written two to a pixel.
void _png(String name, Px art) => File('$_sprites/$name.png').writeAsBytesSync(PngEncoder.encode(art.scaled(2)));

void _graph(String name, AnimatorGraph graph) {
  expect(graph.validate(), isEmpty, reason: graph.validate().join('\n'));
  File('$_animators/$name.animator.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(graph.toJson())}\n',
  );
}
