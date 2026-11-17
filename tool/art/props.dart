// The 2D level's props: checkpoint lantern, shrine and portal, bounce
// mushroom, crate, platforms, bridge planks, waterwheel, lanterns,
// crystals, a sign, trees, ruins and the waterfall.

import 'dart:math' as math;

import 'pixel_kit.dart';

/// Wood grain over a rectangle: planks along x.
void _wood(Px px, int x, int y, int w, int h, {int seed = 0}) {
  px.rect(x, y, w, h, Pal.wood);
  px.hline(x, x + w - 1, y, Pal.woodLight);
  px.hline(x, x + w - 1, y + h - 1, Pal.woodDark);
  for (var i = x + 2; i < x + w - 1; i++) {
    if (noise(i, y, seed) < 0.18) px.set(i, y + 1 + (noise(i, 9, seed) * (h - 2)).floor(), Pal.woodDark);
  }
}

/// The checkpoint: a post and a lantern, 12 × 32. [flame] null is unlit;
/// 0-2 is a flicker frame.
Px drawCheckpoint(int? flame) {
  final px = Px(12, 32);
  // Post and its foot.
  px.rect(5, 6, 2, 25, Pal.wood);
  px.vline(5, 6, 30, Pal.woodLight);
  px.rect(3, 29, 6, 2, Pal.woodDark);
  // Arm and the lantern hanging from it.
  px.hline(5, 10, 6, Pal.woodDark);
  px.vline(9, 7, 8, Pal.metalDark);
  px.rect(7, 9, 5, 1, Pal.metalDark);
  final glass = flame == null ? Pal.inkSoft : Pal.lanternGlass;
  px.rect(7, 10, 5, 6, glass);
  px.rect(7, 16, 5, 1, Pal.metalDark);
  px.vline(7, 10, 15, Pal.metalDark);
  px.vline(11, 10, 15, Pal.metalDark);
  if (flame != null) {
    final h = const [3, 4, 3][flame];
    px.vline(9, 15 - h, 14, Pal.flame);
    px.set(9, 14, Pal.flameHi);
    px.set(8 + (flame == 1 ? 1 : 0), 13, Pal.flameHi);
  }
  // A teal pennant: the scarf's colour, so it reads as "yours".
  px.polygon(const [(5, 1), (11, 2.5), (5, 4.5)], flame == null ? Pal.stoneDark : Pal.scarf);
  px.vline(5, 0, 6, Pal.woodDark);
  px.outline(Pal.ink);
  return px;
}

/// The summit shrine: a stone arch, 48 × 56, open in the middle for the
/// portal.
Px drawShrine() {
  final px = Px(48, 56);
  void block(int x, int y, int w, int h) {
    px.rect(x, y, w, h, Pal.stone);
    px.hline(x, x + w - 1, y, Pal.stoneHi);
    px.vline(x, y, y + h - 1, Pal.stoneLight);
    px.hline(x, x + w - 1, y + h - 1, Pal.stoneDark);
    px.vline(x + w - 1, y, y + h - 1, Pal.stoneDark);
  }

  // Steps.
  block(2, 50, 44, 5);
  block(6, 46, 36, 4);
  // Pillars of stacked drums.
  for (var y = 14; y < 46; y += 8) {
    block(6, y, 9, 8);
    block(33, y, 9, 8);
  }
  // Lintel and roof.
  block(2, 8, 44, 7);
  px.polygon(const [(0, 9), (24, 0), (48, 9)], Pal.stoneDark);
  px.polygon(const [(4, 8.5), (24, 1.5), (44, 8.5)], Pal.stone);
  px.hline(10, 38, 6, Pal.stoneLight);
  // Runes on the lintel.
  for (final x in [14, 19, 24, 29, 34]) {
    px.vline(x, 10, 12, Pal.rune);
    px.set(x + 1, 11, Pal.rune);
  }
  // Moss.
  for (var x = 2; x < 46; x++) {
    if (noise(x, 3) < 0.5) px.set(x, 8, Pal.moss);
    if (noise(x, 4) < 0.25) px.set(x, 9, Pal.mossDark);
  }
  for (final (x, y) in const [(6, 20), (7, 21), (40, 30), (41, 31), (33, 38)]) {
    px.set(x, y, Pal.moss);
  }
  px.outline(Pal.ink);
  return px;
}

