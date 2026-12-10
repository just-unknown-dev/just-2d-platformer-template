// Tidewrack Cove's ground, cell by cell — as terrain_2d.dart does for the
// first level: solid terrain drawn with each zone's blob tiles, slopes,
// pier planks, urchins, sea water, decor and back walls, turned into the
// Level Map's layers. The shore, the docks and the cliff are the shore
// tileset; the tide caves are the first level's cave tileset.

import 'package:just_game_engine/just_game_engine.dart';

import '../art/cove_tiles.dart';
import '../art/tile_ids.dart';
import '../art/tilesets.dart' show blobTile;

typedef Cell = (int, int);

enum CoveZone { shore, cave }

/// Where the tide caves begin and end, in cells.
const coveCaveStart = 124, coveCaveEnd = 176;

CoveZone coveZoneOf(int x) => x >= coveCaveStart && x < coveCaveEnd ? CoveZone.cave : CoveZone.shore;

const coveTilesetPaths = [
  'assets/tilesets/shore.tileset.json',
  'assets/tilesets/cave.tileset.json',
];

int coveSlotOf(CoveZone z) => z == CoveZone.shore ? 0 : 1;

class CoveTerrain {
  final solid = <Cell>{};
  final slopes = <Cell, int>{};
  final specials = <Cell, (int, int)>{};
  final water = <Cell, (int, int)>{};
  final decor = <Cell, (int, int)>{};
  final back = <Cell, (int, int)>{};

  static const bottom = 12;

  void fill(int x0, int x1, int top, [int to = bottom]) {
    for (var x = x0; x <= x1; x++) {
      for (var y = top; y <= to; y++) {
        solid.add((x, y));
      }
    }
  }

  void carve(int x0, int x1, int y0, int y1) {
    for (var x = x0; x <= x1; x++) {
      for (var y = y0; y <= y1; y++) {
        solid.remove((x, y));
        slopes.remove((x, y));
      }
    }
  }

  /// A slope tile at ([x], [y]), the ground under it filled.
  void slope(int x, int y, int tile) {
    solid.remove((x, y));
    slopes[(x, y)] = tile;
    fill(x, x, y + 1);
  }

  void special(int x, int y, int tile, {CoveZone? zone}) => specials[(x, y)] = (coveSlotOf(zone ?? coveZoneOf(x)), tile);

  /// A one-way pier (shore) or ledge (cave) from [x0] to [x1] on row [y].
  void ledge(int x0, int x1, int y) {
    for (var x = x0; x <= x1; x++) {
      final (left, mid, right) = coveZoneOf(x) == CoveZone.shore
          ? (ShoreTiles.pierLeft, ShoreTiles.pier, ShoreTiles.pierRight)
          : (CaveTiles.ledgeLeft, CaveTiles.ledge, CaveTiles.ledgeRight);
      special(x, y, x == x0 ? left : (x == x1 ? right : mid));
    }
  }

  /// Urchins (shore) or spikes (cave) along row [y].
  void spikes(int x0, int x1, int y) {
    for (var x = x0; x <= x1; x++) {
      special(x, y, coveZoneOf(x) == CoveZone.shore ? ShoreTiles.urchins : CaveTiles.spikes);
    }
  }

  void crumble(int x0, int x1, int y) {
    for (var x = x0; x <= x1; x++) {
      solid.remove((x, y));
      special(x, y, coveZoneOf(x) == CoveZone.shore ? ShoreTiles.crumble : CaveTiles.crumble);
    }
  }

  /// Water from [x0] to [x1]: a surface on row [y], the body below to [deep].
  void pool(int x0, int x1, int y, int deep) {
    for (var x = x0; x <= x1; x++) {
      final cave = coveZoneOf(x) == CoveZone.cave;
      final slot = coveSlotOf(coveZoneOf(x));
      water[(x, y)] = (slot, cave ? CaveTiles.water0 : ShoreTiles.water0);
      for (var yy = y + 1; yy <= deep; yy++) {
        water[(x, yy)] = (slot, cave ? CaveTiles.waterBody : ShoreTiles.waterBody);
      }
    }
  }

