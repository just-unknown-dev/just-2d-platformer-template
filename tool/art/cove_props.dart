// Tidewrack Cove's props and distant layers: the sea at sunset, far
// headlands and sea stacks, dunes, the lighthouse, pier posts, a barrel, a
// buoy, a rowboat, a rope coil, a fishing net and a fisherman's shack.
//
// Drawn in art pixels (the sprite tool writes them two to a pixel), lit
// from the top left. The three bands repeat seamlessly side to side, so
// copies can be laid end to end.

import 'dart:math' as math;

import 'backdrops.dart' show ridge;
import 'cove_tiles.dart' show CovePal;
import 'pixel_kit.dart';

/// Sets ([x], [y]) on [px] with x wrapped around its width: for the bands.
void _wrapSet(Px px, int x, int y, int color) => px.set(x % px.width, y, color);

// ── Distant layers ───────────────────────────────────────────────────────

/// The sea, 256 × 64, opaque: the sunset-lit horizon in row 0, hazy teal
/// below it deepening to dark blue at the bottom, with swell lines and warm
/// glints that grow longer nearer the viewer.
Px drawSea() {
  const w = 256, h = 64;
  final px = Px(w, h);
  // Bands from the horizon down (first row, colour), wider as they come
  // closer.
  final bands = <(int, int)>[
    (2, mix(CovePal.peach, CovePal.seaFar, 0.55)),
    (6, CovePal.seaFar),
    (11, mix(CovePal.seaFar, CovePal.sea, 0.45)),
    (18, mix(CovePal.seaFar, CovePal.sea, 0.8)),
    (26, CovePal.sea),
    (36, mix(CovePal.sea, CovePal.seaDeep, 0.55)),
    (47, CovePal.seaDeep),
    (57, mix(CovePal.seaDeep, CovePal.seaAbyss, 0.7)),
  ];
  int band(int y) {
    for (var i = 0; i < bands.length - 1; i++) {
      if (y < bands[i + 1].$1) return i;
    }
    return bands.length - 1;
  }

  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      int c;
      if (y == 0) {
        c = CovePal.sunHi;
      } else if (y == 1) {
        c = noise(x, 1, 3) < 0.7 ? CovePal.sunGlow : CovePal.peach;
      } else {
        final i = band(y);
        c = bands[i].$2;
        // A checker seam where one band meets the next.
        if (i > 0 && y == bands[i].$1 && (x + y).isEven) c = bands[i - 1].$2;
      }
      px.set(x, y, c);
    }
  }
  // Swell: light crests and dark troughs, dashes longer further down.
  for (var y = 3; y < h; y++) {
    final len = 2 + y ~/ 9;
    final i = band(y);
    final base = bands[i].$2;
    final light = mix(base, CovePal.seaHi, y < 12 ? 0.25 : 0.32);
    final dark = mix(base, CovePal.seaAbyss, 0.35);
    for (var x = 0; x < w; x++) {
      final n = noise(x, y, 31);
      if (n < 0.018 + y * 0.0004) {
        for (var k = 0; k < len; k++) {
          _wrapSet(px, x + k, y, light);
        }
      } else if (n > 0.985 - y * 0.0003 && y > 8) {
        for (var k = 0; k < len + 1; k++) {
          _wrapSet(px, x + k, y, dark);
        }
      }
    }
  }
  // Sunset glints: bright near the horizon, warm and longer below.
  for (var y = 2; y < h - 2; y++) {
    final odds = y < 14 ? 0.03 : (y < 32 ? 0.009 : 0.004);
    final len = 1 + y ~/ 14;
    for (var x = 0; x < w; x++) {
      if (noise(x, y, 37) >= odds) continue;
      final hot = y < 16 && noise(x, y, 38) < 0.4;
      for (var k = 0; k < len; k++) {
        _wrapSet(px, x + k, y, hot ? CovePal.sunHi : CovePal.glint);
      }
      if (len > 2) _wrapSet(px, x + len ~/ 2, y + 1, mix(CovePal.glint, bands[band(y)].$2, 0.5));
    }
  }
  return px;
}

/// A headland's profile at [u] (-1 to 1.15 across it, its cliff at 1):
/// land rising gently to a crest, then a sheer face and a scree foot.
double _headland(double u) {
  if (u <= -1 || u >= 1.15) return 0;
  if (u < 0.6) {
    final t = (u + 1) / 1.6;
    return math.pow(t * t * (3 - 2 * t), 0.7).toDouble();
  }
  if (u < 0.9) return 1 - 0.06 * (u - 0.6) / 0.3;
  if (u < 0.97) return 0.94 - (u - 0.9) / 0.07 * 0.74;
  return 0.2 * (1.15 - u) / 0.18;
}

