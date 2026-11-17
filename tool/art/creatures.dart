// The 2D level's small creatures and pickups: slimes, bats, coins, gems.

import 'dart:math' as math;

import 'pixel_kit.dart';

/// Slime colours: body, light, highlight, dark.
typedef SlimeColors = ({int body, int light, int hi, int dark});

const greenSlime = (
  body: Pal.slime,
  light: Pal.slimeLight,
  hi: Pal.slimeHi,
  dark: Pal.slimeDark,
);
const emberSlime = (
  body: Pal.ember,
  light: Pal.emberLight,
  hi: Pal.emberHi,
  dark: Pal.emberDark,
);

/// A slime, 16 × 12, facing right: [squash] −1 (stretched up) to 1 (flat),
/// [angry] slants the eyes.
Px drawSlime(SlimeColors c, double squash, {bool angry = false}) {
  final px = Px(16, 12);
  final rx = 6.2 + squash * 1.2, ry = 4.6 - squash * 1.1;
  final cy = 10.6 - ry;
  // A dome: the ellipse's top, flattened bottom.
  for (var y = 0; y < 12; y++) {
    for (var x = 0; x < 16; x++) {
      final nx = (x + 0.5 - 8) / rx, ny = (y + 0.5 - cy) / ry;
      if (y + 0.5 > 10.6) continue;
      if (nx * nx + (ny < 0 ? ny * ny : ny * ny * 0.35) <= 1) {
        px.set(x, y, c.body);
      }
    }
  }
  px.rim(c.body, c.light, 0, -1);
  px.rim(c.body, c.dark, 0, 1);
  // Shine.
  final top = (cy - ry + 1.6).round();
  px.set(5, top, c.hi);
  px.set(6, top, c.hi);
  px.set(5, top + 1, c.hi);
  // Eyes, looking ahead.
  final ey = (cy - 0.6).round();
  for (final ex in [8, 11]) {
    px.rect(ex, ey, 2, 2, Pal.white);
    px.set(ex + 1, ey + 1, Pal.ink);
    px.set(ex + 1, ey, Pal.ink);
  }
  if (angry) {
    px.set(8, ey - 1, Pal.ink);
    px.set(9, ey - 1, Pal.ink);
    px.set(11, ey - 1, Pal.ink);
    px.set(10, ey - 2, Pal.ink);
  }
  px.outline(Pal.ink);
  return px;
}

/// The hop: stretched, round, squashed, round.
List<Px> slimeHop(SlimeColors c, {bool angry = false}) => [
  for (final s in const [0.0, -0.6, 0.0, 0.8]) drawSlime(c, s, angry: angry),
];

/// A cave bat, 18 × 12, facing right; [flap] 0 wings up … 3 wings down.
Px drawBat(int flap) {
  final px = Px(18, 12);
  // Wings: two fans from the shoulders.
  final tipY = const [0.5, 3.0, 6.5, 8.5][flap];
  final midY = const [2.5, 4.0, 6.0, 6.5][flap];
  for (final (dir, ox) in const [(-1.0, 7.0), (1.0, 10.0)]) {
    final tipX = ox + dir * 7.5;
    px.polygon([
      (ox, 5.0),
      (ox + dir * 3.5, midY - 1.5),
      (tipX, tipY),
      (ox + dir * 5.2, midY + 1.6),
      (ox + dir * 3.0, midY + 0.4),
      (ox + dir * 1.4, 7.4),
    ], Pal.batWing);
    // Finger bones.
    px.line(ox.round(), 5, tipX.round(), tipY.round(), Pal.batDark);
  }
  // Body and head.
  px.ellipse(8.6, 6.4, 2.9, 3.3, Pal.bat);
  px.ellipse(9.4, 4.2, 2.4, 2.0, Pal.bat);
  // Ears.
  px.set(8, 1, Pal.bat);
  px.set(8, 2, Pal.bat);
  px.set(11, 1, Pal.bat);
  px.set(11, 2, Pal.bat);
  px.rim(Pal.bat, Pal.batWing, 0, -1);
  // Eyes and a fang.
  px.set(10, 4, Pal.batEye);
  px.set(11, 4, Pal.batEye);
  px.set(11, 6, Pal.white);
  px.outline(Pal.ink);
  return px;
}

List<Px> batFlap() => [for (final f in const [0, 1, 2, 3, 2, 1]) drawBat(f)];

/// A gold coin, 10 × 10, turned [turn] of 6 steps.
Px drawCoin(int turn) {
  final px = Px(10, 10);
  final widths = const [4.0, 3.2, 1.6, 0.6, 1.6, 3.2];
  final rx = widths[turn % 6];
  if (rx < 1) {
    px.rect(4, 1, 2, 8, Pal.goldShade);
    px.vline(4, 1, 8, Pal.gold);
  } else {
    px.ellipse(5, 5, rx, 4, Pal.goldShade);
    px.ellipse(5, 5, math.max(rx - 1, 0.6), 3, Pal.gold);
    if (rx > 2) {
      // The stamped leaf.
      px.vline(5, 3, 6, Pal.goldShade);
      px.set(4, 4, Pal.goldShade);
    }
    px.set((5 - rx + 1.4).round(), 2, Pal.goldHi);
  }
  px.outline(Pal.goldDark);
  return px;
}

List<Px> coinSpin() => [for (var i = 0; i < 6; i++) drawCoin(i)];

/// A cut gem, 10 × 12.
Px drawGem() {
  final px = Px(10, 12);
  px.polygon(const [(2, 4), (5, 1), (8, 4), (5, 11)], Pal.gem);
  px.polygon(const [(2, 4), (5, 1), (5, 4)], Pal.gemLight);
  px.polygon(const [(5, 4), (8, 4), (5, 11)], Pal.gemDark);
  px.hline(2, 7, 4, Pal.gemLight);
  px.set(4, 2, Pal.gemHi);
  px.set(3, 3, Pal.gemHi);
  px.outline(Pal.ink);
  return px;
}
