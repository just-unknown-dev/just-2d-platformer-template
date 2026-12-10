// A software picture of a 2-D skeleton in a pose — stiff parts, bent
// meshes and hitbox outlines — for looking at a rig while it is drawn
// (tool/art/preview_test.dart writes them to build/preview/). The game
// draws skeletons with the engine; this is only a check.

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:just_game_engine/just_game_engine.dart';

import 'pixel_kit.dart';

/// [file] posed at [time] of [clip] (setup when null), its parts from
/// [parts], drawn [zoom] times over on a [w] × [h] canvas with the root at
/// ([ox], [oy]) (canvas pixels before zooming).
Px rigPicture(
  Skeleton2DFile file,
  Map<String, Px> parts, {
  String? clip,
  double time = 0,
  String skin = '',
  int w = 64,
  int h = 64,
  double ox = 32,
  double oy = 48,
  int zoom = 4,
  int background = 0xFF2A3346,
}) {
  final data = Skeleton2DData.of(file);
  final pose = Pose2D(data)..setSetup();
  if (clip != null) pose.sample(data.clipNamed(clip)!, time);
  final world = Float64List(data.boneCount * 6);
  worldOf2D(pose, world);
  final out = Px(w * zoom, h * zoom)..rect(0, 0, w * zoom, h * zoom, background);

  (double, double) toCanvas(double x, double y) => ((x + ox) * zoom, (y + oy) * zoom);

  for (var s = 0; s < data.slotCount; s++) {
    final name = pose.attachments[s];
    if (name.isEmpty) continue;
    final a = data.attachment(s, name, skin: skin);
    if (a == null) continue;
    final bone = data.slotBones[s];
    final o = bone * 6;
    final ba = world[o], bb = world[o + 1], bc = world[o + 2], bd = world[o + 3];
    final bx = world[o + 4], by = world[o + 5];
    switch (a.kind) {
      case Attachment2DKind.region:
        final art = parts[a.sequence.isEmpty ? a.image : a.sequence.first];
        if (art == null) continue;
        final r = a.rotation * math.pi / 180;
        final cr = math.cos(r), sr = math.sin(r);
        // Part pixel (px, py) from its middle → bone → skeleton.
        (double, double) map(double px, double py) {
          final lx = a.x + (px * cr - py * sr) * a.scaleX;
          final ly = a.y + (px * sr + py * cr) * a.scaleY;
          return (ba * lx + bb * ly + bx, bc * lx + bd * ly + by);
        }
        final sub = 3;
        for (var py = 0; py < art.height * sub; py++) {
          for (var px = 0; px < art.width * sub; px++) {
            final c = art.get(px ~/ sub, py ~/ sub);
            if ((c >>> 24) == 0) continue;
            final (sx, sy) = map((px + 0.5) / sub - art.width / 2, (py + 0.5) / sub - art.height / 2);
            final (cx, cy) = toCanvas(sx, sy);
            for (var dy = 0; dy < zoom ~/ sub + 1; dy++) {
              for (var dx = 0; dx < zoom ~/ sub + 1; dx++) {
                out.set(cx.floor() + dx, cy.floor() + dy, c);
              }
            }
          }
        }
      case Attachment2DKind.mesh:
        final art = parts[a.image];
        if (art == null) continue;
        final mesh = data.meshOf(a);
        final pts = Float64List(mesh.pointCount * 2);
        mesh.skin(world, bone, pts);
        final t = mesh.triangles;
        for (var i = 0; i + 2 < t.length; i += 3) {
          _triangle(out, art, [for (final k in [t[i], t[i + 1], t[i + 2]]) toCanvas(pts[k * 2], pts[k * 2 + 1])], [
            for (final k in [t[i], t[i + 1], t[i + 2]]) (mesh.uvs[k * 2].toDouble(), mesh.uvs[k * 2 + 1].toDouble()),
          ]);
        }
      case Attachment2DKind.box:
        final v = a.vertices;
        for (var i = 0; i < v.length; i += 2) {
          final j = (i + 2) % v.length;
          final (x0, y0) = toCanvas(ba * v[i] + bb * v[i + 1] + bx, bc * v[i] + bd * v[i + 1] + by);
          final (x1, y1) = toCanvas(ba * v[j] + bb * v[j + 1] + bx, bc * v[j] + bd * v[j + 1] + by);
          out.line(x0.round(), y0.round(), x1.round(), y1.round(), 0xFFFF5040);
        }
    }
  }
  // The bones, thin, over everything.
  for (var b = 0; b < data.boneCount; b++) {
    final o = b * 6;
    final len = data.file.bones[b].length;
    final (x0, y0) = toCanvas(world[o + 4], world[o + 5]);
    final (x1, y1) = toCanvas(world[o + 4] + world[o] * len, world[o + 5] + world[o + 2] * len);
    out.line(x0.round(), y0.round(), x1.round(), y1.round(), 0x6040FF80);
  }
  return out;
}

/// Fills a triangle with [art] sampled at the corners' [uv]s.
void _triangle(Px out, Px art, List<(double, double)> p, List<(double, double)> uv) {
  final minX = p.map((e) => e.$1).reduce(math.min).floor();
  final maxX = p.map((e) => e.$1).reduce(math.max).ceil();
  final minY = p.map((e) => e.$2).reduce(math.min).floor();
  final maxY = p.map((e) => e.$2).reduce(math.max).ceil();
  final (x0, y0) = p[0];
  final (x1, y1) = p[1];
  final (x2, y2) = p[2];
  final area = (x1 - x0) * (y2 - y0) - (x2 - x0) * (y1 - y0);
  if (area.abs() < 1e-9) return;
  for (var y = minY; y <= maxY; y++) {
    for (var x = minX; x <= maxX; x++) {
      final px = x + 0.5, py = y + 0.5;
      final w0 = ((x1 - px) * (y2 - py) - (x2 - px) * (y1 - py)) / area;
      final w1 = ((x2 - px) * (y0 - py) - (x0 - px) * (y2 - py)) / area;
      final w2 = 1 - w0 - w1;
      if (w0 < -1e-6 || w1 < -1e-6 || w2 < -1e-6) continue;
      final u = uv[0].$1 * w0 + uv[1].$1 * w1 + uv[2].$1 * w2;
      final v = uv[0].$2 * w0 + uv[1].$2 * w1 + uv[2].$2 * w2;
      final c = art.get(
        (u * art.width).floor().clamp(0, art.width - 1),
        (v * art.height).floor().clamp(0, art.height - 1),
      );
      if ((c >>> 24) != 0) out.set(x, y, c);
    }
  }
}
