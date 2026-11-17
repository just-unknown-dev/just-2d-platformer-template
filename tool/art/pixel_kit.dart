// Drawing helpers shared by the template's pixel-art tools (tool/make_*):
// the Mossfall palette, stable noise, shapes, ASCII stamps and outlines,
// over the Sprite Studio's own PixelBuffer.
//
// Everything is drawn in "art pixels"; the tools write the sheets two
// screen pixels to an art pixel, so a 16-pixel tile is 32 world units.

import 'dart:math' as math;

import 'package:just_sprite_editor/document.dart';

export 'package:just_sprite_editor/document.dart';

/// The Mossfall palette (ARGB).
abstract final class Pal {
  // Ink and neutrals.
  static const ink = 0xFF1E1A2B;
  static const inkSoft = 0xFF3A3150;
  static const white = 0xFFFFFFFF;
  static const clear = 0x00000000;

  // Pip the fox.
  static const fox = 0xFFE8742E;
  static const foxShade = 0xFFC2501F;
  static const foxLight = 0xFFF7A24C;
  static const cream = 0xFFF8E8C8;
  static const creamShade = 0xFFDCC09A;
  static const paw = 0xFF3B2A2F;
  static const scarf = 0xFF2BB3A3;
  static const scarfShade = 0xFF1A7F7A;
  static const scarfLight = 0xFF6FE0CF;
  static const satchel = 0xFF8A5A33;
  static const satchelShade = 0xFF63402A;

  // Meadow.
  static const grassHi = 0xFFC2EC6E;
  static const grassLight = 0xFF86CC4E;
  static const grass = 0xFF52A33F;
  static const grassDark = 0xFF2F6E3B;
  static const dirtLight = 0xFFA97448;
  static const dirt = 0xFF8A5A38;
  static const dirtDark = 0xFF6A422A;
  static const dirtDeep = 0xFF472A1C;
  static const pebble = 0xFFB3AA9C;
  static const pebbleDark = 0xFF7E766C;
  static const petalRed = 0xFFF0566A;
  static const petalYellow = 0xFFFFD84A;
  static const petalWhite = 0xFFF4F1FF;
  static const petalBlue = 0xFF7AA8FF;

  // Sky and distance.
  static const skyTop = 0xFF4E8FE0;
  static const skyMid = 0xFF8CC6F0;
  static const skyLow = 0xFFCDEBF5;
  static const horizon = 0xFFFCE7B8;
  static const sun = 0xFFFFF2B8;
  static const cloud = 0xFFFFFFFF;
  static const cloudShade = 0xFFD6E6F7;
  static const cloudDeep = 0xFFB5CBE8;
  static const farHill = 0xFF9CB8DF;
  static const farHillShade = 0xFF86A2CF;
  static const midHill = 0xFF6FAE86;
  static const midHillShade = 0xFF5A9573;
  static const nearTree = 0xFF3E7D50;
  static const nearTreeShade = 0xFF2D603F;
  static const nearTreeLight = 0xFF57995F;
  static const trunk = 0xFF5C3D2E;

  // Wood.
  static const woodLight = 0xFFC99060;
  static const wood = 0xFFA06E44;
  static const woodDark = 0xFF74492E;
  static const woodDeep = 0xFF4E3020;
  static const rope = 0xFFD9B77E;
  static const metal = 0xFFB9C4D6;
  static const metalDark = 0xFF6F7A8F;

  // Water.
  static const foam = 0xFFD8F2FF;
  static const waterLight = 0xFF6BB5F2;
  static const water = 0xFF3F86D8;
  static const waterDeep = 0xFF2B5CA6;