/// The portal inside the shrine, 22 × 32: swirl frame [f] of 4.
Px drawPortal(int f) {
  final px = Px(22, 32);
  for (var y = 0; y < 32; y++) {
    for (var x = 0; x < 22; x++) {
      final nx = (x + 0.5 - 11) / 10.5, ny = (y + 0.5 - 16) / 15.5;
      final d = math.sqrt(nx * nx + ny * ny);
      if (d > 1) continue;
      final a = math.atan2(ny, nx);
      final swirl = math.sin(a * 3 + d * 9 - f * math.pi / 2);
      final c = d > 0.88
          ? Pal.rune
          : swirl > 0.35
          ? Pal.crystalLight
          : swirl > -0.2
          ? Pal.gem
          : Pal.gemDark;
      px.set(x, y, c);
    }
  }
  px.disc(11, 16, 2.5, Pal.crystalHi);
  return px;
}

/// A bounce mushroom, 20 × 12: a glowing cap on a short stem.
Px drawMushroomPad() {
  final px = Px(20, 12);
  px.rect(8, 7, 4, 5, Pal.glowStem);
  px.ellipse(10, 6, 9.4, 5.2, Pal.glowCap);
  px.rect(0, 7, 20, 5, Pal.clear);
  px.rect(8, 7, 4, 5, Pal.glowStem);
  px.hline(1, 18, 6, Pal.glowCapDark);
  px.rim(Pal.glowCap, mix(Pal.glowCap, Pal.white, 0.3), 0, -1);
  for (final (x, y) in const [(5, 3), (10, 2), (15, 3), (7, 5), (13, 5)]) {
    px.set(x, y, Pal.glowSpot);
  }
  px.outline(Pal.ink);
  return px;
}

/// A wooden crate, 16 × 16.
Px drawCrate() {
  final px = Px(16, 16);
  px.rect(0, 0, 16, 16, Pal.wood);
  for (var y = 0; y < 16; y += 5) {
    px.hline(0, 15, y, Pal.woodDark);
  }
  px.rect(0, 0, 16, 2, Pal.woodLight);
  px.rect(0, 14, 16, 2, Pal.woodDark);
  px.rect(0, 0, 2, 16, Pal.woodLight);
  px.rect(14, 0, 2, 16, Pal.woodDark);
  px.line(2, 13, 13, 2, Pal.woodLight);
  px.line(2, 12, 12, 2, Pal.woodDark);
  for (final (x, y) in const [(1, 1), (14, 1), (1, 14), (14, 14)]) {
    px.set(x, y, Pal.metal);
  }
  px.outline(Pal.ink);
  return px;
}

/// A wooden platform, 48 × 8: planks on two beams.
Px drawWoodPlatform() {
  final px = Px(48, 8);
  _wood(px, 0, 0, 48, 5, seed: 3);
  for (var x = 8; x < 48; x += 10) {
    px.vline(x, 0, 4, Pal.woodDark);
  }
  px.rect(4, 5, 4, 3, Pal.woodDark);
  px.rect(40, 5, 4, 3, Pal.woodDark);
  px.outline(Pal.ink);
  return px;
}

/// A mossy stone slab, 48 × 10, for the ruins.
Px drawStonePlatform() {
  final px = Px(48, 10);
  px.rect(0, 1, 48, 8, Pal.stone);
  px.hline(0, 47, 1, Pal.stoneHi);
  px.hline(0, 47, 8, Pal.stoneDark);
  for (final x in [12, 25, 37]) {
    px.vline(x, 2, 7, Pal.stoneDark);
  }
  for (var x = 0; x < 48; x++) {
    if (noise(x, 1, 7) < 0.55) px.set(x, 0, Pal.moss);
    if (noise(x, 2, 7) < 0.3) px.set(x, 1, Pal.mossDark);
    if (noise(x, 5, 7) < 0.1) px.set(x, 5, Pal.stoneLight);
  }
  // Hanging moss.
  for (final (x, n) in const [(6, 2), (19, 1), (30, 3), (43, 1)]) {
    px.vline(x, 9, 9 + n, Pal.mossDark);
  }
  px.outline(Pal.ink);
  return px;
}

