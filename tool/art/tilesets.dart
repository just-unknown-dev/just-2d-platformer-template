// The 2D level's three tilesets — meadow, cave and ruins — drawn tile by
// tile in art pixels (16 × 16, written two to a pixel: 32-pixel tiles).
//
// Each sheet is 11 tiles across and 7 down. Columns 0-6 hold a "blob"
// terrain block (WangTemplate.blob47: every way the eight neighbours of a
// solid cell can look), so the editor's Terrain tool paints with it and
// tool/make_2d_level.dart picks tiles the same way. Columns 7-10 hold the
// set's special tiles: slopes, one-way ledges, spikes, springs, crumbling
// ground, water and decor.

import 'dart:math' as math;

import 'pixel_kit.dart';

const tile = 16;
const columns = 11;
const rows = 7;

/// The id of the tile in [column], [row] of a sheet.
int tileAt(int column, int row) => row * columns + column;

/// The blob tiles' neighbour masks in template order (as
/// WangTemplate.blob47 lays them out): bits 1 N, 2 NE, 4 E, 8 SE, 16 S,
/// 32 SW, 64 W, 128 NW; a corner only counts when both edges beside it do.
final List<int> blobMasks = () {
  final out = <int>{};
  for (var m = 0; m < 256; m++) {
    out.add(blobMaskOf(m));
  }
  return out.toList()..sort();
}();

/// [m] with the corners that do not count cleared.
int blobMaskOf(int m) {
  var k = m;
  if (k & 1 == 0 || k & 4 == 0) k &= ~2;
  if (k & 4 == 0 || k & 16 == 0) k &= ~8;
  if (k & 16 == 0 || k & 64 == 0) k &= ~32;
  if (k & 64 == 0 || k & 1 == 0) k &= ~128;
  return k;
}

/// The sheet tile id of the blob tile for neighbour mask [m].
int blobTile(int m) {
  final i = blobMasks.indexOf(blobMaskOf(m));
  return tileAt(i % 7, i ~/ 7);
}

/// How one terrain looks, pixel by pixel: [top] is the depth below an open
/// top (or a slope's surface), [side] the distance to an open side,
/// [bottom] to an open bottom, [corner] to an inner corner; null when
/// there is none near.
typedef TerrainLook =
    int Function(int x, int y, int? top, int? side, int? bottom, int? corner, int seed);

/// The meadow's ground: a grass lip over dark loam with pebbles.
int meadowLook(int x, int y, int? top, int? side, int? bottom, int? corner, int seed) {
  final lip = 3 + (noise(x, 1, seed) * 2.2).floor();
  if (top != null && top <= lip) {
    if (top == 0) return noise(x, 0, seed) < 0.5 ? Pal.grassHi : Pal.grassLight;
    if (top == lip) return Pal.grassDark;
    if (side == 0) return Pal.grassDark;
    return top == 1 ? Pal.grassLight : Pal.grass;
  }
  if (side == 0 || bottom == 0 || corner == 0) return Pal.dirtDeep;
  if (side == 1 || bottom == 1 || corner == 1) return Pal.dirtDark;
  if (top != null && top == lip + 1) return Pal.dirtDeep;
  final n = noise(x, y, seed);
  if (n < 0.04) return Pal.pebble;
  if (n < 0.06) return Pal.pebbleDark;
  if (n < 0.2) return Pal.dirtDark;
  if (n > 0.9) return Pal.dirtLight;
  return Pal.dirt;
}

/// The cave's rock: a pale rim on top, blotched stone, dark undersides.
int caveLook(int x, int y, int? top, int? side, int? bottom, int? corner, int seed) {
  if (top == 0) return Pal.rockRim;
  if (top != null && top <= 2) return Pal.rockLight;
  if (side == 0 || bottom == 0 || corner == 0) return Pal.rockDeep;
  if (side == 1 || corner == 1) return Pal.rockDark;
  if (bottom != null && bottom <= 2) return Pal.rockDark;
  final blot = smoothNoise(x.toDouble(), y.toDouble(), 5, seed);
  final n = noise(x, y, seed);
  if (top != null && top == 3 && n < 0.3) return Pal.rockLight;
  if (n < 0.006) return Pal.glowSpot;
  if (blot < 0.32) return Pal.rockDark;
  if (blot > 0.72 || n > 0.93) return Pal.rockLight;
  return Pal.rock;
}

/// The ruins' brickwork: courses four pixels high, moss on open tops.
int ruinsLook(int x, int y, int? top, int? side, int? bottom, int? corner, int seed) {
  final moss = 2 + (noise(x, 2, seed) * 2).floor();
  if (top != null && top < moss) return top == 0 ? Pal.moss : Pal.mossDark;
  if (side == 0 || bottom == 0 || corner == 0) return Pal.stoneDeep;
  final course = y ~/ 4;
  final bx = (x + (course.isOdd ? 4 : 0)) % 8;
  if (y % 4 == 3 || bx == 7) return Pal.stoneDark;
  if (side == 1 || corner == 1 || (bottom != null && bottom <= 1)) {
    return Pal.stoneDark;
  }
  final brick = noise((x + (course.isOdd ? 4 : 0)) ~/ 8, course, seed);
  if (y % 4 == 0 || bx == 0) return brick > 0.5 ? Pal.stoneHi : Pal.stoneLight;
  if (noise(x, y, seed + 1) < 0.05) return Pal.moss;
  return brick > 0.66 ? Pal.stoneLight : brick < 0.2 ? Pal.stoneDark : Pal.stone;
}