  void deco(int x, int y, int tile, {CoveZone? zone}) => decor[(x, y)] = (coveSlotOf(zone ?? coveZoneOf(x)), tile);

  void wall(int x0, int x1, int y0, int y1) {
    for (var x = x0; x <= x1; x++) {
      for (var y = y0; y <= y1; y++) {
        final z = coveZoneOf(x);
        back[(x, y)] = (coveSlotOf(z), z == CoveZone.cave ? CaveTiles.backFill : ShoreTiles.backFill);
      }
    }
  }

  /// The top of the ground in column [x] at or below row [from].
  int surface(int x, {int from = -60}) {
    for (var y = from; y <= bottom; y++) {
      if (solid.contains((x, y)) || slopes.containsKey((x, y))) return y;
    }
    return bottom;
  }

  bool _ground(int x, int y) => solid.contains((x, y)) || slopes.containsKey((x, y));

  int maskOf(int x, int y) {
    var m = 0;
    if (_ground(x, y - 1)) m |= 1;
    if (_ground(x + 1, y - 1)) m |= 2;
    if (_ground(x + 1, y)) m |= 4;
    if (_ground(x + 1, y + 1)) m |= 8;
    if (_ground(x, y + 1)) m |= 16;
    if (_ground(x - 1, y + 1)) m |= 32;
    if (_ground(x - 1, y)) m |= 64;
    if (_ground(x - 1, y - 1)) m |= 128;
    return m;
  }

  /// The Level Map.
  LevelMapData build() {
    final map = LevelMapData();
    for (final t in coveTilesetPaths) {
      map.addTileset(t);
    }
    final backLayer = map.addLayer(name: 'Back')
      ..sortLayerId = 'background'
      ..sortLayer = LevelLayers.backgroundNear
      ..tint = 0xFF8A8AA8;
    final ground = map.addLayer(name: 'Ground')
      ..collides = true
      ..sortLayerId = 'main'
      ..sortLayer = LevelLayers.main;
    final cave = map.addLayer(name: 'Cave Ground')
      ..collides = true
      ..sortLayerId = 'main'
      ..sortLayer = LevelLayers.main
      ..material = 'assets/materials/cave_rock.material2d.json'
      ..castShadows = true
      ..shadowDepth = 14;
    final decorLayer = map.addLayer(name: 'Decor')
      ..sortLayerId = 'main'
      ..sortLayer = LevelLayers.main
      ..zOrder = -2;
    final waterLayer = map.addLayer(name: 'Water')
      ..collides = true
      ..sortLayerId = 'foreground'
      ..sortLayer = LevelLayers.foreground
      ..opacity = 0.85
      ..material = 'assets/materials/river.material2d.json';
    void put(MapLayerData layer, Cell c, int slot, int tile) => layer.cells.setCell(c.$1, c.$2, TileCell.make(slot, tile));
    MapLayerData groundOf(int x) => coveZoneOf(x) == CoveZone.cave ? cave : ground;
    for (final c in solid) {
      put(groundOf(c.$1), c, coveSlotOf(coveZoneOf(c.$1)), blobTile(maskOf(c.$1, c.$2)));
    }
    slopes.forEach((c, tile) => put(groundOf(c.$1), c, coveSlotOf(coveZoneOf(c.$1)), tile));
    specials.forEach((c, t) => put(groundOf(c.$1), c, t.$1, t.$2));
    water.forEach((c, t) => put(waterLayer, c, t.$1, t.$2));
    decor.forEach((c, t) => put(decorLayer, c, t.$1, t.$2));
    back.forEach((c, t) => put(backLayer, c, t.$1, t.$2));
    return map;
  }
}