  // Cave.
  static const rockRim = 0xFF8C84AC;
  static const rockLight = 0xFF6A6488;
  static const rock = 0xFF4E4867;
  static const rockDark = 0xFF39344E;
  static const rockDeep = 0xFF282437;
  static const crystalHi = 0xFFE6FCFF;
  static const crystalLight = 0xFF8FE8FF;
  static const crystal = 0xFF3FB4E8;
  static const crystalDark = 0xFF2271B5;
  static const pinkHi = 0xFFFFD6F2;
  static const pink = 0xFFFF86D2;
  static const pinkDark = 0xFFC44CA4;
  static const glowCap = 0xFF7A54E0;
  static const glowCapDark = 0xFF5236A8;
  static const glowStem = 0xFFB8FFD0;
  static const glowSpot = 0xFF9DFF7A;

  // Ruins.
  static const stoneHi = 0xFFD8CFB8;
  static const stoneLight = 0xFFBDB29A;
  static const stone = 0xFF9C917C;
  static const stoneDark = 0xFF7A705F;
  static const stoneDeep = 0xFF574F44;
  static const moss = 0xFF79A947;
  static const mossDark = 0xFF537D33;
  static const rune = 0xFF7FFFE0;

  // Treasure.
  static const goldHi = 0xFFFFF6B8;
  static const gold = 0xFFFFD447;
  static const goldShade = 0xFFF0A22B;
  static const goldDark = 0xFFB0661C;
  static const gemHi = 0xFFE0FFF3;
  static const gemLight = 0xFF8CF7C8;
  static const gem = 0xFF35D49A;
  static const gemDark = 0xFF1B8A6A;

  // Creatures.
  static const slimeHi = 0xFFE2FFB8;
  static const slimeLight = 0xFFA6EC6A;
  static const slime = 0xFF6CC24A;
  static const slimeDark = 0xFF3F8A3A;
  static const emberHi = 0xFFFFE0A8;
  static const emberLight = 0xFFFFB84E;
  static const ember = 0xFFF07F2E;
  static const emberDark = 0xFFB04A1F;
  static const bat = 0xFF5C4280;
  static const batDark = 0xFF3E2A5A;
  static const batWing = 0xFF8462AC;
  static const batEye = 0xFFFFE066;
  static const golem = 0xFF9A958A;
  static const golemLight = 0xFFBDB8AB;
  static const golemDark = 0xFF6F6B62;
  static const golemDeep = 0xFF4E4B45;

  // Light.
  static const flameHi = 0xFFFFF4C2;
  static const flame = 0xFFFFC24A;
  static const flameDark = 0xFFF07A2E;
  static const lanternGlass = 0xFFFFE9A0;
}

/// A stable pseudo-random number in [0, 1) for a pixel: texture without
/// randomness from run to run.
double noise(int x, int y, [int seed = 0]) {
  var h = x * 374761393 + y * 668265263 + seed * 1442695041;
  h = (h ^ (h >> 13)) * 1274126177;
  h = h ^ (h >> 16);
  return (h & 0xFFFF) / 0x10000;
}

/// Smooth value noise in [0, 1): [noise] sampled on a [cell]-pixel grid and
/// blended, for soft blotches and ridgelines.
double smoothNoise(double x, double y, double cell, [int seed = 0]) {
  final gx = x / cell, gy = y / cell;
  final x0 = gx.floor(), y0 = gy.floor();
  final fx = gx - x0, fy = gy - y0;
  double s(double t) => t * t * (3 - 2 * t);
  final a = noise(x0, y0, seed), b = noise(x0 + 1, y0, seed);
  final c = noise(x0, y0 + 1, seed), d = noise(x0 + 1, y0 + 1, seed);
  final top = a + (b - a) * s(fx), bottom = c + (d - c) * s(fx);
  return top + (bottom - top) * s(fy);
}

/// Mixes two ARGB colours: [t] 0 is [a], 1 is [b].
int mix(int a, int b, double t) {
  final u = t.clamp(0.0, 1.0);
  int ch(int shift) {
    final x = (a >> shift) & 0xFF, y = (b >> shift) & 0xFF;
    return (x + (y - x) * u).round() & 0xFF;
  }

  return ch(24) << 24 | ch(16) << 16 | ch(8) << 8 | ch(0);
}