/// Draws the blob tile for neighbour mask [m] of [look] at sheet tile
/// [id] of [px].
void blobTileInto(Px px, int id, int m, TerrainLook look) {
  final ox = (id % columns) * tile, oy = (id ~/ columns) * tile;
  final n = m & 1 != 0, e = m & 4 != 0, s = m & 16 != 0, w = m & 64 != 0;
  final ne = m & 2 != 0, se = m & 8 != 0, sw = m & 32 != 0, nw = m & 128 != 0;
  for (var y = 0; y < tile; y++) {
    for (var x = 0; x < tile; x++) {
      // Rounded outer corners.
      if (!n && !w && x + y < 2) continue;
      if (!n && !e && (15 - x) + y < 2) continue;
      if (!s && !w && x + (15 - y) < 2) continue;
      if (!s && !e && (15 - x) + (15 - y) < 2) continue;
      final top = n ? null : y;
      final bottom = s ? null : 15 - y;
      int? side;
      if (!w) side = x;
      if (!e) side = side == null ? 15 - x : math.min(side, 15 - x);
      int? corner;
      void inner(bool a, bool b, bool diag, int d) {
        if (a && b && !diag) corner = corner == null ? d : math.min(corner!, d);
      }

      inner(n, w, nw, math.max(x, y));
      inner(n, e, ne, math.max(15 - x, y));
      inner(s, e, se, math.max(15 - x, 15 - y));
      inner(s, w, sw, math.max(x, 15 - y));
      px.set(ox + x, oy + y, look(x, y, top, side, bottom, corner, id));
    }
  }
}

/// Draws a slope tile at [id]: ground below the line from ([y0] at the
/// left edge to [y1] at the right, in art pixels), the surface styled as
/// an open top.
void slopeInto(Px px, int id, double y0, double y1, TerrainLook look) {
  final ox = (id % columns) * tile, oy = (id ~/ columns) * tile;
  for (var x = 0; x < tile; x++) {
    final surface = y0 + (y1 - y0) * (x + 0.5) / tile;
    for (var y = 0; y < tile; y++) {
      if (y + 0.5 < surface) continue;
      final depth = (y + 0.5 - surface).floor();
      px.set(ox + x, oy + y, look(x, y, depth, null, null, null, id));
    }
  }
}

/// Fills tile [id] with [paint](x, y) → colour or null.
void tileInto(Px px, int id, int? Function(int x, int y) paint) {
  final ox = (id % columns) * tile, oy = (id ~/ columns) * tile;
  for (var y = 0; y < tile; y++) {
    for (var x = 0; x < tile; x++) {
      final c = paint(x, y);
      if (c != null) px.set(ox + x, oy + y, c);
    }
  }
}

/// Draws [art] (a small canvas) into tile [id], bottom-aligned and centred.
void artInto(Px px, int id, Px art) {
  final ox = (id % columns) * tile, oy = (id ~/ columns) * tile;
  px.paste(art, ox + (tile - art.width) ~/ 2, oy + tile - art.height);
}

/// Draws the blob block of [look] into [px].
void blobBlockInto(Px px, TerrainLook look) {
  for (var i = 0; i < blobMasks.length; i++) {
    blobTileInto(px, tileAt(i % 7, i ~/ 7), blobMasks[i], look);
  }
}

// ── Small pieces drawn into special tiles ─────────────────────────────────

/// Spikes along the bottom of a tile ([ceiling]: hanging from its top).
int? spikes(
  int x,
  int y, {
  bool ceiling = false,
  int light = Pal.metal,
  int dark = Pal.metalDark,
}) {
  final yy = ceiling ? 15 - y : y;
  if (yy >= 14) return dark;
  // Four spikes, each a triangle from row 13 up to a tip at row 5.
  final local = (x % 4) + 0.5 - 2;
  if (yy < 5) return null;
  final half = (yy - 4) * 2 / 9;
  if (local.abs() > half) return null;
  return local < 0 ? light : dark;
}

/// A one-way ledge piece: [kind] 0 left end, 1 middle, 2 right end.
int? ledge(int x, int y, int kind, {required int top, required int face, required int under}) {
  if (y > 6) {
    // Brackets under the ends.
    if (kind == 0 && x >= 2 && x <= 4 && y <= 10) return under;
    if (kind == 2 && x >= 11 && x <= 13 && y <= 10) return under;
    return null;
  }
  if (kind == 0 && x == 0 && (y == 0 || y == 6)) return null;
  if (kind == 2 && x == 15 && (y == 0 || y == 6)) return null;
  if (y == 0) return top;
  if (y == 6) return under;
  if ((kind == 0 && x == 0) || (kind == 2 && x == 15)) return under;
  return noise(x, y, kind) < 0.1 ? under : face;
}

/// A water surface frame [f] (0-2): foam crests drifting right.
int? waterTop(int x, int y, int f) {
  if (y < 5) return null;
  final wave = (x + f * 3) % 8;
  if (y == 5) return wave < 3 ? Pal.foam : null;
  if (y == 6) return wave < 4 ? Pal.foam : Pal.waterLight;
  if (y == 7) return wave < 2 ? Pal.waterLight : Pal.water;
  if (noise(x, y, f) < 0.05) return Pal.waterLight;
  return Pal.water;
}

int? waterBody(int x, int y) {
  if (noise(x, y, 4) < 0.04) return Pal.waterLight;
  return y > 10 ? Pal.waterDeep : Pal.water;
}

/// Blades of grass rising from the tile's bottom, [seed]-shaped.
int? tuft(int x, int y, int seed, {int c1 = Pal.grassLight, int c2 = Pal.grass}) {
  final h = (noise(x, 0, seed) * 9).floor() - (x % 3 == 0 ? 3 : 0);
  if (x < 2 || x > 13 || h < 2) return null;
  if (y < 16 - h) return null;
  return y == 16 - h ? Pal.grassHi : (x.isEven ? c1 : c2);
}
