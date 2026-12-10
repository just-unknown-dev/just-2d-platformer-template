// What every 2-D skeleton in Tidewrack Cove is made with: parts packed
// into an atlas, parts placed on bones (stiff, bendable or hitboxes), and
// keys for clips — the pieces Rig Studio would keep in a .skeleton2d.json.
//
// Skeleton pixels are art pixels: the levels' Skeleton2DComponents draw
// them two world units to a pixel (scale 0.5 — the component's scale is
// skeleton pixels per world unit). +Y is down and turns are
// clockwise on screen, as in the engine's 2-D world.

import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:just_game_engine/just_game_engine.dart';

import 'pixel_kit.dart';

/// A picture on a bone: lying along it from [inset] before its start
/// ([at] null), or upright with its middle at [at] (skeleton pixels, in
/// the setup pose). [slot] defaults to [name].
final class RigPart {
  const RigPart(this.name, this.bone, this.art, {this.at, this.inset = 1, this.slot, this.dy = 0});
  final String name, bone;
  final Px art;
  final (double, double)? at;
  final int inset;
  final String? slot;

  /// Along a bone: how far off its line, pixels (+ is the bone's +y).
  final double dy;

  String get slotName => slot ?? name;
}

/// [parts] packed in rows no wider than [maxWidth]: the atlas page and
/// each part's (x, y, w, h).
(Px, Map<String, (int, int, int, int)>) packAtlas(Map<String, Px> parts, {int maxWidth = 256}) {
  const pad = 2;
  var x = pad, y = pad, rowH = 0, width = 0;
  final frames = <String, (int, int, int, int)>{};
  for (final MapEntry(key: name, value: art) in parts.entries) {
    if (x + art.width + pad > maxWidth && x > pad) {
      x = pad;
      y += rowH + pad;
      rowH = 0;
    }
    frames[name] = (x, y, art.width, art.height);
    x += art.width + pad;
    rowH = math.max(rowH, art.height);
    width = math.max(width, x);
  }
  final page = Px(width, y + rowH + pad);
  for (final MapEntry(key: name, value: art) in parts.entries) {
    final f = frames[name]!;
    page.paste(art, f.$1, f.$2);
  }
  return (page, frames);
}

/// The atlas JSON beside [imageFile], as the Sprite Studio writes it.
String atlasJson(String imageFile, Px page, Map<String, (int, int, int, int)> frames) =>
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
        'image': imageFile,
        'size': {'w': page.width, 'h': page.height},
        'scale': '1',
      },
    })}\n';

/// A skeleton's bones in their setup pose: the compiled data and each
/// bone's world matrix (a b c d x y: world = (a·x + b·y + x0, c·x + d·y + y0)).
final class SetupPose {
  SetupPose(List<Bone2D> bones) : data = Skeleton2DData.of(Skeleton2DFile(bones: bones)) {
    world = Float64List(data.boneCount * 6);
    worldOf2D(Pose2D(data), world);
  }

  final Skeleton2DData data;
  late final Float64List world;

  /// Where skeleton point ([x], [y]) is in [bone].
  (double, double) toBone(String bone, double x, double y) {
    final o = data.boneIndex(bone) * 6;
    assert(o >= 0, 'no bone $bone');
    final a = world[o], b = world[o + 1], c = world[o + 2], d = world[o + 3];
    final det = a * d - b * c;
    final dx = x - world[o + 4], dy = y - world[o + 5];
    return ((d * dx - b * dy) / det, (-c * dx + a * dy) / det);
  }

  /// Where point ([x], [y]) of [bone] is in the skeleton.
  (double, double) toSkeleton(String bone, double x, double y) {
    final o = data.boneIndex(bone) * 6;
    return (world[o] * x + world[o + 1] * y + world[o + 4], world[o + 2] * x + world[o + 3] * y + world[o + 5]);
  }

  /// [bone]'s turn on screen, degrees.
  double angleOf(String bone) {
    final o = data.boneIndex(bone) * 6;
    return math.atan2(world[o + 2], world[o]) * 180 / math.pi;
  }

  /// [p] as a stiff part.
  Attachment2D region(RigPart p) {
    final at = p.at;
    if (at == null) {
      return Attachment2D(image: p.name, x: p.art.width / 2 - p.inset, y: p.dy);
    }
    final (x, y) = toBone(p.bone, at.$1, at.$2);
    return Attachment2D(image: p.name, x: x, y: y, rotation: -angleOf(p.bone));
  }

