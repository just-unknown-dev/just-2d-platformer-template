// Draws Tidewrack Cove's shore tileset and writes what the Tileset Editor
// would on Save: the image and its .tileset.json (what each tile is: its
// collision, kind, animation).
//
//     flutter test tool/make_cove_tilesets.dart
//
// (The Flutter test runner, not `dart run`: the engine's tile classes use
// dart:ui.) Writes assets/tilesets/shore.png and shore.tileset.json. Open
// it in the editor's Tileset Editor to change it; this script is only how
// it got here.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' show Offset, Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';

import 'art/cove_tiles.dart';
import 'art/pixel_kit.dart';
import 'art/tilesets.dart';

const _dir = 'assets/tilesets';
const _px = 32.0; // a tile, in image pixels

typedef _S = ShoreTiles;

void main() {
  test('shore', () async => _write('shore', _shore()));
}

// ── Shared ───────────────────────────────────────────────────────────────

TileShape _rect(double l, double t, double w, double h) =>
    TileRectShape(Rect.fromLTWH(l, t, w, h));

TilesetData _tileset(String name) => TilesetData(
  name: name,
  image: '$_dir/$name.png',
  imageWidth: (tile * columns * 2),
  imageHeight: (tile * rows * 2),
  tileWidth: _px.round(),
  tileHeight: _px.round(),
  columns: columns,
  tileCount: columns * rows,
);

/// The blob block: solid tiles and a terrain the Terrain tool paints.
void _terrain(TilesetData ts, String name, int color) {
  final set = WangSetData(
    name: name,
    colors: [
      WangColorData(name: name, color: color),
      WangColorData(name: 'Air', color: 0xFF5FCDE4),
    ],
  );
  WangTemplate.blob47.applyTo(set, firstTile: 0, tilesetColumns: columns);
  ts.wangSets.add(set);
  for (var i = 0; i < blobMasks.length; i++) {
    ts.tileOrNew(tileAt(i % 7, i ~/ 7)).collision = TileCollision.full(_px, _px);
  }
}

void _slope(TilesetData ts, int id, List<Offset> points) =>
    ts.tileOrNew(id).collision = TileCollision(shapes: [TilePolygonShape(points)]);

/// The slopes every terrain shares: 45° up and down.
const _up45 = [Offset(0, 32), Offset(32, 0), Offset(32, 32)];
const _down45 = [Offset(0, 0), Offset(32, 32), Offset(0, 32)];

void _oneWay(TilesetData ts, Iterable<int> ids) {
  for (final id in ids) {
    ts.tileOrNew(id).collision = TileCollision(kind: 'oneWay', shapes: [_rect(0, 0, 32, 10)]);
  }
}

void _hazard(TilesetData ts, int id, TileShape shape, {bool respawn = false}) {
  final t = ts.tileOrNew(id)
    ..collision = TileCollision(kind: 'hazard', shapes: [shape])
    ..properties.set('damage', 1.0, TilePropertyType.float);
  if (respawn) t.properties.set('respawnOnHit', true, TilePropertyType.bool);
}

void _crumbling(TilesetData ts, int id) => ts.tileOrNew(id)
  ..collision = TileCollision(kind: 'crumbling', shapes: [_rect(0, 0, 32, 32)])
  ..properties.set('crumbleDelay', 0.4, TilePropertyType.float)
  ..properties.set('respawnDelay', 2.5, TilePropertyType.float);

void _water(TilesetData ts, List<int> frames, int body) {
  ts.tileOrNew(frames.first)
    ..className = 'water'
    ..animation = [for (final f in frames) TileFrame(f, 220)];
  ts.tileOrNew(body).className = 'water';
  // Falling in hurts and sends you back to the checkpoint.
  _hazard(ts, body, _rect(0, 6, 32, 26), respawn: true);
}

Future<void> _write(String name, (Px, TilesetData) built) async {
  final (art, ts) = built;
  final image = art.scaled(2);
  Directory(_dir).createSync(recursive: true);
  File('$_dir/$name.png').writeAsBytesSync(PngEncoder.encode(image));
  File('$_dir/$name.tileset.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(ts.toJson())}\n',
  );
  expect(ts.tileCount, columns * rows);
}

