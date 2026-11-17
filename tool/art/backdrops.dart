// The 2D level's distant layers: clouds, mountains, hills, a forest edge,
// the ruins on the skyline, and the cave's back wall. Each band repeats
// seamlessly side to side, so copies can be laid end to end.

import 'dart:math' as math;

import 'pixel_kit.dart';

/// A smooth curve over x that repeats every [period] pixels: sine waves of
/// whole numbers of cycles, phases from [seed].
double ridge(int x, int period, List<(int, double)> waves, int seed) {
  var y = 0.0;
  for (var i = 0; i < waves.length; i++) {
    final (cycles, amp) = waves[i];
    final phase = noise(i, cycles, seed) * math.pi * 2;
    y += math.sin(x / period * math.pi * 2 * cycles + phase) * amp;
  }
  return y;
}

/// A puffy cloud, [w] × [h].
Px drawCloud(int w, int h, int seed) {
  final px = Px(w, h);
  final puffs = 3 + (noise(seed, 0) * 3).floor();
  for (var i = 0; i < puffs; i++) {
    final t = (i + 0.5) / puffs;
    final r = h * (0.32 + noise(i, seed) * 0.22) * (1 - (t - 0.5).abs());
    px.disc(w * (0.12 + t * 0.76), h - r - 2, r + 2, Pal.cloud);
  }
  px.rect(0, h - 3, w, 3, Pal.clear);
  px.rect((w * 0.1).round(), h - 4, (w * 0.8).round(), 1, Pal.cloudShade);
  px.rim(Pal.cloud, Pal.cloudShade, 0, 1);
  px.rim(Pal.cloudShade, Pal.cloudDeep, 0, 1);
  return px;
}

/// Far mountains, 256 × 72, snow on the tallest peaks.
Px drawMountains() {
  const w = 256, h = 72;
  final px = Px(w, h);
  const waves = [(2, 12.0), (5, 6.0), (11, 2.5), (23, 1.0)];
  double top(int x) => 30 + ridge(x, w, waves, 3);
  for (var x = 0; x < w; x++) {
    final t = top(x);
    // Slopes rising to the right face the light.
    final lit = top(x + 1) < t;
    for (var y = t.round(); y < h; y++) {
      final snow = t < 26 && y < t + 3 + noise(x, 0, 5) * 3;
      final c = snow ? (lit ? Pal.cloud : Pal.cloudShade) : (lit ? Pal.farHill : Pal.farHillShade);
      px.set(x, y, c);
    }
  }
  // A second, nearer range in front.
  for (var x = 0; x < w; x++) {
    final top = 50 + ridge(x, w, const [(3, 7.0), (7, 3.0), (17, 1.0)], 8);
    for (var y = top.round(); y < h; y++) {
      px.set(x, y, mix(Pal.farHillShade, Pal.midHillShade, 0.35));
    }
  }
  return px;
}

/// Rolling hills with round trees on them, 256 × 64.
Px drawHills() {
  const w = 256, h = 64;
  final px = Px(w, h);
  final tops = <int>[];
  for (var x = 0; x < w; x++) {
    final top = 32 + ridge(x, w, const [(2, 8.0), (4, 5.0), (9, 2.0)], 12);
    tops.add(top.round());
    for (var y = top.round(); y < h; y++) {
      px.set(x, y, y < top + 2 ? Pal.midHill : Pal.midHillShade);
    }
  }
  // Trees: dots of crowns on trunks, spaced by noise.
  for (var x = 4; x < w - 4; x += 7 + (noise(x, 0, 13) * 9).floor()) {
    final r = 3.0 + noise(x, 1, 13) * 3;
    final base = tops[x];
    px.vline(x, base - 3, base, Pal.midHillShade);
    px.disc(x + 0.5, base - 3 - r, r, Pal.midHillShade);
    px.disc(x - 0.5, base - 3.6 - r, r - 1, Pal.midHill);
  }
  return px;
}