/// One plank of the rope bridge, 14 × 4.
Px drawBridgePlank() {
  final px = Px(14, 4);
  _wood(px, 0, 0, 14, 4, seed: 5);
  px.set(1, 1, Pal.rope);
  px.set(12, 1, Pal.rope);
  px.outline(Pal.ink);
  return px;
}

/// The seesaw: a long log, 80 × 8.
Px drawLog() {
  final px = Px(80, 8);
  px.rect(0, 0, 80, 8, Pal.wood);
  px.hline(0, 79, 0, Pal.woodLight);
  px.hline(0, 79, 1, Pal.woodLight);
  px.hline(0, 79, 7, Pal.woodDeep);
  px.hline(0, 79, 6, Pal.woodDark);
  for (var x = 2; x < 78; x += 1) {
    if (noise(x, 3, 11) < 0.12) px.hline(x, x + 3, 3 + (noise(x, 2) * 2).floor(), Pal.woodDark);
  }
  // Cut ends with rings.
  for (final x in [0, 76]) {
    px.rect(x, 0, 4, 8, Pal.woodLight);
    px.rect(x + 1, 2, 2, 4, Pal.wood);
  }
  px.outline(Pal.ink);
  return px;
}

/// A swinging seat, 32 × 6.
Px drawSwing() {
  final px = Px(32, 6);
  _wood(px, 0, 1, 32, 5, seed: 9);
  px.rect(2, 0, 2, 2, Pal.metalDark);
  px.rect(28, 0, 2, 2, Pal.metalDark);
  px.outline(Pal.ink);
  return px;
}

/// The waterwheel's rim and spokes, 64 × 64; it turns.
Px drawWheel() {
  final px = Px(64, 64);
  for (var y = 0; y < 64; y++) {
    for (var x = 0; x < 64; x++) {
      final d = math.sqrt(math.pow(x + 0.5 - 32, 2) + math.pow(y + 0.5 - 32, 2));
      if (d <= 31 && d >= 27) px.set(x, y, d > 29.5 ? Pal.woodDark : Pal.wood);
      if (d <= 6) px.set(x, y, d > 4.5 ? Pal.woodDark : Pal.metalDark);
    }
  }
  for (var i = 0; i < 8; i++) {
    final a = i * math.pi / 4;
    px.thickLine(32 + math.cos(a) * 5, 32 + math.sin(a) * 5,
        32 + math.cos(a) * 27.5, 32 + math.sin(a) * 27.5, 0.9, Pal.wood);
  }
  px.disc(32, 32, 1.5, Pal.metal);
  px.outline(Pal.ink);
  return px;
}

/// A waterwheel paddle, 24 × 6.
Px drawPaddle() {
  final px = Px(24, 6);
  _wood(px, 0, 0, 24, 6, seed: 13);
  px.vline(6, 0, 5, Pal.woodDark);
  px.vline(17, 0, 5, Pal.woodDark);
  px.outline(Pal.ink);
  return px;
}

/// A hanging lantern, 8 × 14, lit.
Px drawLantern() {
  final px = Px(8, 14);
  px.vline(3, 0, 2, Pal.metalDark);
  px.rect(1, 3, 6, 1, Pal.metalDark);
  px.rect(1, 4, 6, 7, Pal.lanternGlass);
  px.vline(1, 4, 10, Pal.metalDark);
  px.vline(6, 4, 10, Pal.metalDark);
  px.rect(2, 11, 4, 2, Pal.metalDark);
  px.vline(3, 6, 9, Pal.flame);
  px.vline(4, 7, 9, Pal.flame);
  px.set(3, 8, Pal.flameHi);
  px.outline(Pal.ink);
  return px;
}