/// Distant headlands and sea stacks, 256 × 80: hazy blue-violet
/// silhouettes over a low, misty far shore. Transparent above; every column
/// is opaque from row 77 down (the far shore line from about row 74; the
/// sea-stack arch is open down to row 76).
Px drawFarCliffs() {
  const w = 256, h = 80;
  final px = Px(w, h);

  // The far shore: a low misty line all the way along.
  for (var x = 0; x < w; x++) {
    final top = (74 + ridge(x, w, const [(3, 1.0), (8, 0.5)], 41)).round();
    for (var y = top; y < h; y++) {
      px.set(x, y, y == top ? CovePal.hazeHi : CovePal.hazeLight);
    }
  }

  // A headland: land rising from one side to a sheer cliff at the other.
  // Its end face is in shade when it faces right, lit when it faces left.
  void headland(
    double cx,
    double half,
    double height,
    double base, {
    required bool cliffRight,
    required (int, int, int, int) tones, // rim, lit, body, shade
    int? strata,
  }) {
    final (rim, lit, body, shade) = tones;
    for (var i = -(half * 1.2).ceil(); i <= (half * 1.2).ceil(); i++) {
      final x = (cx + i).floor();
      final dx = x + 0.5 - cx;
      final u = (cliffRight ? dx : -dx) / half;
      final f = _headland(u);
      if (f <= 0) continue;
      final top = (base - f * height + ridge(x % w, w, const [(13, 0.5), (29, 0.35)], 43)).round();
      for (var y = top; y < h; y++) {
        final d = y - top;
        int c;
        if (u > 0.84) {
          // The end face, and the scree at its foot.
          c = cliffRight ? shade : rim;
          if (d == 0 && u < 0.9) c = cliffRight ? lit : rim;
        } else if (d == 0) {
          c = rim;
        } else if (d < 3 + (u < 0 ? 1 : 0)) {
          c = lit;
        } else {
          c = body;
          final wave = (math.sin(x / w * math.pi * 2 * 9) * 1.2).round();
          if (strata != null && (y + wave) % 5 == 0 && noise(x ~/ 4, y, 47) < 0.7) c = strata;
        }
        _wrapSet(px, x, y, c);
      }
    }
  }

  const far = (CovePal.hazeHi, CovePal.hazeHi, CovePal.hazeLight, CovePal.haze);
  headland(40, 50, 34, 76, cliffRight: true, tones: far);
  headland(150, 42, 24, 76, cliffRight: false, tones: far);
  headland(222, 36, 30, 76, cliffRight: true, tones: far);
  const near = (CovePal.hazeLight, CovePal.hazeLight, CovePal.haze, CovePal.hazeShade);
  headland(80, 34, 24, 78, cliffRight: true, tones: near, strata: CovePal.hazeShade);
  headland(200, 30, 18, 78, cliffRight: false, tones: near, strata: CovePal.hazeShade);
  headland(14, 20, 12, 78, cliffRight: false, tones: near, strata: CovePal.hazeShade);

  // Sea stacks off the headlands' ends, one with an arch through it.
  void stack(int x0, int width, int top, {bool arch = false}) {
    for (var x = x0; x < x0 + width; x++) {
      final edge = x == x0 || x == x0 + width - 1;
      final t = top + (noise(x, 0, 49) * 1.6).floor() + (edge ? 1 : 0);
      for (var y = t; y < h; y++) {
        var c = x - x0 < 2 ? CovePal.haze : CovePal.hazeShade;
        if (x - x0 >= width - 2) c = CovePal.hazeDeep;
        if (y == t) c = CovePal.hazeLight;
        _wrapSet(px, x, y, c);
      }
    }
    if (arch) {
      final cx = x0 + width / 2, r = width * 0.26;
      for (var y = top + 6; y < h - 3; y++) {
        for (var x = x0 + 2; x < x0 + width - 2; x++) {
          final dx = x + 0.5 - cx, dy = y + 0.5 - (top + 11.0);
          if (dx * dx / (r * r) + dy * dy / 16 <= 1 || (dx.abs() <= r && y >= top + 11)) {
            _wrapSet(px, x, y, Pal.clear);
          }
        }
      }
    }
  }

  stack(120, 6, 58);
  stack(129, 3, 66);
  stack(150, 12, 56, arch: true);
  stack(250, 4, 64);
  // Mist at the waterline: the lowest rows fade toward the sea's haze.
  for (var y = h - 4; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (!px.opaque(x, y)) continue;
      final t = (y - (h - 5)) / 5;
      if ((x + y).isEven || y >= h - 2) px.set(x, y, mix(px.get(x, y), CovePal.seaFar, t * 0.8));
    }
  }
  return px;
}

