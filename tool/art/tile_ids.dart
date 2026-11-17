// Where each special tile sits in the three 2D tilesets (11 across): the
// level generator and the tileset tool both read these.

import 'tilesets.dart' show tileAt;

/// The meadow tileset's special tiles.
abstract final class MeadowTiles {
  static final slopeUp = tileAt(7, 0), slopeDown = tileAt(8, 0);
  static final gentleUpLow = tileAt(9, 0), gentleUpHigh = tileAt(10, 0);
  static final gentleDownHigh = tileAt(7, 1), gentleDownLow = tileAt(8, 1);
  static final plankLeft = tileAt(9, 1), plank = tileAt(10, 1);
  static final plankRight = tileAt(7, 2), spikes = tileAt(8, 2);
  static final spring = tileAt(9, 2), crumble = tileAt(10, 2);
  static final water0 = tileAt(7, 3), water1 = tileAt(8, 3);
  static final water2 = tileAt(9, 3), waterBody = tileAt(10, 3);
  static final tuftA = tileAt(7, 4), tuftB = tileAt(8, 4);
  static final flowersRed = tileAt(9, 4), flowersYellow = tileAt(10, 4);
  static final rock = tileAt(7, 5), mushroom = tileAt(8, 5);
  static final fence = tileAt(9, 5), reeds = tileAt(10, 5);
  static final backFill = tileAt(7, 6);
}

/// The cave tileset's special tiles.
abstract final class CaveTiles {
  static final slopeUp = tileAt(7, 0), slopeDown = tileAt(8, 0);
  static final ledgeLeft = tileAt(9, 0), ledge = tileAt(10, 0);
  static final ledgeRight = tileAt(7, 1), spikes = tileAt(8, 1);
  static final stalactites = tileAt(9, 1), crumble = tileAt(10, 1);
  static final bounceShroom = tileAt(7, 2), water0 = tileAt(8, 2);
  static final water1 = tileAt(9, 2), water2 = tileAt(10, 2);
  static final waterBody = tileAt(7, 3), crystalBlue = tileAt(8, 3);
  static final crystalPink = tileAt(9, 3), stalagmite = tileAt(10, 3);
  static final mossHang = tileAt(7, 4), glowMoss = tileAt(8, 4);
  static final pebbles = tileAt(9, 4), shrooms = tileAt(10, 4);
  static final backFill = tileAt(7, 5);
}

/// The ruins tileset's special tiles.
abstract final class RuinsTiles {
  static final stairsUp = tileAt(7, 0), stairsDown = tileAt(8, 0);
  static final slabLeft = tileAt(9, 0), slab = tileAt(10, 0);
  static final slabRight = tileAt(7, 1), spikes = tileAt(8, 1);
  static final runeSpring = tileAt(9, 1), crumble = tileAt(10, 1);
  static final vineA = tileAt(7, 2), vineB = tileAt(8, 2);
  static final mossTuft = tileAt(9, 2), rubble = tileAt(10, 2);
  static final backFill = tileAt(7, 3), torch = tileAt(8, 3);
}
