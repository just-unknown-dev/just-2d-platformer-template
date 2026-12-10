// Tidewrack Cove, the 2D level's seaside: its colours, the shore's ground
// (a sand lip over layered sandstone) and where the shore tileset's special
// tiles sit (11 across, as the other sets).

import 'pixel_kit.dart';
import 'tilesets.dart' show tileAt;

/// The cove's colours (ARGB), beside the Mossfall [Pal].
abstract final class CovePal {
  // Sand.
  static const sandHi = 0xFFFFF1CC;
  static const sandLight = 0xFFF6DDA4;
  static const sand = 0xFFE7C385;
  static const sandShade = 0xFFCDA46C;
  static const wetSand = 0xFFA9845A;
  static const wetSandDark = 0xFF866445;

  // Sandstone strata.
  static const stoneHi = 0xFFE3AE7A;
  static const stoneLight = 0xFFCF9466;
  static const stone = 0xFFB57952;
  static const stoneBand = 0xFF9E6446;
  static const stoneDark = 0xFF7F4C3A;
  static const stoneDeep = 0xFF58332D;

  // Wet rock: the cove's back walls and boulders.
  static const wetRockHi = 0xFF8C7C8E;
  static const wetRockLight = 0xFF66596E;
  static const wetRock = 0xFF4A4056;
  static const wetRockDark = 0xFF352D40;
  static const wetRockDeep = 0xFF241E2D;

  // The sea.
  static const foam = 0xFFE9FFF7;
  static const seaHi = 0xFF9AE8DA;
  static const seaLight = 0xFF5FC8C2;
  static const sea = 0xFF2C9CA8;
  static const seaDeep = 0xFF1F7590;
  static const seaAbyss = 0xFF1A5476;
  static const seaFar = 0xFF8FB6C6;

  // The sunset.
  static const sunHi = 0xFFFFF4D0;
  static const sunGlow = 0xFFFFE0A0;
  static const glint = 0xFFFFC98A;
  static const peach = 0xFFF5A985;
  static const dusk = 0xFFC88AA6;

  // Distant headlands, in haze.
  static const hazeHi = 0xFFD6B4C8;
  static const hazeLight = 0xFFB6A2C8;
  static const haze = 0xFF9C8EBE;
  static const hazeShade = 0xFF8676AE;
  static const hazeDeep = 0xFF6F619A;

  // Dunes and their grass.
  static const duneHi = 0xFFFFE6B6;
  static const duneLight = 0xFFF0CC92;
  static const dune = 0xFFDDAF78;
  static const duneShade = 0xFFC08F62;
  static const duneDeep = 0xFFA27452;
  static const marramHi = 0xFFEDE6A4;
  static const marram = 0xFFBDBC6C;
  static const marramDark = 0xFF848F4E;
  static const marramDeep = 0xFF5E6C3E;

  // Sea life.
  static const urchinHi = 0xFFD4A0F0;
  static const urchinLight = 0xFFA66AD0;
  static const urchin = 0xFF7A40A4;
  static const urchinDark = 0xFF52286E;
  static const urchinSpine = 0xFF34184A;
  static const shellHi = 0xFFFFF2F2;
  static const shell = 0xFFFFBFCB;
  static const shellDark = 0xFFDB7F96;
  static const shellDeep = 0xFFA85670;
  static const starHi = 0xFFFFC08A;
  static const star = 0xFFF27C48;
  static const starDark = 0xFFBE4E30;
  static const seagrassHi = 0xFFB9E68E;
  static const seagrassLight = 0xFF72BC6C;
  static const seagrass = 0xFF3F8C60;
  static const seagrassDark = 0xFF2A6550;
  static const kelpLight = 0xFF9A9A4A;
  static const kelp = 0xFF6E7438;
  static const kelpDark = 0xFF4E5430;
  static const barnacleHi = 0xFFF0EAE0;
  static const barnacle = 0xFFCFC6B8;
  static const barnacleDark = 0xFF8C8279;

  // Weathered wood: the pier, the shack, driftwood.
  static const pierHi = 0xFFCFC0A8;
  static const pierLight = 0xFFB0A08A;
  static const pier = 0xFF8C7C6A;
  static const pierDark = 0xFF65584D;
  static const pierDeep = 0xFF463D37;
  static const driftHi = 0xFFEDE3D2;
  static const drift = 0xFFCBBBA3;
  static const driftDark = 0xFF94826C;