/// [color] with its alpha set to [alpha] (0-255).
int withAlpha(int color, int alpha) => (alpha & 0xFF) << 24 | color & 0xFFFFFF;

/// A canvas over a [PixelBuffer], drawing in art pixels.
class Px {
  Px(int width, int height) : buffer = PixelBuffer(width, height);
  Px.of(this.buffer);

  final PixelBuffer buffer;

  int get width => buffer.width;
  int get height => buffer.height;

  int get(int x, int y) => buffer.get(x, y);
  bool opaque(int x, int y) => buffer.inside(x, y) && (get(x, y) >>> 24) != 0;

  void set(int x, int y, int color) {
    if (!buffer.inside(x, y)) return;
    if ((color >>> 24) == 0xFF || (color >>> 24) == 0) {
      buffer.set(x, y, color);
    } else {
      // Blend translucent colours over what is there.
      final under = get(x, y);
      final a = (color >>> 24) / 255;
      final out = (under >>> 24) == 0
          ? color
          : mix(under, color | 0xFF000000, a);
      buffer.set(x, y, out);
    }
  }

  /// Sets the pixel only where nothing is drawn yet.
  void under(int x, int y, int color) {
    if (!opaque(x, y)) set(x, y, color);
  }

  /// Sets the pixel only where something is drawn already.
  void over(int x, int y, int color) {
    if (opaque(x, y)) set(x, y, color);
  }

  void rect(int x, int y, int w, int h, int color) {
    for (var yy = y; yy < y + h; yy++) {
      for (var xx = x; xx < x + w; xx++) {
        set(xx, yy, color);
      }
    }
  }

  void hline(int x0, int x1, int y, int color) {
    for (var x = math.min(x0, x1); x <= math.max(x0, x1); x++) {
      set(x, y, color);
    }
  }

  void vline(int x, int y0, int y1, int color) {
    for (var y = math.min(y0, y1); y <= math.max(y0, y1); y++) {
      set(x, y, color);
    }
  }

  /// A one-pixel line (Bresenham).
  void line(int x0, int y0, int x1, int y1, int color) {
    var dx = (x1 - x0).abs(), sx = x0 < x1 ? 1 : -1;
    var dy = -(y1 - y0).abs(), sy = y0 < y1 ? 1 : -1;
    var err = dx + dy;
    var x = x0, y = y0;
    while (true) {
      set(x, y, color);
      if (x == x1 && y == y1) break;
      final e2 = 2 * err;
      if (e2 >= dy) {
        err += dy;
        x += sx;
      }
      if (e2 <= dx) {
        err += dx;
        y += sy;
      }
    }
  }

  /// A thick line: discs of [r] along it.
  void thickLine(double x0, double y0, double x1, double y1, double r, int c) {
    final steps = math.max(1, ((x1 - x0).abs() + (y1 - y0).abs()).ceil() * 2);
    for (var i = 0; i <= steps; i++) {
      final t = i / steps;
      disc(x0 + (x1 - x0) * t, y0 + (y1 - y0) * t, r, c);
    }
  }

  /// A filled ellipse centred on ([cx], [cy]) — pixel centres inside it.
  void ellipse(double cx, double cy, double rx, double ry, int color) {
    if (rx <= 0 || ry <= 0) return;
    for (var y = (cy - ry).floor(); y <= (cy + ry).ceil(); y++) {
      for (var x = (cx - rx).floor(); x <= (cx + rx).ceil(); x++) {
        final nx = (x + 0.5 - cx) / rx, ny = (y + 0.5 - cy) / ry;
        if (nx * nx + ny * ny <= 1) set(x, y, color);
      }
    }
  }

  void disc(double cx, double cy, double r, int color) =>
      ellipse(cx, cy, r, r, color);