/// Near dunes with marram grass, 256 × 56: a hazier back row and a lit front
/// row with wind ripples, grass clumps and a few old fence stakes.
/// Transparent above; every column is opaque from row 33 down.
Px drawDunes() {
  const w = 256, h = 56;
  final px = Px(w, h);
  double backTop(int x) => 25 + ridge(x % w, w, const [(2, 5.0), (4, 3.0)], 61);
  double frontTop(int x) => 35 + ridge(x % w, w, const [(3, 4.0), (5, 2.0)], 62);

  void dune(double Function(int x) top, (int, int, int, int, int) tones, int seed) {
    final (hi, lit, body, shade, deep) = tones;
    for (var x = 0; x < w; x++) {
      final t = top(x);
      final y0 = t.round();
      final slope = top(x + 1) - top(x - 1);
      final facing = slope < -0.12 ? 1 : (slope > 0.12 ? -1 : 0); // 1 lit
      // The lit or shaded face runs deeper the steeper the slope.
      final reach = 3 + (slope.abs() * 12).round();
      for (var y = y0; y < h; y++) {
        final d = y - y0;
        var c = body;
        if (d == 0) {
          c = facing == -1 ? body : hi;
        } else if (d < reach || (d == reach && (x + y).isEven)) {
          c = facing == 1 ? lit : (facing == -1 ? shade : body);
        }
        // Wind ripples, running with the surface.
        final ripple = (d + (math.sin(x * 0.35 + seed) * 0.8).round()) % 5 == 3;
        if (d > 1 && ripple && noise(x ~/ 3, d, seed) < 0.55) {
          c = c == lit ? body : (c == body ? shade : deep);
        }
        px.set(x, y, c);
      }
    }
  }

  dune(
    backTop,
    (
      mix(CovePal.duneLight, CovePal.hazeHi, 0.35),
      mix(CovePal.dune, CovePal.hazeLight, 0.35),
      mix(CovePal.duneShade, CovePal.hazeLight, 0.35),
      mix(CovePal.duneShade, CovePal.haze, 0.4),
      mix(CovePal.duneDeep, CovePal.haze, 0.4),
    ),
    63,
  );
  // Small, faded clumps on the back row.
  for (var x = 3; x < w; x += 10 + (noise(x, 0, 64) * 14).floor()) {
    _marram(px, x, backTop(x).round() + 1, 5 + (noise(x, 1, 64) * 3).floor(), 64 + x, (
      mix(CovePal.marramHi, CovePal.hazeHi, 0.5),
      mix(CovePal.marram, CovePal.hazeLight, 0.5),
      mix(CovePal.marramDark, CovePal.haze, 0.5),
    ));
  }
  dune(frontTop, (CovePal.duneHi, CovePal.duneLight, CovePal.dune, CovePal.duneShade, CovePal.duneDeep), 65);
  // Old fence stakes, half buried along the front crest.
  for (final (sx, tall) in const [(44, 7), (51, 6), (58, 8), (172, 7), (180, 5)]) {
    final base = frontTop(sx).round() + 3;
    px.vline(sx, base - tall, base, CovePal.drift);
    px.vline(sx + 1, base - tall, base, CovePal.driftDark);
    px.set(sx, base - tall, CovePal.driftHi);
  }
  // Marram grass in clumps along the front dunes.
  for (var x = 4; x < w; x += 8 + (noise(x, 0, 66) * 12).floor()) {
    final base = frontTop(x).round() + 2;
    _marram(px, x, base, 9 + (noise(x, 1, 66) * 6).floor(), 66 + x, (CovePal.marramHi, CovePal.marram, CovePal.marramDark));
    if (noise(x, 2, 66) < 0.45) {
      _marram(px, x + 5, base + 1, 6, 99 + x, (CovePal.marram, CovePal.marramDark, CovePal.marramDeep));
    }
  }
  return px;
}

/// A clump of marram grass rooted at ([x], [base]), [height] tall: blades
/// fanning out, their tips bent over by the wind (to the right). [tones]
/// are tip, front-blade and back-blade colours. Wraps around the band.
void _marram(Px px, int x, int base, int height, int seed, (int, int, int) tones) {
  final (tip, blade, back) = tones;
  final blades = 5 + (noise(seed, 0) * 3).floor();
  // Back blades first, front ones over them.
  for (final b in [for (var i = 1; i < blades; i += 2) i, for (var i = 0; i < blades; i += 2) i]) {
    final t = b / (blades - 1); // 0..1 across the clump
    final fan = (t - 0.5) * 1.3 + (noise(b, 2, seed) - 0.5) * 0.3;
    final len = height * (0.7 + noise(b, 1, seed) * 0.3) * (1 - (t - 0.5).abs() * 0.5);
    final steps = (len * 1.5).ceil();
    var bx = x + (t - 0.5) * 4 + 0.5, by = base + 0.5;
    for (var i = 0; i <= steps; i++) {
      final s = i / steps;
      _wrapSet(px, bx.floor() + px.width, by.floor(), s > 0.8 ? tip : (b.isOdd ? back : blade));
      final a = fan + 0.6 * s * s;
      bx += math.sin(a) * len / steps;
      by -= math.cos(a) * len / steps;
    }
  }
}

// ── Props ────────────────────────────────────────────────────────────────

