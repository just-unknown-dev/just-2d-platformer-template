// The docks' machinery on 2-D skeletons:
//
// - the crane: a mast, a boom and a jib. A two-bone IK (in the level)
//   bends boom and jib so the jib's end stays over the cargo platform
//   the crane carries across the water — the arm follows the platform,
//   not a clip;
// - the hanging lantern: a chain of links and a lantern, which spring
//   bones swing as whatever it hangs from moves.
//
// Roots: the crane's is the foot of its mast, on the dock; the lantern's
// is the hook it hangs from.

import 'package:just_game_engine/just_game_engine.dart';

import '../pixel_kit.dart';
import '../rig_kit.dart';

// ── Crane ────────────────────────────────────────────────────────────────

/// Mast height and arm lengths, skeleton pixels (twice that in the world).
const craneMast = 50.0, craneBoom = 70.0, craneJib = 66.0;

const craneBones = [
  Bone2D(name: 'root'),
  Bone2D(name: 'mast', parent: 'root', rotation: -90, length: craneMast),
  // Out to the right from the mast's top, then down to the hook.
  Bone2D(name: 'boom', parent: 'mast', x: craneMast, rotation: 80, length: craneBoom),
  Bone2D(name: 'jib', parent: 'boom', x: craneBoom, rotation: 40, length: craneJib),
];

/// A wooden beam lying along its bone, [w] long, [h] thick, banded with
/// iron every [band] pixels.
Px _beam(int w, int h, {int band = 14}) => drawn(w, h, (x, y) {
  if (x == 0 || y == 0 || x == w - 1 || y == h - 1) return null;
  if (x % band == 3 || x % band == 4) return y == 1 ? Pal.metal : Pal.metalDark;
  if (y == 1) return Pal.woodLight;
  if (y == h - 2) return Pal.woodDark;
  return noise(x ~/ 4, y, 5) > 0.8 ? Pal.woodDark : Pal.wood;
});

/// The mast: a post with a ladder up its face.
Px _mast() {
  const w = 56, h = 12;
  final px = _beam(w, h, band: 18);
  for (var x = 4; x < w - 3; x += 5) {
    px.vline(x, 3, h - 4, Pal.woodDeep);
  }
  return px;
}

/// A pulley: a wheel with spokes, upright.
Px _pulley() => drawn(11, 11, (x, y) {
  final dx = x + 0.5 - 5.5, dy = y + 0.5 - 5.5;
  final r = dx * dx + dy * dy;
  if (r > 20) return null;
  if (r <= 2) return Pal.metal;
  if (r > 12) return Pal.metalDark;
  return (dx.abs() < 0.8 || dy.abs() < 0.8) ? Pal.metalDark : Pal.woodLight;
});

/// The counterweight block hung on the mast.
Px _weight() => drawn(14, 12, (x, y) {
  if (x == 0 || y == 0 || x == 13 || y == 11) return null;
  if (y == 1) return Pal.stoneHi;
  if (x == 12 || y == 10) return Pal.stoneDark;
  return noise(x, y, 8) > 0.85 ? Pal.stoneLight : Pal.stone;
});

Map<String, Px> craneAtlasParts() => {
  'mast': _mast(),
  'boom': _beam(74, 9),
  'jib': _beam(70, 8),
  'pulley': _pulley(),
  'weight': _weight(),
};