/// A crystal cluster: blue [w] 14 × 22, or pink 12 × 16.
Px drawCrystals({bool pink = false}) {
  final w = pink ? 12 : 14, h = pink ? 16 : 22;
  final px = Px(w, h);
  final hi = pink ? Pal.pinkHi : Pal.crystalHi;
  final light = pink ? Pal.pink : Pal.crystalLight;
  final body = pink ? Pal.pink : Pal.crystal;
  final dark = pink ? Pal.pinkDark : Pal.crystalDark;
  void shard(double x, double base, double top, double half) {
    px.polygon([
      (x - half, base),
      (x - half, top + half * 1.4),
      (x, top),
      (x + half, top + half * 1.4),
      (x + half, base),
    ], body);
    px.polygon([
      (x, top),
      (x + half, top + half * 1.4),
      (x + half, base),
      (x, base),
    ], dark);
    px.vline((x - half + 1).round(), (top + half * 1.4).round(), (base - 2).round(), light);
    px.set(x.round() - 1, (top + 2).round(), hi);
    // A dark seam down its left side parts it from the shard behind.
    px.line((x - half).round(), base.round() - 1, (x - half).round(), (top + half * 1.4).round(), Pal.inkSoft);
    px.line((x - half).round(), (top + half * 1.4).round(), x.round(), top.round(), Pal.inkSoft);
  }

  if (pink) {
    shard(3.5, 16, 7, 2.2);
    shard(8.5, 16, 4, 2.6);
    shard(6, 16, 1, 2.0);
  } else {
    shard(3.5, 22, 10, 2.4);
    shard(10.5, 22, 7, 2.6);
    shard(7, 22, 1, 3.0);
  }
  px.outline(Pal.ink);
  return px;
}

/// A wooden sign pointing right, 16 × 16.
Px drawSign() {
  final px = Px(16, 16);
  px.rect(7, 8, 2, 8, Pal.woodDark);
  px.polygon(const [(1, 2), (12, 2), (15, 5.5), (12, 9), (1, 9)], Pal.wood);
  px.hline(1, 11, 2, Pal.woodLight);
  px.hline(1, 11, 8, Pal.woodDark);
  px.hline(4, 10, 5, Pal.woodDeep);
  px.outline(Pal.ink);
  return px;
}

/// A round bush, 24 × 12.
Px drawBush({int seed = 0}) {
  final px = Px(24, 12);
  px.ellipse(7, 8, 6, 4.5, Pal.grass);
  px.ellipse(15, 7, 7.5, 5.5, Pal.grass);
  px.ellipse(11, 5.5, 5.5, 4.5, Pal.grassLight);
  px.rect(0, 11, 24, 1, Pal.clear);
  px.rim(Pal.grass, Pal.grassDark, 0, 1);
  px.rim(Pal.grassLight, Pal.grassHi, 0, -1);
  for (var i = 0; i < 6; i++) {
    final x = 4 + (noise(i, 1, seed) * 16).floor(), y = 5 + (noise(i, 2, seed) * 4).floor();
    px.over(x, y, i.isEven ? Pal.petalRed : Pal.petalWhite);
  }
  px.outline(Pal.ink);
  return px;
}

/// A broad-leafed tree, 44 × 64.
Px drawTree({int seed = 0}) {
  final px = Px(44, 64);
  // Trunk and roots.
  px.polygon(const [(18, 63), (19, 30), (25, 30), (27, 63)], Pal.trunk);
  px.polygon(const [(14, 63), (19, 58), (19, 63)], Pal.trunk);
  px.polygon(const [(30, 63), (26, 58), (26, 63)], Pal.trunk);
  px.vline(20, 32, 62, mix(Pal.trunk, Pal.white, 0.2));
  // Crown: overlapping blobs, shaded underneath.
  for (final (x, y, r) in const [
    (12.0, 22.0, 9.5),
    (31.0, 21.0, 10.0),
    (22.0, 13.0, 11.5),
    (21.0, 27.0, 9.0),
    (8.0, 30.0, 6.0),
    (36.0, 30.0, 6.0),
  ]) {
    px.disc(x, y, r, Pal.nearTree);
  }
  for (var y = 0; y < 64; y++) {
    for (var x = 0; x < 44; x++) {
      if (px.get(x, y) != Pal.nearTree) continue;
      final n = smoothNoise(x.toDouble(), y.toDouble(), 4, seed);
      if (y < 20 && n > 0.45) px.set(x, y, Pal.nearTreeLight);
      if (y > 26 && n < 0.55) px.set(x, y, Pal.nearTreeShade);
    }
  }
  px.rim(Pal.nearTree, Pal.nearTreeLight, 0, -1);
  px.outline(Pal.ink);
  return px;
}