/// The lighthouse, 40 × 120: a white tower with red bands, the lamp room's
/// yellow glass under a dark cap, a gallery, a door, all on a rocky base.
Px drawLighthouse() {
  const w = 40, h = 120;
  final px = Px(w, h);
  const cx = 20.0, towerTop = 30, towerBottom = 107;

  // Tower: tapered, banded, round (lit left, shaded right).
  for (var y = towerTop; y < towerBottom; y++) {
    final hw = 7.0 + (y - towerTop) / (towerBottom - towerTop) * 4.5;
    final red = (y >= 38 && y < 48) || (y >= 60 && y < 70) || (y >= 82 && y < 92);
    for (var x = 0; x < w; x++) {
      final dx = x + 0.5 - cx;
      if (dx.abs() > hw) continue;
      final u = (dx + hw) / (hw * 2);
      int c;
      if (u < 0.12) {
        c = red ? CovePal.paintRed : CovePal.paintWhiteShade;
      } else if (u < 0.34) {
        c = red ? CovePal.paintRedHi : CovePal.paintWhite;
      } else if (u < 0.68) {
        c = red ? CovePal.paintRed : CovePal.paintWhite;
      } else if (u < 0.86) {
        c = red ? CovePal.paintRedDark : CovePal.paintWhiteShade;
      } else {
        c = red ? mix(CovePal.paintRedDark, Pal.ink, 0.25) : CovePal.paintWhiteDeep;
      }
      // Seams between the courses of the tower.
      if (y % 8 == 3 && u > 0.12 && !red && noise(x, y, 81) < 0.5) c = mix(c, CovePal.paintWhiteDeep, 0.6);
      px.set(x, y, c);
    }
  }
  // Windows up the tower, each a dark slit with a white sill.
  for (final (wx, wy) in const [(19, 51), (21, 73)]) {
    px.rect(wx, wy, 2, 4, CovePal.capDark);
    px.set(wx, wy, CovePal.capLight);
    px.hline(wx - 1, wx + 2, wy + 4, CovePal.paintWhite);
  }
  // The door: an arched plank door in a dark frame, a step under it.
  for (var y = 94; y < towerBottom; y++) {
    for (var x = 15; x <= 24; x++) {
      final dx = x + 0.5 - 20, dy = y + 0.5 - 99;
      if (y < 99 && dx * dx + dy * dy * 1.4 > 25) continue;
      final inner = y >= 96 && x >= 16 && x <= 23 && (y >= 99 || dx * dx + dy * dy * 1.4 <= 13);
      if (!inner) {
        px.set(x, y, CovePal.capDark);
      } else {
        px.set(x, y, x == 19 || x == 16 ? CovePal.pierDark : (x < 19 ? CovePal.pierLight : CovePal.pier));
      }
    }
  }
  px.set(22, 101, Pal.metal);
  px.rect(14, 106, 12, 2, CovePal.wetRockLight);
  px.hline(14, 25, 106, CovePal.wetRockHi);

  // Gallery: a deck under the lamp room, a rail around it.
  px.rect(8, 27, 24, 3, CovePal.capDark);
  px.hline(8, 31, 27, CovePal.capLight);
  px.hline(9, 30, 30, CovePal.capDark);
  // The lamp room: yellow glass between dark mullions, the lamp lit.
  px.rect(13, 12, 14, 12, CovePal.windowGlow);
  for (var y = 12; y < 24; y++) {
    for (var x = 13; x < 27; x++) {
      final dx = x + 0.5 - 20, dy = y + 0.5 - 17.5;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d < 2.2) {
        px.set(x, y, CovePal.sunHi);
      } else if (d < 4.2) {
        px.set(x, y, Pal.lanternGlass);
      } else if (x > 22) {
        px.set(x, y, Pal.flame);
      }
    }
  }
  for (final x in const [13, 17, 22, 26]) {
    px.vline(x, 12, 23, CovePal.capDark);
  }
  px.set(14, 13, CovePal.sunHi);
  px.set(15, 14, CovePal.sunHi);
  px.rect(12, 24, 16, 3, CovePal.paintRed);
  px.hline(12, 27, 24, CovePal.paintRedHi);
  px.hline(12, 27, 26, CovePal.paintRedDark);
  // Rail: a top bar and posts, in front of the lamp room's base.
  px.hline(9, 30, 22, CovePal.capDark);
  for (final x in const [9, 13, 17, 22, 26, 30]) {
    px.vline(x, 22, 26, CovePal.capDark);
  }
  // Cap: a dark dome roof with a brim, a ball and vane on top.
  px.rect(11, 10, 18, 2, CovePal.capDark);
  px.hline(11, 28, 10, CovePal.capLight);
  px.polygon(const [(12, 10.5), (20, 3), (28, 10.5)], CovePal.capDark);
  px.polygon(const [(14, 9.5), (20, 4), (20, 9.5)], CovePal.capLight);
  px.vline(20, 1, 3, CovePal.capDark);
  px.set(20, 1, CovePal.paintRed);
  px.set(19, 1, CovePal.paintRedHi);

  // The rocky base: wet boulders, lit from the top left.
  void boulder(double x, double y, double rx, double ry) {
    px.ellipse(x, y, rx, ry, CovePal.wetRockDark);
    px.ellipse(x - rx * 0.12, y - ry * 0.16, rx * 0.84, ry * 0.78, CovePal.wetRock);
    px.ellipse(x - rx * 0.28, y - ry * 0.36, rx * 0.55, ry * 0.45, CovePal.wetRockLight);
    px.ellipse(x - rx * 0.42, y - ry * 0.58, rx * 0.22, ry * 0.18, CovePal.wetRockHi);
  }

  boulder(30.5, 112, 8, 7.5);
  boulder(9, 113, 8, 7);
  boulder(35, 117.5, 3.8, 3);
  boulder(20, 116, 12, 4.5);
  boulder(4.5, 117.5, 3.5, 2.8);
  // Barnacles and weed low on the rocks.
  for (var x = 0; x < w; x++) {
    if (!px.opaque(x, 118)) continue;
    if (noise(x, 1, 83) < 0.25) px.set(x, 117, CovePal.barnacle);
    if (noise(x, 2, 83) < 0.35) px.vline(x, 118, 119, x.isEven ? CovePal.kelp : CovePal.kelpDark);
  }
  px.outline(Pal.ink);
  return px;
}