/// Sets art pixel ([x], [y]) of tile [id].
void _dot(Px px, int id, int x, int y, int color) =>
    px.set((id % columns) * tile + x, (id ~/ columns) * tile + y, color);

// ── Pieces ───────────────────────────────────────────────────────────────

/// A weathered dock plank: [ledge]'s shape, board ends and grain on it.
int? _pierPlank(int x, int y, int kind) {
  final c = ledge(x, y, kind, top: CovePal.pierHi, face: CovePal.pier, under: CovePal.pierDeep);
  if (c == null || y == 0 || y == 6) return c;
  if (y > 6) return CovePal.pierDark; // the brackets under the ends
  if ((kind == 0 && x == 0) || (kind == 2 && x == 15)) return CovePal.pierDark;
  // Board ends every eight pixels, a nail beside each.
  if (x % 8 == 7) return CovePal.pierDeep;
  if (x % 8 == 1 && y == 3) return CovePal.pierDeep;
  if (y == 1) return CovePal.pierLight;
  if (y == 5) return CovePal.pierDark;
  // Long grain streaks.
  if (noise((x + y * 3) ~/ 4, y, 61) < 0.22) return CovePal.pierDark;
  return CovePal.pier;
}

/// Two purple sea urchins sitting on the tile's bottom, spines out.
Px _urchins() {
  final px = Px(16, 16);
  void urchin(double cx, double cy, double r) {
    // Spines first, fanned over the top half, long and short in turn.
    for (var i = 0; i <= 8; i++) {
      final a = math.pi * i / 8;
      final len = r + (i.isEven ? 3.4 : 2.4);
      final ex = (cx + math.cos(a) * len).round(), ey = (cy - math.sin(a) * len).round();
      px.line(cx.round(), cy.round(), ex, ey, CovePal.urchinSpine);
      px.set(ex, ey, CovePal.urchinLight);
    }
    // The shell: dark rim, body, a lit patch at the top left, bumps.
    px.ellipse(cx, cy, r, r * 0.9, CovePal.urchinDark);
    px.ellipse(cx - 0.3, cy - 0.4, r - 0.9, r * 0.9 - 0.9, CovePal.urchin);
    px.ellipse(cx - r * 0.35, cy - r * 0.4, r * 0.38, r * 0.3, CovePal.urchinLight);
    px.set((cx - r * 0.45).round(), (cy - r * 0.55).round(), CovePal.urchinHi);
  }

  urchin(4.2, 13.4, 3.0);
  urchin(11.4, 12.9, 3.6);
  return px;
}

const _shellInk = {
  'a': CovePal.shellDeep,
  'b': CovePal.shell,
  'c': CovePal.shellHi,
  'd': CovePal.shellDark,
};

/// A ribbed scallop and a little cockle on the sand.
Px _shellsA() {
  final px = Px(16, 16);
  px.stamp(const [
    '..aaaaa..',
    '.acbcbca.',
    'acbcbcbda',
    'acbcbcbda',
    'abcbcbdda',
    '.acbcbda.',
    '..acbda..',
    '.addddda.',
    '.aaaaaaa.',
  ], _shellInk, 1, 7);
  px.stamp(const [
    '.aaaa.',
    'acbcba',
    'abcbda',
    'abbdda',
    '.aaaa.',
  ], _shellInk, 10, 11);
  return px;
}