/// A ruined pillar, 14 × [h], [broken] at the top.
Px drawPillar(int h, {bool broken = false}) {
  final px = Px(14, h);
  final top = broken ? 4 : 0;
  // Capital.
  if (!broken) {
    px.rect(0, 0, 14, 4, Pal.stone);
    px.hline(0, 13, 0, Pal.stoneHi);
    px.hline(0, 13, 3, Pal.stoneDark);
  }
  px.rect(2, top + 4, 10, h - top - 8, Pal.stone);
  for (final x in [4, 7, 10]) {
    px.vline(x, top + 4, h - 5, Pal.stoneDark);
  }
  px.vline(2, top + 4, h - 5, Pal.stoneLight);
  px.rect(0, h - 4, 14, 4, Pal.stone);
  px.hline(0, 13, h - 4, Pal.stoneHi);
  if (broken) {
    px.polygon([(2, top + 6.0), (5, top + 1.0), (8, top + 4.0), (12, top + 2.0), (12, top + 6.0)], Pal.stone);
  }
  for (var y = 0; y < h; y++) {
    if (noise(1, y, h) < 0.2) px.over(3 + (noise(y, 2) * 8).floor(), y, Pal.moss);
  }
  px.outline(Pal.ink);
  return px;
}

/// A fox guardian statue, 24 × 40: the ruins' old keepers.
Px drawStatue() {
  final px = Px(24, 40);
  // Plinth.
  px.rect(1, 32, 22, 8, Pal.stone);
  px.hline(1, 22, 32, Pal.stoneHi);
  px.hline(1, 22, 39, Pal.stoneDark);
  px.vline(1, 32, 39, Pal.stoneLight);
  // A sitting fox: body, chest, head, ears, tail curled at the base.
  px.ellipse(11, 26, 7, 6.5, Pal.stone);
  px.ellipse(14, 24, 3.5, 5, Pal.stoneLight);
  px.ellipse(13, 13, 5.5, 5, Pal.stone);
  px.polygon(const [(9, 10), (10, 2), (13, 8)], Pal.stone);
  px.polygon(const [(14, 8), (17, 2), (18, 10)], Pal.stone);
  px.polygon(const [(16, 13), (22, 15), (16, 17)], Pal.stoneLight);
  px.ellipse(6, 30, 6, 2.5, Pal.stoneDark);
  px.set(15, 12, Pal.rune);
  px.set(16, 12, Pal.rune);
  px.rim(Pal.stone, Pal.stoneHi, 0, -1);
  px.rim(Pal.stone, Pal.stoneDark, 1, 0);
  for (var i = 0; i < 9; i++) {
    px.over(4 + (noise(i, 3) * 16).floor(), 8 + (noise(i, 4) * 24).floor(), Pal.moss);
  }
  px.outline(Pal.ink);
  return px;
}

/// The waterfall, 32 × 64, seamless top to bottom: the scroll material
/// moves it.
Px drawWaterfall() {
  final px = Px(32, 64);
  for (var y = 0; y < 64; y++) {
    for (var x = 0; x < 32; x++) {
      // Streaks: vertical noise that repeats every 64 rows.
      final streak = noise(x, 0, 21) * 0.6 + noise(x ~/ 2, 1, 22) * 0.4;
      final wave = math.sin((y / 64) * math.pi * 2 * 2 + streak * 6.28);
      var c = Pal.water;
      if (wave > 0.55) c = Pal.waterLight;
      if (wave > 0.85 && streak > 0.5) c = Pal.foam;
      if (wave < -0.6) c = Pal.waterDeep;
      if (x == 0 || x == 31) c = Pal.waterDeep;
      px.set(x, y, c);
    }
  }
  return px;
}