Skeleton2DFile craneSkeleton(String atlasPath) {
  final setup = SetupPose(craneBones);
  final parts = craneAtlasParts();
  final mastTop = setup.toSkeleton('mast', craneMast, 0);
  final elbow = setup.toSkeleton('boom', craneBoom, 0);
  final tip = setup.toSkeleton('jib', craneJib, 0);
  return Skeleton2DFile(
    atlas: atlasPath,
    bones: craneBones,
    slots: const [
      Slot2D(name: 'weight', bone: 'mast', attachment: 'weight'),
      Slot2D(name: 'mast', bone: 'mast', attachment: 'mast'),
      Slot2D(name: 'jib', bone: 'jib', attachment: 'jib'),
      Slot2D(name: 'boom', bone: 'boom', attachment: 'boom'),
      Slot2D(name: 'pulley top', bone: 'boom', attachment: 'pulley'),
      Slot2D(name: 'pulley elbow', bone: 'jib', attachment: 'pulley'),
      Slot2D(name: 'pulley tip', bone: 'jib', attachment: 'pulley'),
    ],
    skins: [
      Skin2D(
        name: 'default',
        attachments: {
          'weight': {'weight': setup.region(RigPart('weight', 'mast', parts['weight']!, at: (-9, mastTop.$2 + 16)))},
          'mast': {'mast': setup.region(RigPart('mast', 'mast', parts['mast']!, inset: 2))},
          'jib': {'jib': setup.region(RigPart('jib', 'jib', parts['jib']!, inset: 2))},
          'boom': {'boom': setup.region(RigPart('boom', 'boom', parts['boom']!, inset: 2))},
          'pulley top': {'pulley': setup.region(RigPart('pulley', 'boom', parts['pulley']!, at: mastTop))},
          'pulley elbow': {'pulley': setup.region(RigPart('pulley', 'jib', parts['pulley']!, at: elbow))},
          'pulley tip': {'pulley': setup.region(RigPart('pulley', 'jib', parts['pulley']!, at: tip))},
        },
      ),
    ],
    clips: {
      // Nothing of its own: the IK moves it. A creak in the boom.
      'idle': Clip2D(
        name: 'idle',
        duration: 3,
        bones: {
          'mast': {'rotate': wave(0.4, 3)},
        },
      ),
    },
  );
}

// ── Hanging lantern ──────────────────────────────────────────────────────

const lanternLinks = 4;

final lanternBones = [
  const Bone2D(name: 'root'),
  const Bone2D(name: 'c1', parent: 'root', rotation: 90, length: 6),
  for (var i = 2; i <= lanternLinks; i++) Bone2D(name: 'c$i', parent: 'c${i - 1}', x: 6, length: 6),
  const Bone2D(name: 'lamp', parent: 'c$lanternLinks', x: 6, length: 10),
];

/// A chain link lying along its bone.
Px _link() => drawn(8, 5, (x, y) {
  final edge = x == 1 || x == 6 || y == 1 || y == 3;
  if (x == 0 || x == 7 || y == 0 || y == 4) return null;
  return edge ? (y == 1 ? Pal.metal : Pal.metalDark) : null;
}, outline: false);

/// The lantern lying along its bone (its top at the left), glass lit.
Px _lantern() => drawn(14, 11, (x, y) {
  if (x == 0 || y == 0 || x == 13 || y == 10) return null;
  // Cap (left), glass, base (right).
  if (x <= 3) return (y >= 3 && y <= 7) ? (x == 1 ? Pal.metal : Pal.metalDark) : null;
  if (x >= 11) return (y >= 2 && y <= 8) ? Pal.metalDark : null;
  if (y == 1 || y == 9) return Pal.metalDark;
  if (x == 7) return Pal.metalDark;
  return (y >= 4 && y <= 6) ? Pal.flameHi : Pal.lanternGlass;
});

Map<String, Px> lanternAtlasParts() => {'link': _link(), 'lantern': _lantern()};

Skeleton2DFile lanternSkeleton(String atlasPath) {
  final setup = SetupPose(lanternBones);
  final parts = lanternAtlasParts();
  return Skeleton2DFile(
    atlas: atlasPath,
    bones: lanternBones,
    slots: [
      for (var i = 1; i <= lanternLinks; i++) Slot2D(name: 'link$i', bone: 'c$i', attachment: 'link'),
      const Slot2D(name: 'lantern', bone: 'lamp', attachment: 'lantern'),
    ],
    skins: [
      Skin2D(
        name: 'default',
        attachments: {
          for (var i = 1; i <= lanternLinks; i++)
            'link$i': {'link': setup.region(RigPart('link', 'c$i', parts['link']!))},
          'lantern': {'lantern': setup.region(RigPart('lantern', 'lamp', parts['lantern']!, inset: 0))},
        },
      ),
    ],
  );
}