/// A pier post, 8 × 48: weathered wood, a rope wrapped near the top,
/// slime and barnacles low down where the tide reaches.
Px drawPierPost() {
  const w = 8, h = 48;
  final px = Px(w, h);
  const cols = [CovePal.pierLight, CovePal.pierLight, CovePal.pier, CovePal.pier, CovePal.pierDark, CovePal.pierDeep];
  for (var y = 1; y < h; y++) {
    for (var x = 1; x < 7; x++) {
      var c = cols[x - 1];
      if (noise(x, y ~/ 3, 91) < 0.12 && x > 1 && x < 6) c = CovePal.pierDark;
      // The tide line: darker, wet wood below it.
      if (y >= 32) c = mix(c, CovePal.seaDeep, 0.3);
      px.set(x, y, c);
    }
  }
  // The cut top, with its rings.
  px.hline(1, 6, 1, CovePal.pierHi);
  px.hline(2, 5, 2, CovePal.pierLight);
  px.set(3, 2, CovePal.pierDark);
  // A split in the grain.
  px.vline(4, 16, 22, CovePal.pierDeep);
  px.set(3, 23, CovePal.pierDeep);
  // Rope: three wraps, twisted.
  for (var y = 6; y < 13; y++) {
    if (y == 9) continue;
    for (var x = 1; x < 7; x++) {
      final twist = (x + y) % 3 == 0;
      final shade = x >= 5;
      px.set(x, y, twist ? mix(Pal.rope, Pal.woodDark, 0.45) : (shade ? mix(Pal.rope, Pal.woodDark, 0.25) : Pal.rope));
    }
  }
  // Green slime at the tide line, barnacles below.
  for (var x = 1; x < 7; x++) {
    px.set(x, 32, CovePal.seagrass);
    if (noise(x, 33, 93) < 0.6) px.set(x, 33, CovePal.seagrassDark);
    if (noise(x, 34, 93) < 0.3) px.set(x, 34, CovePal.seagrassDark);
  }
  for (final (bx, by) in const [(2, 37), (5, 39), (3, 41), (2, 44), (5, 44), (4, 46)]) {
    px.set(bx, by, CovePal.wetRockDeep);
    px.set(bx - 1, by, CovePal.barnacleHi);
    px.set(bx + 1, by, CovePal.barnacle);
    px.set(bx, by - 1, CovePal.barnacleHi);
    px.set(bx, by + 1, CovePal.barnacleDark);
  }
  px.outline(Pal.ink);
  return px;
}

/// A barrel, 14 × 16: bulging staves and two iron hoops.
Px drawBarrel() {
  final px = Px(14, 16);
  for (var y = 1; y < 15; y++) {
    final half = 5.0 + math.sin((y - 0.5) / 14 * math.pi) * 1.0;
    for (var x = 0; x < 14; x++) {
      final dx = x + 0.5 - 7;
      if (dx.abs() > half) continue;
      final u = (dx + half) / (half * 2);
      var c = u < 0.25 ? Pal.woodLight : (u < 0.68 ? Pal.wood : (u < 0.86 ? Pal.woodDark : Pal.woodDeep));
      // Stave seams.
      if (x == 4 || x == 9) c = u < 0.5 ? Pal.wood : Pal.woodDeep;
      if (x == 4) c = Pal.woodDark;
      px.set(x, y, c);
    }
  }
  // The lid's rim.
  px.hline(2, 11, 1, Pal.woodLight);
  px.hline(3, 10, 2, Pal.woodDark);
  // Hoops.
  for (final y in const [4, 11]) {
    for (var x = 0; x < 14; x++) {
      if (!px.opaque(x, y)) continue;
      px.set(x, y, x < 6 ? Pal.metal : Pal.metalDark);
      px.set(x, y + 1, Pal.metalDark);
    }
  }
  px.outline(Pal.ink);
  return px;
}