/// A spiral whelk lying on its side and a cowrie.
Px _shellsB() {
  final px = Px(16, 16);
  // Whorls from the tip of the spire to the body, each over the last.
  for (final (cx, cy, r) in const [(12.0, 6.2, 1.0), (10.7, 7.5, 1.6), (8.7, 9.4, 2.4), (5.6, 12.3, 3.4)]) {
    px.ellipse(cx, cy, r + 0.6, r + 0.4, CovePal.shellDeep);
    px.ellipse(cx - 0.2, cy - 0.1, r - 0.1, r - 0.3, CovePal.shell);
    px.ellipse(cx - r * 0.35, cy - r * 0.4, r * 0.5, r * 0.4, CovePal.sandHi);
  }
  // A spiral band round the body whorl, and its opening.
  px.line(3, 11, 7, 10, CovePal.shellDark);
  px.ellipse(3.6, 13.6, 1.3, 1.5, CovePal.shellDark);
  px.vline(2, 13, 14, CovePal.shellHi);
  // The cowrie.
  px.stamp(const [
    '.aaa.',
    'acbba',
    'adada',
    '.aaa.',
  ], _shellInk, 10, 12);
  return px;
}

/// Barnacles crusted on a wall: little pale cones, each open at the top.
Px _barnacles() {
  final px = Px(16, 16);
  const ink = {
    'a': CovePal.barnacleHi,
    'b': CovePal.barnacle,
    'k': CovePal.barnacleDark,
    'o': CovePal.wetRockDeep,
  };
  const big = ['.oo.', 'abbk', 'abbk'];
  const small = ['ao.', 'abk'];
  for (final (x, y) in const [(9, 3), (13, 7), (5, 7), (2, 11)]) {
    px.stamp(small, ink, x, y);
  }
  for (final (x, y) in const [(1, 8), (5, 11), (9, 9), (11, 13), (3, 3), (12, 1), (0, 13)]) {
    px.stamp(big, ink, x, y);
  }
  return px;
}

/// A sea surface frame [f] (0-2): foam crests drifting right over teal.
int? _seaTop(int x, int y, int f) {
  if (y < 5) return null;
  final wave = (x + f * 3) % 8;
  if (y == 5) return wave < 3 ? CovePal.foam : null;
  if (y == 6) return wave < 4 ? CovePal.foam : CovePal.seaHi;
  if (y == 7) return wave < 2 ? CovePal.seaHi : CovePal.seaLight;
  if (y == 8) return wave == 5 ? CovePal.seaLight : CovePal.sea;
  // Sunset glints on the swell.
  if (y <= 10 && noise(x + f * 5, y, 9) < 0.05) return CovePal.glint;
  // Dither down into the deep water of the body below.
  if (y == 13) return x.isEven ? CovePal.seaDeep : CovePal.sea;
  if (y > 13) return CovePal.seaDeep;
  if (noise(x, y, f) < 0.05) return CovePal.seaLight;
  return CovePal.sea;
}

int? _seaBody(int x, int y) {
  // Short ripple lines, a little lighter, on deep water.
  if (y % 4 == 1 && noise(x ~/ 3, y, 12) < 0.3) return CovePal.sea;
  if (noise(x, y, 13) < 0.025) return CovePal.seaLight;
  return CovePal.seaDeep;
}

/// Blades of seagrass rising from the tile's bottom, swaying, [seed]-shaped.
int? _seagrass(int x, int y, int seed, {int c1 = CovePal.seagrassLight, int c2 = CovePal.seagrass}) {
  int? hit;
  for (var b = 0; b < 9; b++) {
    final root = 1.5 + b * 1.6 + noise(b, 0, seed) * 1.2;
    final h = 5 + (noise(b, 1, seed) * 10).floor() - (b == 0 || b == 8 ? 3 : 0);
    final top = 16 - h;
    if (y < top) continue;
    final up = 15 - y;
    final sway = math.sin(up * 0.5 + noise(b, 2, seed) * 6) * (up / 5);
    // Wider at the root, a ribbon higher up.
    if ((x + 0.5 - root - sway).abs() <= (up < 4 ? 0.9 : 0.5)) {
      hit = y == top ? CovePal.seagrassHi : (b.isEven ? c1 : c2);
    }
  }
  return hit;
}

// ── Shore ────────────────────────────────────────────────────────────────

