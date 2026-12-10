// flutter test tool/art/cove_rig_preview_test.dart — Tidewrack Cove's
// skeletons posed, written to build/preview/ (rig_preview.dart).

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'cove/crab.dart';
import 'cove/dock_rigs.dart';
import 'cove/folk.dart';
import 'cove/sea_life.dart';
import 'pixel_kit.dart';
import 'rig_preview.dart';

void _write(String name, List<Px> frames) {
  final w = frames.fold(0, (a, f) => a + f.width + 4);
  final h = frames.fold(0, (a, f) => f.height > a ? f.height : a);
  final out = Px(w, h);
  var x = 0;
  for (final f in frames) {
    out.paste(f, x, 0);
    x += f.width + 4;
  }
  Directory('build/preview').createSync(recursive: true);
  File('build/preview/$name.png').writeAsBytesSync(PngEncoder.encode(out.buffer));
}

void main() {
  test('crab', () {
    final file = crabSkeleton('crab.json');
    final parts = crabAtlasParts();
    Px pic({String? clip, double t = 0, String skin = ''}) =>
        rigPicture(file, parts, clip: clip, time: t, skin: skin, w: 48, h: 40, ox: 24, oy: 26, zoom: 5);
    _write('cove_crab', [
      pic(),
      pic(skin: 'default, blue'),
      pic(clip: 'walk', t: 0.12),
      pic(clip: 'attack', t: 0.22),
      pic(clip: 'attack', t: 0.33),
      pic(clip: 'hurt'),
    ]);
  });
  test('sea life', () {
    _write('cove_tentacle', [
      for (final t in [0.0, 0.6, 1.2, 1.8])
        rigPicture(tentacleSkeleton('t.json'), tentacleAtlasParts(), clip: 'sway', time: t, w: 50, h: 70, ox: 25, oy: 66, zoom: 4),
    ]);
    _write('cove_kelp', [
      for (final t in [0.0, 0.8, 1.6, 2.4])
        rigPicture(kelpSkeleton('k.json'), kelpAtlasParts(), clip: 'sway', time: t, w: 50, h: 64, ox: 25, oy: 60, zoom: 4),
    ]);
    _write('cove_jelly', [
      for (final t in [0.0, 0.5, 1.0])
        rigPicture(jellySkeleton('j.json'), jellyAtlasParts(), clip: 'pulse', time: t, w: 40, h: 40, ox: 20, oy: 14, zoom: 5),
    ]);
  });
  test('docks and folk', () {
    _write('cove_crane', [rigPicture(craneSkeleton('c.json'), craneAtlasParts(), w: 150, h: 80, ox: 20, oy: 70, zoom: 3)]);
    _write('cove_lantern', [rigPicture(lanternSkeleton('l.json'), lanternAtlasParts(), w: 24, h: 44, ox: 12, oy: 4, zoom: 5)]);
    _write('cove_keeper', [
      for (final t in [0.0, 1.4])
        rigPicture(keeperSkeleton('k.json'), keeperAtlasParts(), clip: 'idle', time: t, w: 40, h: 50, ox: 18, oy: 46, zoom: 5),
    ]);
    _write('cove_gull', [
      for (final t in [0.0, 0.25, 0.9])
        rigPicture(gullSkeleton('g.json'), gullAtlasParts(), clip: 'idle', time: t, w: 28, h: 22, ox: 12, oy: 20, zoom: 6),
    ]);
  });
}