/// A buoy, 14 × 22: a red-and-white float under a little lamp cage.
Px drawBuoy() {
  final px = Px(14, 22);
  // The float.
  for (var y = 9; y < 21; y++) {
    for (var x = 0; x < 14; x++) {
      final dx = x + 0.5 - 7, dy = y + 0.5 - 14.5;
      if ((dx * dx) / 36 + (dy * dy) / 36 > 1 && y < 19) continue;
      if (y >= 19 && dx.abs() > 4) continue;
      final u = (dx + 6) / 12;
      final red = y < 12 || (y >= 15 && y < 18);
      int c;
      if (y >= 18) {
        c = u < 0.4 ? CovePal.capLight : CovePal.capDark;
      } else if (u < 0.3) {
        c = red ? CovePal.paintRedHi : CovePal.paintWhite;
      } else if (u < 0.72) {
        c = red ? CovePal.paintRed : CovePal.paintWhite;
      } else {
        c = red ? CovePal.paintRedDark : CovePal.paintWhiteShade;
      }
      px.set(x, y, c);
    }
  }
  // A shine on the float.
  px.set(3, 12, CovePal.paintWhite);
  px.set(3, 13, CovePal.paintWhite);
  // The cage: two struts and a lamp under a cap.
  px.vline(4, 5, 9, Pal.metalDark);
  px.vline(9, 5, 9, Pal.metalDark);
  px.vline(5, 6, 8, Pal.metal);
  px.rect(5, 3, 4, 3, Pal.lanternGlass);
  px.set(5, 3, CovePal.sunHi);
  px.rect(4, 2, 6, 1, CovePal.capDark);
  px.set(6, 1, CovePal.capDark);
  px.set(7, 1, CovePal.capDark);
  px.hline(3, 10, 9, CovePal.capDark);
  px.outline(Pal.ink);
  return px;
}

/// A rowboat beached on the sand, 48 × 18: blue planked hull, a white
/// stripe, a wooden gunwale with two oarlocks, the stern square on the
/// left and the bow raised on the right.
Px drawRowboat() {
  final px = Px(48, 18);
  double sheer(int x) {
    final t = (x - 18) / 27;
    return 6 - 4 * t * t;
  }

  double keel(int x) {
    if (x > 30) return 16 - math.pow((x - 30) / 15, 2) * 12;
    if (x < 6) return 16 - (6 - x) * 1.3;
    return 16;
  }

  // The far gunwale and a seat, seen over the near side.
  for (var x = 4; x < 44; x++) {
    final y = sheer(x).round() - 1;
    if (y >= keel(x)) continue;
    px.set(x, y, Pal.woodDark);
  }
  px.rect(22, 4, 6, 2, Pal.wood);
  px.hline(22, 27, 4, Pal.woodLight);
  // The hull.
  for (var x = 2; x < 46; x++) {
    final top = sheer(x).round(), bottom = keel(x).round();
    for (var y = top; y <= bottom; y++) {
      final d = y - top;
      int c;
      if (d == 0) {
        c = Pal.woodLight;
      } else if (d == 1) {
        c = Pal.wood;
      } else if (d <= 3) {
        c = d == 2 ? CovePal.paintWhite : CovePal.paintWhiteShade;
      } else if (y >= bottom - 1) {
        c = CovePal.boatBlueDark;
      } else {
        c = (y - 4) % 3 == 0 ? CovePal.boatBlueDark : (d == 4 ? CovePal.boatBlueHi : CovePal.boatBlue);
      }
      px.set(x, y, c);
    }
  }
  // Stem post at the bow, transom edge at the stern, weathering.
  for (var y = 2; y < 16; y++) {
    for (var x = 44; x > 20; x--) {
      if (px.opaque(x, y) && px.get(x, y) != Pal.woodLight) {
        px.set(x, y, Pal.woodDark);
        break;
      }
    }
  }
  px.vline(2, sheer(2).round(), keel(2).round(), CovePal.boatBlueDark);
  for (var i = 0; i < 14; i++) {
    final x = 6 + (noise(i, 0, 101) * 34).floor(), y = 7 + (noise(i, 1, 101) * 7).floor();
    if (px.get(x, y) == CovePal.boatBlue) px.set(x, y, mix(CovePal.boatBlue, CovePal.paintWhite, 0.35));
  }
  // Oarlocks: little iron forks on the gunwale.
  for (final x in const [13, 32]) {
    final y = sheer(x).round();
    px.set(x, y - 1, Pal.metalDark);
    px.set(x - 1, y - 2, Pal.metal);
    px.set(x + 1, y - 2, Pal.metalDark);
  }
  px.outline(Pal.ink);
  return px;
}