  /// A bendable strip: [art] (a picture lying left to right, its left end
  /// [inset] before [chain]'s first bone) cut in [segments] across, its
  /// points held by the bones of [chain] (first to last, end to end in
  /// setup), blended over [blend] pixels either side of each joint.
  Attachment2D strip(String image, Px art, List<String> chain, {int segments = 8, double inset = 0, double blend = 3}) {
    final first = chain.first;
    final lengths = [for (final b in chain) data.file.bones[data.boneIndex(b)].length];
    // Where each bone starts along the strip (its first bone's start is 0).
    final starts = <double>[];
    var along = 0.0;
    for (final l in lengths) {
      starts.add(along);
      along += l;
    }
    final w = art.width.toDouble(), h = art.height.toDouble();
    final top = <List<VertexWeight2D>>[], bottom = <List<VertexWeight2D>>[];
    final topUv = <double>[], bottomUv = <double>[];
    for (var i = 0; i <= segments; i++) {
      final u = i / segments;
      final x = u * w - inset;
      for (final (row, y, v) in [(top, -h / 2, 0.0), (bottom, h / 2, 1.0)]) {
        final (sx, sy) = toSkeleton(first, x, y);
        row.add(_weights(chain, starts, lengths, x, blend, sx, sy));
        (row == top ? topUv : bottomUv).addAll([u, v]);
      }
    }
    // Round the outline: the top left to right, the bottom right to left.
    final weights = [...top, ...bottom.reversed];
    final uvs = <double>[...topUv];
    for (var i = segments; i >= 0; i--) {
      uvs.addAll([bottomUv[i * 2], bottomUv[i * 2 + 1]]);
    }
    final n = segments;
    final triangles = <int>[];
    for (var i = 0; i < n; i++) {
      final t0 = i, t1 = i + 1, b0 = 2 * n + 1 - i, b1 = 2 * n - i;
      triangles.addAll([t0, t1, b1, t0, b1, b0]);
    }
    return Attachment2D(
      kind: Attachment2DKind.mesh,
      image: image,
      weights: weights,
      uvs: uvs,
      triangles: triangles,
      hull: weights.length,
    );
  }

  List<VertexWeight2D> _weights(List<String> chain, List<double> starts, List<double> lengths, double x, double blend, double sx, double sy) {
    // The bone the point is along, and how much of its neighbour near a
    // joint.
    var k = 0;
    while (k < chain.length - 1 && x >= starts[k + 1]) {
      k++;
    }
    final out = <(int, double)>[(k, 1)];
    if (k + 1 < chain.length && x > starts[k + 1] - blend) {
      final t = (x - (starts[k + 1] - blend)) / (2 * blend);
      out
        ..clear()
        ..addAll([(k, 1 - t), (k + 1, t)]);
    } else if (k > 0 && x < starts[k] + blend) {
      final t = (x - (starts[k] - blend)) / (2 * blend);
      out
        ..clear()
        ..addAll([(k - 1, 1 - t), (k, t)]);
    }
    return [
      for (final (i, wt) in out)
        if (wt > 0)
          () {
            final (lx, ly) = toBone(chain[i], sx, sy);
            return VertexWeight2D(bone: chain[i], x: lx, y: ly, weight: wt);
          }(),
    ];
  }

  /// A hitbox: a box from [x0] to [x1] along [bone], [half] either side.
  Attachment2D box(double x0, double x1, double half) => Attachment2D(
    kind: Attachment2DKind.box,
    vertices: [x0, -half, x1, -half, x1, half, x0, half],
  );
}

/// Bézier keys from (time, value) pairs.
List<Key2D> keys(List<(double, double)> pairs) => [
  for (final (t, v) in pairs) Key2D(t, v, curve: Key2DCurve.bezier),
];

/// A loop of [n] keys over [duration]: [amp] × sin, [phase] in turns.
List<Key2D> wave(double amp, double duration, {double phase = 0, int n = 8, double offset = 0}) => [
  for (var i = 0; i <= n; i++)
    Key2D(
      duration * i / n,
      offset + amp * math.sin((i / n + phase) * 2 * math.pi),
      curve: Key2DCurve.bezier,
    ),
];

/// A part [w] × [h] filled by [fill](x, y) → colour or null, outlined in
/// ink (leave a pixel free round the edge for it).
Px drawn(int w, int h, int? Function(int x, int y) fill, {bool outline = true}) {
  final px = Px(w, h);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final c = fill(x, y);
      if (c != null) px.set(x, y, c);
    }
  }
  if (outline) px.outline(Pal.ink);
  return px;
}
