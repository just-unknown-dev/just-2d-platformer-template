// The 2D level's ground, cell by cell: solid terrain (drawn with each
// zone's blob tiles), slopes, special tiles, water, decor and back walls —
// turned into the Level Map's layers.

import 'package:just_game_engine/just_game_engine.dart';

import '../art/tile_ids.dart';
import '../art/tilesets.dart' show blobTile;

/// A cell of the map.
typedef Cell = (int, int);

/// Which tileset a column's terrain is drawn from.
enum Zone { meadow, cave, ruins }

/// Where each zone begins, in cells.
const caveStart = 122, ruinsStart = 190, summitStart = 240;

Zone zoneOf(int x) => x < caveStart
    ? Zone.meadow
    : x < ruinsStart
    ? Zone.cave
    : x < summitStart
    ? Zone.ruins
    : Zone.meadow;

/// The tilesets, in slot order.
const tilesetPaths = [
  'assets/tilesets/meadow.tileset.json',
  'assets/tilesets/cave.tileset.json',
  'assets/tilesets/ruins.tileset.json',
];

int slotOf(Zone z) => switch (z) {
  Zone.meadow => 0,
  Zone.cave => 1,
  Zone.ruins => 2,
};

class Terrain {
  /// Solid ground, drawn with blob tiles.
  final solid = <Cell>{};

  /// Slope tiles: count as solid for their neighbours' edges.
  final slopes = <Cell, int>{};

  /// Other tiles on the ground layer: ledges, spikes, springs, crumbling
  /// ground — each (slot, tile).
  final specials = <Cell, (int, int)>{};

  /// Water, decor and back-wall tiles: (slot, tile).
  final water = <Cell, (int, int)>{};
  final decor = <Cell, (int, int)>{};
  final back = <Cell, (int, int)>{};

  /// The lowest row ground is filled down to.
  static const bottom = 11;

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

  void special(int x, int y, int tile, {Zone? zone}) =>
      specials[(x, y)] = (slotOf(zone ?? zoneOf(x)), tile);

  /// A one-way ledge from [x0] to [x1] on row [y].
  void ledge(int x0, int x1, int y) {
    for (var x = x0; x <= x1; x++) {
      final z = zoneOf(x);
      final (left, mid, right) = switch (z) {
        Zone.meadow => (MeadowTiles.plankLeft, MeadowTiles.plank, MeadowTiles.plankRight),
        Zone.cave => (CaveTiles.ledgeLeft, CaveTiles.ledge, CaveTiles.ledgeRight),
        Zone.ruins => (RuinsTiles.slabLeft, RuinsTiles.slab, RuinsTiles.slabRight),
      };
      special(x, y, x == x0 ? left : (x == x1 ? right : mid));
    }
  }

  void spikes(int x0, int x1, int y) {
    for (var x = x0; x <= x1; x++) {
      special(x, y, switch (zoneOf(x)) {
        Zone.meadow => MeadowTiles.spikes,
        Zone.cave => CaveTiles.spikes,
        Zone.ruins => RuinsTiles.spikes,
      });
    }
  }

  void crumble(int x0, int x1, int y) {
    for (var x = x0; x <= x1; x++) {
      solid.remove((x, y));
      special(x, y, switch (zoneOf(x)) {
        Zone.meadow => MeadowTiles.crumble,
        Zone.cave => CaveTiles.crumble,
        Zone.ruins => RuinsTiles.crumble,
      });
    }
  }

  /// Water from [x0] to [x1]: a surface on row [y], body below to [deep].
  void pool(int x0, int x1, int y, int deep) {
    for (var x = x0; x <= x1; x++) {
      final cave = zoneOf(x) == Zone.cave;
      final slot = slotOf(zoneOf(x));
      water[(x, y)] = (slot, cave ? CaveTiles.water0 : MeadowTiles.water0);
      for (var yy = y + 1; yy <= deep; yy++) {
        water[(x, yy)] = (slot, cave ? CaveTiles.waterBody : MeadowTiles.waterBody);
      }
    }
  }

  void deco(int x, int y, int tile, {Zone? zone}) =>
      decor[(x, y)] = (slotOf(zone ?? zoneOf(x)), tile);

  /// The top of the ground in column [x] at or below row [from]: the first
  /// solid (or slope) row.
  int surface(int x, {int from = -60}) {
    for (var y = from; y <= bottom; y++) {
      if (solid.contains((x, y)) || slopes.containsKey((x, y))) return y;
    }
    return bottom;
  }

  bool _ground(int x, int y) =>
      solid.contains((x, y)) || slopes.containsKey((x, y));

  /// The neighbour mask of solid cell ([x], [y]) for its blob tile.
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

  /// The Level Map: its layers, ids in [MapLayers].
  LevelMapData build() {
    final map = LevelMapData();
    for (final t in tilesetPaths) {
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

    void put(MapLayerData layer, Cell c, int slot, int tile) =>
        layer.cells.setCell(c.$1, c.$2, TileCell.make(slot, tile));

    for (final c in solid) {
      final z = zoneOf(c.$1);
      put(z == Zone.cave ? cave : ground, c, slotOf(z), blobTile(maskOf(c.$1, c.$2)));
    }
    slopes.forEach((c, tile) {
      final z = zoneOf(c.$1);
      put(z == Zone.cave ? cave : ground, c, slotOf(z), tile);
    });
    specials.forEach((c, t) {
      final z = zoneOf(c.$1);
      put(z == Zone.cave ? cave : ground, c, t.$1, t.$2);
    });
    water.forEach((c, t) => put(waterLayer, c, t.$1, t.$2));
    decor.forEach((c, t) => put(decorLayer, c, t.$1, t.$2));
    back.forEach((c, t) => put(backLayer, c, t.$1, t.$2));
    return map;
  }
}
