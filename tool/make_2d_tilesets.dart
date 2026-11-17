// Draws the 2D level's three tilesets and writes what the Tileset Editor
// would on Save: each image and its .tileset.json (what each tile is: its
// collision, kind, animation), plus the cave's normal map.
//
//     flutter test tool/make_2d_tilesets.dart
//
// (The Flutter test runner, not `dart run`: the engine's tile classes use
// dart:ui.) Writes assets/tilesets/{meadow,cave,ruins}.png and
// .tileset.json, and assets/tilesets/cave_normal.png. Open any of them in
// the editor's Tileset Editor to change it; this script is only how they
// got here.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Offset, Rect;

import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_game_engine_editor/materials.dart';

import 'art/pixel_kit.dart';
import 'art/props.dart' show drawCrystals, drawMushroomPad;
import 'art/tile_ids.dart';
import 'art/tilesets.dart';

const _dir = 'assets/tilesets';
const _px = 32.0; // a tile, in image pixels

typedef _M = MeadowTiles;
typedef _C = CaveTiles;
typedef _R = RuinsTiles;

void main() {
  test('meadow', () async => _write('meadow', _meadow()));
  test('cave', () async => _write('cave', _cave(), normalMap: true));
  test('ruins', () async => _write('ruins', _ruins()));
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

void _bouncy(TilesetData ts, int id, double bounce) => ts.tileOrNew(id)
  ..collision = TileCollision(kind: 'bouncy', shapes: [_rect(0, 12, 32, 20)])
  ..properties.set('bounce', bounce, TilePropertyType.float);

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

Future<void> _write(String name, (Px, TilesetData) built, {bool normalMap = false}) async {
  final (art, ts) = built;
  final image = art.scaled(2);
  Directory(_dir).createSync(recursive: true);
  File('$_dir/$name.png').writeAsBytesSync(PngEncoder.encode(image));
  File('$_dir/$name.tileset.json').writeAsStringSync(
    '${const JsonEncoder.withIndent('  ').convert(ts.toJson())}\n',
  );
  if (normalMap) {
    final pixels = ImagePixels(image.width, image.height, image.toRgbaBytes());
    await NormalMaps.of(
      pixels,
      options: const NormalMapOptions(strength: 2.5, bevel: 3),
    ).writePng('$_dir/${name}_normal.png');
  }
  expect(ts.tileCount, columns * rows);
}

// ── Meadow ───────────────────────────────────────────────────────────────

(Px, TilesetData) _meadow() {
  final px = Px(tile * columns, tile * rows);
  final ts = _tileset('meadow');
  blobBlockInto(px, meadowLook);
  _terrain(ts, 'Meadow', 0xFF52A33F);

  slopeInto(px, MeadowTiles.slopeUp, 16, 0, meadowLook);
  slopeInto(px, MeadowTiles.slopeDown, 0, 16, meadowLook);
  slopeInto(px, MeadowTiles.gentleUpLow, 16, 8, meadowLook);
  slopeInto(px, MeadowTiles.gentleUpHigh, 8, 0, meadowLook);
  slopeInto(px, MeadowTiles.gentleDownHigh, 0, 8, meadowLook);
  slopeInto(px, MeadowTiles.gentleDownLow, 8, 16, meadowLook);
  _slope(ts, MeadowTiles.slopeUp, _up45);
  _slope(ts, MeadowTiles.slopeDown, _down45);
  _slope(ts, MeadowTiles.gentleUpLow, const [Offset(0, 32), Offset(32, 16), Offset(32, 32)]);
  _slope(ts, MeadowTiles.gentleUpHigh, const [Offset(0, 16), Offset(32, 0), Offset(32, 32), Offset(0, 32)]);
  _slope(ts, MeadowTiles.gentleDownHigh, const [Offset(0, 0), Offset(32, 16), Offset(32, 32), Offset(0, 32)]);
  _slope(ts, MeadowTiles.gentleDownLow, const [Offset(0, 16), Offset(32, 32), Offset(0, 32)]);

  for (final (id, kind) in [(_M.plankLeft, 0), (_M.plank, 1), (_M.plankRight, 2)]) {
    tileInto(px, id, (x, y) => ledge(x, y, kind, top: Pal.woodLight, face: Pal.wood, under: Pal.woodDark));
  }
  _oneWay(ts, [_M.plankLeft, _M.plank, _M.plankRight]);

  tileInto(px, _M.spikes, (x, y) => spikes(x, y));
  _hazard(ts, _M.spikes, _rect(2, 18, 28, 14));

  // A red spring: a pad on a coil.
  tileInto(px, _M.spring, (x, y) {
    if (y >= 6 && y <= 8 && x >= 1 && x <= 14) return y == 6 ? Pal.petalRed : mix(Pal.petalRed, Pal.ink, 0.35);
    if (y > 8 && y < 14 && x >= 4 && x <= 11) return (y + (x > 7 ? 1 : 0)).isEven ? Pal.metal : Pal.metalDark;
    if (y >= 14 && x >= 2 && x <= 13) return Pal.metalDark;
    return null;
  });
  _bouncy(ts, _M.spring, 1500);

  // Crumbling: ground with cracks.
  blobTileInto(px, _M.crumble, 0, meadowLook);
  for (final (x, y) in const [(3, 6), (4, 7), (5, 7), (6, 8), (11, 5), (10, 6), (10, 7), (9, 8), (7, 10), (8, 11), (4, 12), (12, 12)]) {
    px.set((_M.crumble % columns) * tile + x, (_M.crumble ~/ columns) * tile + y, Pal.ink);
  }
  _crumbling(ts, _M.crumble);

  for (final (f, id) in [(0, _M.water0), (1, _M.water1), (2, _M.water2)]) {
    tileInto(px, id, (x, y) => waterTop(x, y, f));
  }
  tileInto(px, _M.waterBody, waterBody);
  _water(ts, [_M.water0, _M.water1, _M.water2], _M.waterBody);

  // Decor.
  tileInto(px, _M.tuftA, (x, y) => tuft(x, y, 1));
  tileInto(px, _M.tuftB, (x, y) => tuft(x, y, 2, c1: Pal.grass, c2: Pal.grassDark));
  for (final (id, petal) in [(_M.flowersRed, Pal.petalRed), (_M.flowersYellow, Pal.petalYellow)]) {
    tileInto(px, id, (x, y) => tuft(x, y, 3, c1: Pal.grass, c2: Pal.grassDark));
    for (final (fx, fy) in const [(4, 8), (9, 6), (12, 9)]) {
      final ox = (id % columns) * tile, oy = (id ~/ columns) * tile;
      px.vline(ox + fx, oy + fy + 1, oy + 15, Pal.grassDark);
      px.set(ox + fx, oy + fy, Pal.petalYellow == petal ? Pal.petalWhite : Pal.petalYellow);
      px.set(ox + fx - 1, oy + fy, petal);
      px.set(ox + fx + 1, oy + fy, petal);
      px.set(ox + fx, oy + fy - 1, petal);
      px.set(ox + fx, oy + fy + 1, petal);
    }
  }
  tileInto(px, _M.rock, (x, y) {
    final nx = (x + 0.5 - 8) / 6.5, ny = (y + 0.5 - 13) / 4;
    if (nx * nx + ny * ny > 1 || y > 15) return null;
    return ny < -0.4 ? Pal.pebble : (nx > 0.3 ? Pal.pebbleDark : mix(Pal.pebble, Pal.pebbleDark, 0.5));
  });
  tileInto(px, _M.mushroom, (x, y) {
    if (y >= 10 && x >= 7 && x <= 8) return Pal.cream;
    final nx = (x + 0.5 - 8) / 5, ny = (y + 0.5 - 10) / 4;
    if (y < 10 && nx * nx + ny * ny <= 1) {
      return (x == 6 && y == 8) || (x == 10 && y == 7) ? Pal.white : Pal.petalRed;
    }
    return null;
  });
  tileInto(px, _M.fence, (x, y) {
    if ((x == 2 || x == 3 || x == 12 || x == 13) && y >= 4) return x.isEven ? Pal.wood : Pal.woodDark;
    if ((y == 7 || y == 8 || y == 12) && x >= 0) return y == 7 ? Pal.woodLight : Pal.wood;
    return null;
  });
  tileInto(px, _M.reeds, (x, y) => tuft(x, y, 7, c1: Pal.grassDark, c2: Pal.nearTree));
  tileInto(px, _M.backFill, (x, y) => noise(x, y, 77) < 0.15 ? Pal.dirtDeep : mix(Pal.dirtDark, Pal.dirtDeep, 0.5));

  // Outline the decor so it sits on the ground like the props.
  return (px, ts);
}

// ── Cave ─────────────────────────────────────────────────────────────────

(Px, TilesetData) _cave() {
  final px = Px(tile * columns, tile * rows);
  final ts = _tileset('cave');
  blobBlockInto(px, caveLook);
  _terrain(ts, 'Cave rock', 0xFF6A6488);

  slopeInto(px, _C.slopeUp, 16, 0, caveLook);
  slopeInto(px, _C.slopeDown, 0, 16, caveLook);
  _slope(ts, _C.slopeUp, _up45);
  _slope(ts, _C.slopeDown, _down45);

  for (final (id, kind) in [(_C.ledgeLeft, 0), (_C.ledge, 1), (_C.ledgeRight, 2)]) {
    tileInto(px, id, (x, y) => ledge(x, y, kind, top: Pal.rockRim, face: Pal.rockLight, under: Pal.rockDeep));
  }
  _oneWay(ts, [_C.ledgeLeft, _C.ledge, _C.ledgeRight]);

  tileInto(px, _C.spikes, (x, y) => spikes(x, y, light: Pal.crystalLight, dark: Pal.rockDark));
  _hazard(ts, _C.spikes, _rect(2, 18, 28, 14));
  tileInto(px, _C.stalactites, (x, y) => spikes(x, y, ceiling: true, light: Pal.rockLight, dark: Pal.rockDark));
  _hazard(ts, _C.stalactites, _rect(2, 0, 28, 14));

  blobTileInto(px, _C.crumble, 0, caveLook);
  for (final (x, y) in const [(3, 5), (4, 6), (5, 6), (6, 7), (11, 4), (10, 5), (9, 7), (7, 10), (8, 11), (12, 12)]) {
    px.set((_C.crumble % columns) * tile + x, (_C.crumble ~/ columns) * tile + y, Pal.ink);
  }
  _crumbling(ts, _C.crumble);

  // A small bounce mushroom, squeezed into one tile.
  final shroom = Px(16, 10);
  shroom.paste(Px.of(drawMushroomPad().buffer), -2, -2);
  artInto(px, _C.bounceShroom, shroom);
  _bouncy(ts, _C.bounceShroom, 1650);

  for (final (f, id) in [(0, _C.water0), (1, _C.water1), (2, _C.water2)]) {
    tileInto(px, id, (x, y) => waterTop(x, y, f));
  }
  tileInto(px, _C.waterBody, waterBody);
  _water(ts, [_C.water0, _C.water1, _C.water2], _C.waterBody);

  final blue = drawCrystals(), pink = drawCrystals(pink: true);
  final smallBlue = Px(16, 16)..paste(blue, 1, -6);
  artInto(px, _C.crystalBlue, smallBlue);
  artInto(px, _C.crystalPink, Px(16, 16)..paste(pink, 2, 0));
  tileInto(px, _C.stalagmite, (x, y) {
    final half = (y - 2) * 5 / 14;
    if ((x + 0.5 - 8).abs() > half) return null;
    return x < 8 ? Pal.rockLight : Pal.rockDark;
  });
  tileInto(px, _C.mossHang, (x, y) {
    final len = (noise(x, 0, 31) * 12).floor();
    if (x % 2 == 1 || y > len) return null;
    return y == len ? Pal.glowSpot : Pal.slimeDark;
  });
  tileInto(px, _C.glowMoss, (x, y) {
    if (y < 12) return null;
    final n = noise(x, y, 33);
    return n < 0.45 ? (n < 0.12 ? Pal.glowSpot : Pal.slimeDark) : null;
  });
  tileInto(px, _C.pebbles, (x, y) {
    for (final (cx, cy, r) in const [(4.0, 14.0, 2.0), (9.0, 14.5, 1.6), (12.5, 14.0, 2.2)]) {
      final dx = x + 0.5 - cx, dy = y + 0.5 - cy;
      if (dx * dx + dy * dy <= r * r) return dy < 0 ? Pal.rockRim : Pal.rockLight;
    }
    return null;
  });
  tileInto(px, _C.shrooms, (x, y) {
    for (final (cx, h) in const [(4, 6), (10, 9), (13, 5)]) {
      if (x == cx && y > 16 - h) return Pal.glowStem;
      if ((x - cx).abs() <= 2 && y == 16 - h) return Pal.glowSpot;
      if ((x - cx).abs() <= 1 && y == 15 - h) return Pal.glowSpot;
    }
    return null;
  });
  tileInto(px, _C.backFill, (x, y) => noise(x, y, 55) < 0.2 ? Pal.rockDeep : mix(Pal.rockDark, Pal.rockDeep, 0.55));
  return (px, ts);
}

// ── Ruins ────────────────────────────────────────────────────────────────

/// A stair tile: steps four pixels high from [y0] at the left to [y1].
void _stairs(Px px, int id, double y0, double y1) {
  final ox = (id % columns) * tile, oy = (id ~/ columns) * tile;
  for (var x = 0; x < tile; x++) {
    final step = (x ~/ 4) * 4 + 2;
    final surface = ((y0 + (y1 - y0) * step / tile) / 4).round() * 4.0;
    for (var y = 0; y < tile; y++) {
      if (y < surface) continue;
      final depth = (y - surface).round();
      px.set(ox + x, oy + y, ruinsLook(x, y, depth == 0 ? 0 : depth + 3, null, null, null, id));
    }
  }
}

(Px, TilesetData) _ruins() {
  final px = Px(tile * columns, tile * rows);
  final ts = _tileset('ruins');
  blobBlockInto(px, ruinsLook);
  _terrain(ts, 'Ruins', 0xFF9C917C);

  _stairs(px, _R.stairsUp, 16, 0);
  _stairs(px, _R.stairsDown, 0, 16);
  _slope(ts, _R.stairsUp, _up45);
  _slope(ts, _R.stairsDown, _down45);

  for (final (id, kind) in [(_R.slabLeft, 0), (_R.slab, 1), (_R.slabRight, 2)]) {
    tileInto(px, id, (x, y) => ledge(x, y, kind, top: Pal.moss, face: Pal.stone, under: Pal.stoneDeep));
  }
  _oneWay(ts, [_R.slabLeft, _R.slab, _R.slabRight]);

  tileInto(px, _R.spikes, (x, y) => spikes(x, y, light: Pal.stoneHi, dark: Pal.stoneDeep));
  _hazard(ts, _R.spikes, _rect(2, 18, 28, 14));

  // A rune pad: a stone with a glowing sign.
  tileInto(px, _R.runeSpring, (x, y) {
    if (y < 8) return null;
    if (y == 8) return Pal.stoneHi;
    if (y == 15) return Pal.stoneDeep;
    if ((x == 7 || x == 8) && y >= 10 && y <= 13) return Pal.rune;
    if ((y == 11) && x >= 5 && x <= 10) return Pal.rune;
    return Pal.stone;
  });
  _bouncy(ts, _R.runeSpring, 1550);

  blobTileInto(px, _R.crumble, 0, ruinsLook);
  for (final (x, y) in const [(2, 5), (3, 6), (4, 6), (12, 4), (11, 5), (11, 6), (6, 9), (7, 10), (13, 11)]) {
    px.set((_R.crumble % columns) * tile + x, (_R.crumble ~/ columns) * tile + y, Pal.ink);
  }
  _crumbling(ts, _R.crumble);

  for (final (id, seed) in [(_R.vineA, 41), (_R.vineB, 42)]) {
    tileInto(px, id, (x, y) {
      final len = (noise(x, 0, seed) * 16).floor();
      if (x % 3 != 1 || y > len) return null;
      return noise(x, y, seed) < 0.25 ? Pal.grassLight : Pal.mossDark;
    });
  }
  tileInto(px, _R.mossTuft, (x, y) => tuft(x, y, 44, c1: Pal.moss, c2: Pal.mossDark));
  tileInto(px, _R.rubble, (x, y) {
    for (final (cx, cy, w, h) in const [(2, 12, 5, 4), (7, 13, 6, 3), (10, 10, 4, 3)]) {
      if (x >= cx && x < cx + w && y >= cy && y < cy + h) {
        return y == cy ? Pal.stoneHi : (x == cx + w - 1 ? Pal.stoneDark : Pal.stone);
      }
    }
    return null;
  });
  tileInto(px, _R.backFill, (x, y) {
    final c = ruinsLook(x, y, null, null, null, null, 99);
    return mix(c, Pal.rockDeep, 0.45);
  });
  // A wall torch: a bracket and a flame.
  tileInto(px, _R.torch, (x, y) {
    if (x >= 7 && x <= 8 && y >= 7 && y <= 12) return Pal.woodDark;
    if (y == 12 && x >= 6 && x <= 9) return Pal.metalDark;
    if (y >= 2 && y <= 6 && (x - 7.5).abs() <= (y - 1) / 2.5) return y < 4 ? Pal.flameHi : Pal.flame;
    return null;
  });
  return (px, ts);
}