/// The forest's edge, close behind the path: dark crowns, 256 × 80.
Px drawForest() {
  const w = 256, h = 80;
  final px = Px(w, h);
  for (var x = 0; x < w; x++) {
    final top = 40 + ridge(x, w, const [(3, 6.0), (8, 4.0), (21, 2.0)], 17);
    for (var y = top.round(); y < h; y++) {
      px.set(x, y, Pal.nearTreeShade);
    }
  }
  for (var x = 6; x < w - 6; x += 10 + (noise(x, 0, 19) * 10).floor()) {
    final r = 7.0 + noise(x, 1, 19) * 6;
    final cy = 34 + ridge(x, w, const [(3, 6.0), (8, 4.0)], 17) - r * 0.4;
    px.disc(x.toDouble(), cy, r, Pal.nearTreeShade);
    px.disc(x - 1.0, cy - 1.5, r - 2, Pal.nearTree);
    px.disc(x - 2.5, cy - 3.5, r - 5, Pal.nearTreeLight);
  }
  return px;
}

/// The ruins on the skyline: towers and broken arches, 256 × 80.
Px drawRuinsSkyline() {
  const w = 256, h = 80;
  final px = Px(w, h);
  final c = mix(Pal.farHillShade, Pal.stoneDeep, 0.35);
  final lit = mix(Pal.farHill, Pal.stoneDark, 0.35);
  // Rubble ground.
  for (var x = 0; x < w; x++) {
    final top = 66 + ridge(x, w, const [(4, 3.0), (13, 1.5)], 23);
    px.vline(x, top.round(), h - 1, c);
  }
  void tower(int x, int width, int top, {bool broken = false}) {
    px.rect(x, top, width, h - top, c);
    px.vline(x, top, h - 1, lit);
    for (var yy = top + 6; yy < h - 10; yy += 12) {
      px.rect(x + width ~/ 2 - 1, yy, 2, 4, Pal.farHillShade);
    }
    if (broken) {
      for (var i = 0; i < width; i++) {
        final cut = (noise(i, x, 29) * 6).floor();
        px.vline(x + i, top, top + cut, Pal.clear);
      }
    } else {
      px.polygon([(x - 2.0, top + 1.0), (x + width / 2, top - 8.0), (x + width + 2.0, top + 1.0)], c);
    }
  }

  tower(18, 14, 22);
  tower(70, 10, 36, broken: true);
  tower(140, 18, 14);
  tower(206, 12, 30, broken: true);
  // An arch between two stubs.
  px.rect(100, 40, 6, 40, c);
  px.rect(124, 46, 6, 34, c);
  for (var x = 100; x <= 130; x++) {
    final y = 40 - math.sin((x - 100) / 30 * math.pi) * 8;
    px.vline(x, y.round(), y.round() + 3, c);
  }
  return px;
}

/// The cave's back wall, 128 × 96, repeating both ways: a dim stone face
/// for the lights to pick out (it gets a normal map).
Px drawCaveWall() {
  const w = 128, h = 96;
  final px = Px(w, h);
  double tiled(int x, int y, double cell, int seed) {
    // Smooth noise wrapped on the wall's size.
    final cx = (w / cell).round(), cy = (h / cell).round();
    final gx = x / cell, gy = y / cell;
    final x0 = gx.floor(), y0 = gy.floor();
    final fx = gx - x0, fy = gy - y0;
    double s(double t) => t * t * (3 - 2 * t);
    double n(int i, int j) => noise(i % cx, j % cy, seed);
    final a = n(x0, y0), b = n(x0 + 1, y0), c = n(x0, y0 + 1), d = n(x0 + 1, y0 + 1);
    final top = a + (b - a) * s(fx), bottom = c + (d - c) * s(fx);
    return top + (bottom - top) * s(fy);
  }

  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      final v = tiled(x, y, 16, 51) * 0.55 + tiled(x, y, 8, 52) * 0.3 + tiled(x, y, 4, 53) * 0.15;
      final crack = (tiled(x, y, 32, 54) - 0.5).abs() < 0.025;
      final c = crack
          ? Pal.rockDeep
          : v > 0.62
          ? Pal.rock
          : v > 0.45
          ? Pal.rockDark
          : mix(Pal.rockDark, Pal.rockDeep, 0.5);
      px.set(x, y, c);
    }
  }
  return px;
}