/// A coil of rope on the ground, 14 × 8: three turns stacked, a dark hole
/// in the top one, the loose end trailing right.
Px drawRopeCoil() {
  final px = Px(14, 8);
  final light = mix(Pal.rope, Pal.white, 0.3);
  final shade = mix(Pal.rope, Pal.woodDark, 0.4);
  final deep = mix(Pal.rope, Pal.woodDeep, 0.65);
  bool inside(int x, int y, double cy) {
    final dx = (x + 0.5 - 6.0) / 5.4, dy = (y + 0.5 - cy) / 1.7;
    return dx * dx + dy * dy <= 1;
  }

  // Bottom turn first; each shows as a band under the one above it.
  for (final cy in const [5.4, 3.9, 2.4]) {
    for (var y = 0; y < 8; y++) {
      for (var x = 0; x < 14; x++) {
        if (!inside(x, y, cy)) continue;
        final twist = (x + y) % 3 == 0;
        final u = x / 11.5; // 0 left .. 1 right
        var c = u < 0.3 ? (twist ? Pal.rope : light) : (u > 0.75 ? (twist ? deep : shade) : (twist ? shade : Pal.rope));
        // The turn's lower edge: a dark seam above the turn below.
        if (!inside(x, y + 1, cy)) c = deep;
        px.set(x, y, c);
      }
    }
  }
  // The top: lit along its back edge, a dark hole in the middle.
  for (var x = 3; x < 9; x++) {
    if (px.get(x, 1) != deep) px.set(x, 1, x < 6 ? light : Pal.rope);
  }
  px.hline(4, 7, 2, deep);
  px.hline(5, 6, 3, shade);
  // The loose end.
  px.set(11, 6, Pal.rope);
  px.set(12, 6, shade);
  px.outline(Pal.ink);
  return px;
}

/// A fishing net hung on a line, 40 × 30: a diamond mesh (mostly holes)
/// sagging under a head rope strung with cork floats.
Px drawFishNet() {
  const w = 40, h = 30;
  final px = Px(w, h);
  final netLight = mix(Pal.rope, CovePal.drift, 0.4);
  final netDark = mix(Pal.rope, CovePal.pierDark, 0.45);
  double rope(int x) => 3 + math.sin((x + 0.5) / w * math.pi) * 2.2;
  double hem(int x) {
    // The bottom edge: gathered at the ends, sagging between, a bit ragged.
    final t = (x + 0.5) / w;
    return 6 + math.sin(t * math.pi) * 19 + math.sin(t * math.pi * 3) * 2 + noise(x, 0, 111) * 1.5;
  }

  for (var x = 1; x < w - 1; x++) {
    final top = rope(x).round() + 1, bottom = hem(x).round();
    for (var y = top; y <= math.min(bottom, h - 1); y++) {
      // Mesh pinched together near the hanging points.
      final squeeze = 1 + (1 - math.sin((x + 0.5) / w * math.pi)) * 0.6;
      final mx = (x * squeeze).round();
      final a = (mx + y) % 4 == 0, b = (mx - y) % 4 == 0;
      if (a) px.set(x, y, netLight);
      if (b) px.set(x, y, netDark);
      if (y == bottom && (a || b || x.isEven)) px.set(x, y, netDark);
    }
  }
  // Two small floats knotted to the hem.
  final over = Px(w, h);
  for (final x in const [13, 27]) {
    final y = hem(x).round();
    over.ellipse(x + 0.5, y + 0.5, 1.6, 1.3, CovePal.cork);
    over.set(x, y - 1, mix(CovePal.cork, CovePal.sunHi, 0.4));
  }
  // The head rope and its corks.
  for (var x = 1; x < w - 1; x++) {
    final y = rope(x).round();
    over.set(x, y, (x % 3 == 0) ? mix(Pal.rope, Pal.woodDark, 0.35) : Pal.rope);
  }
  for (final x in const [5, 13, 21, 29, 35]) {
    final y = rope(x).round();
    over.ellipse(x + 0.5, y + 0.5, 2.2, 1.5, CovePal.cork);
    over.set(x - 1, y - 1, mix(CovePal.cork, CovePal.sunHi, 0.45));
    over.set(x + 1, y + 1, CovePal.corkDark);
  }
  // Knotted loops at the ends, where it hangs from.
  over.rect(1, rope(1).round() - 2, 2, 2, Pal.rope);
  over.rect(w - 3, rope(w - 2).round() - 2, 2, 2, Pal.rope);
  over.outline(Pal.ink);
  px.paste(over, 0, 0);
  return px;
}