  /// A filled polygon (even-odd), points in art pixels.
  void polygon(List<(double, double)> points, int color) {
    if (points.length < 3) return;
    var minY = points.first.$2, maxY = minY;
    for (final p in points) {
      minY = math.min(minY, p.$2);
      maxY = math.max(maxY, p.$2);
    }
    for (var y = minY.floor(); y <= maxY.ceil(); y++) {
      final sy = y + 0.5;
      final xs = <double>[];
      for (var i = 0; i < points.length; i++) {
        final a = points[i], b = points[(i + 1) % points.length];
        if ((a.$2 <= sy && b.$2 > sy) || (b.$2 <= sy && a.$2 > sy)) {
          xs.add(a.$1 + (sy - a.$2) / (b.$2 - a.$2) * (b.$1 - a.$1));
        }
      }
      xs.sort();
      for (var i = 0; i + 1 < xs.length; i += 2) {
        for (var x = xs[i].round(); x < xs[i + 1].round(); x++) {
          set(x, y, color);
        }
      }
    }
  }

  /// Draws [rows] of characters at ([x], [y]); each character is looked up
  /// in [palette], and anything not in it (`.` or space) is left alone.
  void stamp(
    List<String> rows,
    Map<String, int> palette,
    int x,
    int y, {
    bool flipX = false,
  }) {
    for (var r = 0; r < rows.length; r++) {
      final row = rows[r];
      for (var c = 0; c < row.length; c++) {
        final color = palette[row[c]];
        if (color == null) continue;
        set(flipX ? x + row.length - 1 - c : x + c, y + r, color);
      }
    }
  }

  /// Rings everything drawn with [color]: each empty pixel beside a drawn
  /// one (four ways, or eight with [diagonal]) is filled.
  void outline(int color, {bool diagonal = false}) {
    final add = <(int, int)>[];
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (opaque(x, y)) continue;
        var touch =
            opaque(x - 1, y) ||
            opaque(x + 1, y) ||
            opaque(x, y - 1) ||
            opaque(x, y + 1);
        if (!touch && diagonal) {
          touch =
              opaque(x - 1, y - 1) ||
              opaque(x + 1, y - 1) ||
              opaque(x - 1, y + 1) ||
              opaque(x + 1, y + 1);
        }
        if (touch) add.add((x, y));
      }
    }
    for (final (x, y) in add) {
      buffer.set(x, y, color);
    }
  }

  /// Shades every drawn pixel of [from] that has an empty or other-coloured
  /// pixel at ([dx], [dy]) beside it with [to]: a cheap rim light or shade.
  void rim(int from, int to, int dx, int dy) {
    final hits = <(int, int)>[];
    for (var y = 0; y < height; y++) {
      for (var x = 0; x < width; x++) {
        if (get(x, y) != from) continue;
        if (get(x + dx, y + dy) != from) hits.add((x, y));
      }
    }
    for (final (x, y) in hits) {
      buffer.set(x, y, to);
    }
  }

  /// Replaces every pixel of colour [from] with [to].
  void recolor(int from, int to) {
    for (var i = 0; i < buffer.pixels.length; i++) {
      if (buffer.pixels[i] == from) buffer.pixels[i] = to;
    }
  }

  /// Copies [src] onto this canvas at ([dx], [dy]), skipping its empty
  /// pixels.
  void paste(Px src, int dx, int dy, {bool flipX = false}) {
    for (var y = 0; y < src.height; y++) {
      for (var x = 0; x < src.width; x++) {
        final c = src.get(x, y);
        if ((c >>> 24) == 0) continue;
        set(flipX ? dx + src.width - 1 - x : dx + x, dy + y, c);
      }
    }
  }

  /// A copy [factor] times the size, each art pixel a block.
  PixelBuffer scaled(int factor) => buffer.scaledUp(factor);
}

/// Builds a sheet of [frames] laid in a row, each [w] × [h].
Px row(List<Px> frames) {
  final w = frames.first.width, h = frames.first.height;
  final out = Px(w * frames.length, h);
  for (var i = 0; i < frames.length; i++) {
    out.paste(frames[i], i * w, 0);
  }
  return out;
}