  // Paint: the lighthouse, the buoy, the boat.
  static const paintWhite = 0xFFF8F3EA;
  static const paintWhiteShade = 0xFFD6CCD4;
  static const paintWhiteDeep = 0xFFA99FB4;
  static const paintRedHi = 0xFFF2766A;
  static const paintRed = 0xFFD8433D;
  static const paintRedDark = 0xFF9C2A33;
  static const capDark = 0xFF3B3046;
  static const capLight = 0xFF5C4C66;
  static const boatBlue = 0xFF3F7EB8;
  static const boatBlueDark = 0xFF2C5A8C;
  static const boatBlueHi = 0xFF6FA8DA;
  static const cork = 0xFFE8A04C;
  static const corkDark = 0xFFB86E30;
  static const windowGlow = 0xFFFFD27A;
}

/// Sandstone strata: which band row [y] (0-15, with [x] wobbling it) of a
/// tile falls in. Repeats every 16 rows and columns, so tiles join.
int _stratum(int x, int y) {
  // A gentle wave along x, whole cycles per tile.
  const wobble = [0, 0, 1, 1, 1, 1, 0, 0, 0, 0, -1, -1, -1, -1, 0, 0];
  final yy = (y + wobble[x % 16]) % 16;
  const bands = [
    CovePal.stoneLight,
    CovePal.stone,
    CovePal.stone,
    CovePal.stoneBand,
    CovePal.stone,
    CovePal.stoneLight,
    CovePal.stoneHi,
    CovePal.stoneLight,
    CovePal.stone,
    CovePal.stoneBand,
    CovePal.stoneDark,
    CovePal.stoneBand,
    CovePal.stone,
    CovePal.stone,
    CovePal.stoneLight,
    CovePal.stone,
  ];
  return bands[yy];
}

/// The shore's ground: a pale sand lip, a darker wet-sand line under it,
/// then layered sandstone, darker at open sides and bottoms.
int shoreLook(int x, int y, int? top, int? side, int? bottom, int? corner, int seed) {
  final lip = 3 + (noise(x, 1, seed) * 1.8).floor();
  if (top != null && top <= lip + 1) {
    if (top == lip + 1) return CovePal.wetSandDark;
    if (top == lip) return CovePal.wetSand;
    if (top == 0) return noise(x, 0, seed) < 0.55 ? CovePal.sandHi : CovePal.sandLight;
    if (side == 0) return CovePal.sandShade;
    final n = noise(x, y, seed + 7);
    if (n < 0.06) return CovePal.sandShade;
    if (n > 0.97) return CovePal.shell;
    return top == 1 ? CovePal.sandLight : CovePal.sand;
  }
  if (side == 0 || bottom == 0 || corner == 0) return CovePal.stoneDeep;
  if (side == 1 || corner == 1) return CovePal.stoneDark;
  if (bottom != null && bottom <= 2) return CovePal.stoneDark;
  if (top != null && top == lip + 2) return CovePal.stoneDark;
  final n = noise(x, y, seed);
  if (n < 0.035) return CovePal.stoneDark;
  if (n > 0.975) return CovePal.stoneHi;
  final c = _stratum(x, y);
  if (side == 2 || corner == 2) return mix(c, CovePal.stoneDark, 0.5);
  return c;
}

/// Where each special tile sits in the shore tileset (11 across): the level
/// generator and the tileset tool both read these.
abstract final class ShoreTiles {
  static final slopeUp = tileAt(7, 0), slopeDown = tileAt(8, 0);
  static final gentleUpLow = tileAt(9, 0), gentleUpHigh = tileAt(10, 0);
  static final gentleDownHigh = tileAt(7, 1), gentleDownLow = tileAt(8, 1);
  static final pierLeft = tileAt(9, 1), pier = tileAt(10, 1);
  static final pierRight = tileAt(7, 2), urchins = tileAt(8, 2);
  static final crumble = tileAt(9, 2), water0 = tileAt(10, 2);
  static final water1 = tileAt(7, 3), water2 = tileAt(8, 3);
  static final waterBody = tileAt(9, 3), shellA = tileAt(10, 3);
  static final shellB = tileAt(7, 4), starfish = tileAt(8, 4);
  static final seagrassA = tileAt(9, 4), seagrassB = tileAt(10, 4);
  static final pebbles = tileAt(7, 5), driftwood = tileAt(8, 5);
  static final rock = tileAt(9, 5), backFill = tileAt(10, 5);

  /// Wall decor: barnacles on rock.
  static final barnacles = tileAt(7, 6);

  /// Seaweed hanging from a ceiling.
  static final weedHang = tileAt(8, 6);
}