/// A fisherman's shack, 56 × 52: weathered board walls under a dark
/// shingled gable, a plank door, a warm-lit window, a lifebuoy, a stove
/// pipe and a little porch on posts.
Px drawShack() {
  const w = 56, h = 52;
  final px = Px(w, h);

  // Board walls (and the gable over them), boards four pixels wide.
  for (var y = 9; y < 44; y++) {
    for (var x = 6; x < 50; x++) {
      // The gable: under the roof's slope.
      if (y < 20 && (x + 0.5 - 28).abs() > (y - 7) * 1.85) continue;
      final b = (x - 6) % 4;
      final board = (x - 6) ~/ 4;
      final grey = noise(board, 0, 121) < 0.3;
      var c = b == 0 ? CovePal.pierLight : (b == 3 ? CovePal.pierDark : CovePal.pier);
      if (grey && b != 3) c = b == 0 ? CovePal.drift : CovePal.driftDark;
      if (noise(x, y ~/ 2, 122) < 0.06 && b != 0) c = CovePal.pierDeep;
      // Shade under the eaves and toward the right.
      if (x > 44 && b != 0) c = mix(c, CovePal.pierDeep, 0.3);
      px.set(x, y, c);
    }
  }
  // A plank across the gable's foot.
  px.rect(6, 19, 44, 2, CovePal.pierDark);
  px.hline(6, 49, 19, CovePal.pierLight);
  // A round vent in the gable.
  px.disc(28, 14, 2, CovePal.pierDeep);
  px.set(27, 13, CovePal.capDark);

  // The door.
  px.rect(22, 27, 11, 17, CovePal.pierDeep);
  for (var y = 28; y < 44; y++) {
    for (var x = 23; x < 32; x++) {
      final b = (x - 23) % 3;
      px.set(x, y, b == 0 ? CovePal.pierDark : (b == 1 ? mix(CovePal.pierDark, CovePal.pier, 0.5) : CovePal.pierDeep));
    }
  }
  px.hline(23, 31, 31, CovePal.pierDeep);
  px.hline(23, 31, 39, CovePal.pierDeep);
  px.line(23, 38, 31, 32, CovePal.pierDark);
  px.set(30, 35, Pal.metal);
  px.set(30, 36, Pal.metalDark);

  // The window: warm light behind a cross of bars.
  px.rect(36, 24, 10, 9, CovePal.pierHi);
  px.rect(37, 25, 8, 7, CovePal.windowGlow);
  px.rect(37, 25, 3, 2, CovePal.sunHi);
  px.vline(41, 25, 31, CovePal.pierDark);
  px.hline(37, 44, 28, CovePal.pierDark);
  px.hline(37, 44, 31, Pal.flame);
  px.hline(35, 46, 33, CovePal.pierLight);

  // A lifebuoy on the wall.
  for (var y = 23; y < 35; y++) {
    for (var x = 8; x < 20; x++) {
      final dx = x + 0.5 - 13.5, dy = y + 0.5 - 28.5;
      final d = math.sqrt(dx * dx + dy * dy);
      if (d > 5.2 || d < 2.4) continue;
      final a = math.atan2(dy, dx);
      final red = ((a + math.pi) / (math.pi / 2)).floor().isEven;
      final lit = dx + dy < -1;
      final c = red
          ? (lit ? CovePal.paintRedHi : CovePal.paintRed)
          : (lit ? CovePal.paintWhite : CovePal.paintWhiteShade);
      px.set(x, y, d > 4.4 && !lit ? (red ? CovePal.paintRedDark : CovePal.paintWhiteDeep) : c);
    }
  }
  px.vline(13, 21, 23, Pal.rope);

  // The roof: two thick shingled slopes, the left one lit.
  for (var y = 1; y < 24; y++) {
    for (var x = 0; x < w; x++) {
      final dx = x + 0.5 - 28;
      final slope = dx.abs() / 1.85 + 2; // the roof's upper edge at this x
      final under = slope + 4.5;
      if (y + 0.5 < slope || y + 0.5 > under || dx.abs() > 27) continue;
      final left = dx < 0;
      final course = ((y + 0.5 - slope) / 1.5).floor();
      final cell = ((x + (course.isOdd ? 2 : 0)) ~/ 4);
      int c;
      if (y + 0.5 - slope < 1) {
        c = left ? CovePal.capLight : CovePal.capDark;
      } else if ((x + (course.isOdd ? 2 : 0)) % 4 == 0) {
        c = mix(CovePal.capDark, Pal.ink, 0.3);
      } else {
        final n = noise(cell, course, 131);
        c = left ? (n < 0.3 ? CovePal.capDark : CovePal.capLight) : (n < 0.6 ? CovePal.capDark : CovePal.capLight);
        if (!left) c = mix(c, Pal.ink, 0.15);
      }
      if (y + 0.5 > under - 1) c = mix(CovePal.capDark, Pal.ink, 0.35);
      px.set(x, y, c);
    }
  }
  // The ridge cap.
  px.rect(26, 1, 4, 2, CovePal.pierLight);
  px.hline(26, 29, 2, CovePal.pierDark);
  // The stove pipe, out through the right slope.
  px.rect(40, 1, 3, 8, Pal.metalDark);
  px.vline(40, 2, 8, Pal.metal);
  px.rect(39, 1, 5, 1, Pal.metalDark);

  // The porch: planks on posts.
  for (var x = 2; x < 54; x++) {
    px.set(x, 44, CovePal.pierLight);
    px.set(x, 45, x % 7 == 6 ? CovePal.pierDark : CovePal.pier);
    px.set(x, 46, CovePal.pierDark);
  }
  for (final x in const [4, 26, 49]) {
    px.rect(x, 47, 3, 5, CovePal.pierDark);
    px.vline(x, 47, 51, CovePal.pier);
  }
  px.outline(Pal.ink);
  return px;
}