/// The shore tileset: its art and what each tile is.
(Px, TilesetData) _shore() {
  final px = Px(tile * columns, tile * rows);
  final ts = _tileset('shore');
  blobBlockInto(px, shoreLook);
  _terrain(ts, 'Shore', CovePal.sand);

  // Slopes: the meadow's six.
  slopeInto(px, _S.slopeUp, 16, 0, shoreLook);
  slopeInto(px, _S.slopeDown, 0, 16, shoreLook);
  slopeInto(px, _S.gentleUpLow, 16, 8, shoreLook);
  slopeInto(px, _S.gentleUpHigh, 8, 0, shoreLook);
  slopeInto(px, _S.gentleDownHigh, 0, 8, shoreLook);
  slopeInto(px, _S.gentleDownLow, 8, 16, shoreLook);
  _slope(ts, _S.slopeUp, _up45);
  _slope(ts, _S.slopeDown, _down45);
  _slope(ts, _S.gentleUpLow, const [Offset(0, 32), Offset(32, 16), Offset(32, 32)]);
  _slope(ts, _S.gentleUpHigh, const [Offset(0, 16), Offset(32, 0), Offset(32, 32), Offset(0, 32)]);
  _slope(ts, _S.gentleDownHigh, const [Offset(0, 0), Offset(32, 16), Offset(32, 32), Offset(0, 32)]);
  _slope(ts, _S.gentleDownLow, const [Offset(0, 16), Offset(32, 32), Offset(0, 32)]);

  // The pier: weathered dock planks you can jump up through.
  for (final (id, kind) in [(_S.pierLeft, 0), (_S.pier, 1), (_S.pierRight, 2)]) {
    tileInto(px, id, (x, y) => _pierPlank(x, y, kind));
  }
  _oneWay(ts, [_S.pierLeft, _S.pier, _S.pierRight]);

  artInto(px, _S.urchins, _urchins());
  _hazard(ts, _S.urchins, _rect(2, 18, 28, 14));

  // Crumbling: cracked sandstone.
  blobTileInto(px, _S.crumble, 0, shoreLook);
  for (final (x, y) in const [(3, 6), (4, 7), (5, 7), (6, 8), (11, 5), (10, 6), (10, 7), (9, 8), (7, 10), (8, 11), (8, 12), (4, 12), (12, 12), (13, 13)]) {
    _dot(px, _S.crumble, x, y, Pal.ink);
  }
  _crumbling(ts, _S.crumble);

  for (final (f, id) in [(0, _S.water0), (1, _S.water1), (2, _S.water2)]) {
    tileInto(px, id, (x, y) => _seaTop(x, y, f));
  }
  tileInto(px, _S.waterBody, _seaBody);
  _water(ts, [_S.water0, _S.water1, _S.water2], _S.waterBody);

  // Decor.
  artInto(px, _S.shellA, _shellsA());
  artInto(px, _S.shellB, _shellsB());
  tileInto(px, _S.starfish, (x, y) {
    // Five arms around a centre, standing on two of them.
    final dx = x + 0.5 - 8, dy = y + 0.5 - 10.2;
    final d = math.sqrt(dx * dx + dy * dy);
    final a = math.atan2(dx, -dy); // 0 up
    final arm = (a / (math.pi * 2 / 5)).round() * (math.pi * 2 / 5);
    final off = (a - arm).abs();
    final reach = 5.6;
    final width = 2.4 * (1 - d / (reach + 0.6)) + 0.4;
    if (d > reach || off * d > width) return null;
    if (d < 1.3) return CovePal.starHi;
    if (off * d > width - 0.9) return CovePal.starDark;
    if (dx < 0 && dy < 0) return CovePal.starHi;
    return noise(x, y, 21) < 0.2 ? CovePal.starHi : CovePal.star;
  });
  tileInto(px, _S.seagrassA, (x, y) => _seagrass(x, y, 3));
  tileInto(px, _S.seagrassB, (x, y) => _seagrass(x, y, 8, c1: CovePal.seagrass, c2: CovePal.seagrassDark));
  tileInto(px, _S.pebbles, (x, y) {
    // Beach pebbles: wet grey, sandy and pale, lit from the top left.
    const stones = [(3.2, 13.6, 2.7, 2.3, 0), (7.8, 14.3, 2.0, 1.7, 1), (12.0, 13.4, 3.0, 2.5, 2), (15.0, 14.9, 1.1, 0.9, 1)];
    const tints = [
      (CovePal.wetRockHi, CovePal.wetRockLight, CovePal.wetRock),
      (CovePal.sandHi, CovePal.sandLight, CovePal.sandShade),
      (Pal.metal, Pal.pebble, Pal.pebbleDark),
    ];
    for (final (cx, cy, rx, ry, t) in stones.reversed) {
      final dx = (x + 0.5 - cx) / rx, dy = (y + 0.5 - cy) / ry;
      if (dx * dx + dy * dy <= 1 && y <= 15) {
        final (hi, mid, lo) = tints[t];
        if (dy < -0.25 && dx < 0.3) return hi;
        return dx > 0.45 || dy > 0.5 ? lo : mid;
      }
    }
    return null;
  });
  tileInto(px, _S.driftwood, (x, y) {
    // A bleached branch lying on the sand, a stub of a twig up from it.
    final mid = 13.0 - (x - 8) * 0.12;
    if (x >= 1 && x <= 14 && (y + 0.5 - mid).abs() <= 1.6) {
      final dy = y + 0.5 - mid;
      if (x == 1 || x == 14) return CovePal.driftDark;
      if (dy < -0.6) return CovePal.driftHi;
      if (dy > 0.6) return CovePal.driftDark;
      return noise(x, y, 23) < 0.25 ? CovePal.driftDark : CovePal.drift;
    }
    if (x == 10 - (11 - y) ~/ 2 && y >= 7 && y <= 11) return y == 7 ? CovePal.driftHi : CovePal.drift;
    return null;
  });
  tileInto(px, _S.rock, (x, y) {
    // A wet boulder with a cap of barnacles.
    final nx = (x + 0.5 - 8) / 7, ny = (y + 0.5 - 12) / 4.8;
    if (nx * nx + ny * ny > 1 || y > 15) return null;
    if (ny < -0.55 && noise(x, y, 25) < 0.45) return x.isEven ? CovePal.barnacle : CovePal.barnacleDark;
    if (ny < -0.3 && nx < 0.2) return CovePal.wetRockHi;
    if (nx > 0.45 || ny > 0.55) return CovePal.wetRockDark;
    return noise(x, y, 26) < 0.15 ? CovePal.wetRockLight : CovePal.wetRock;
  });
  tileInto(px, _S.backFill, (x, y) {
    // Dark wet rock, the shore's strata faint in it.
    final n = noise(x, y, 57);
    final rock = mix(_strataTint(x, y), CovePal.wetRockDark, 0.8);
    if (n < 0.14) return mix(rock, CovePal.wetRockDeep, 0.7);
    if (n > 0.975) return CovePal.wetRockLight;
    return rock;
  });
  artInto(px, _S.barnacles, _barnacles());
  tileInto(px, _S.weedHang, (x, y) {
    // Kelp ribbons hanging from a ceiling, swaying.
    for (var s = 0; s < 4; s++) {
      final root = 2 + s * 4 + (noise(s, 0, 71) * 2).floor();
      final len = 6 + (noise(s, 1, 71) * 10).floor();
      if (y > len) continue;
      final sway = math.sin(y * 0.6 + s * 1.7) * (y / 8);
      final cx = root + sway;
      final w = y > len - 2 ? 0.5 : 1.0;
      if ((x + 0.5 - cx).abs() <= w) {
        if (y == len) return CovePal.kelpLight;
        return x + 0.5 < cx ? CovePal.kelpLight : (s.isEven ? CovePal.kelp : CovePal.kelpDark);
      }
    }
    return null;
  });
  return (px, ts);
}

/// The shore's sandstone strata as a plain fill (no lip, no edges).
int _strataTint(int x, int y) => shoreLook(x, y, null, null, null, null, 99);
