// The cove's onlookers on 2-D skeletons, facing right:
//
// - the lighthouse keeper: an old soul in a yellow oilskin with a lantern
//   on a bone of its own. Its flame is a flip-book; in the level a light
//   rides the lantern bone in a socket, and a look-at turns the keeper's
//   head and shoulders toward Pip;
// - the gull: perched, bobbing its head, flicking its tail — and, through
//   a look-at in the level, watching Pip go by.
//
// Roots are the feet: an entity is placed where they stand.

import 'package:just_game_engine/just_game_engine.dart';

import '../pixel_kit.dart';
import '../rig_kit.dart';

// ── Keeper ───────────────────────────────────────────────────────────────

const _coat = 0xFFF2C230, _coatLight = 0xFFFFE07A, _coatDark = 0xFFC08A1E;
const _skin = 0xFFF0C8A0, _skinDark = 0xFFCC9A78;

const keeperBones = [
  Bone2D(name: 'root'),
  Bone2D(name: 'hips', parent: 'root', y: -12),
  Bone2D(name: 'torso', parent: 'hips', rotation: -90, length: 14),
  // The head bone points the way the face looks (right): a look-at aims
  // it at Pip.
  Bone2D(name: 'head', parent: 'torso', x: 14, rotation: 90, length: 6),
  // The torso's +y is the way it faces: right.
  Bone2D(name: 'armL', parent: 'torso', x: 11, y: -3, rotation: 185, length: 12),
  Bone2D(name: 'armR', parent: 'torso', x: 11, y: 4, rotation: 165, length: 7),
  Bone2D(name: 'foreArmR', parent: 'armR', x: 7, rotation: -75, length: 6),
  Bone2D(name: 'lamp', parent: 'foreArmR', x: 6, rotation: 90, length: 9),
];

Px _boots() => drawn(14, 6, (x, y) {
  if (y == 0 || y == 5 || x == 0 || x == 13) return null;
  if (x == 6 || x == 7) return null;
  return y == 1 ? Pal.inkSoft : Pal.paw;
});

Px _coatPart() => drawn(20, 24, (x, y) {
  // An oilskin flaring toward its hem.
  final half = 6.5 + y * 0.12;
  final dx = x + 0.5 - 10;
  if (dx.abs() > half || y == 0 || y == 23) return null;
  if (x == 12 && y % 5 == 3) return Pal.inkSoft; // buttons
  if (dx < -half + 1.5) return _coatLight;
  if (dx > half - 2) return _coatDark;
  return _coat;
});

Px _head() => drawn(16, 16, (x, y) {
  // Sou'wester: a hat with a long brim behind.
  if (y <= 4 && x >= 3 && x <= 12) return y == 1 ? _coatLight : _coat;
  if (y == 5 && x >= 1 && x <= 14) return _coatDark;
  if (y < 5 || y > 14) return null;
  // Face and a great white beard below it.
  final nx = (x + 0.5 - 8.5) / 5.5, ny = (y + 0.5 - 10) / 5;
  if (nx * nx + ny * ny > 1) return null;
  if (x == 11 && y == 8) return Pal.ink; // eye
  if (x >= 13 && y >= 9 && y <= 10) return _skinDark; // nose
  if (y >= 11 || (y >= 10 && x < 7)) return y == 14 ? Pal.creamShade : Pal.petalWhite;
  return x < 6 ? _skinDark : _skin;
});

Px _sleeve(int w) => drawn(w, 6, (x, y) {
  if (x == 0 || y == 0 || x == w - 1 || y == 5) return null;
  if (x >= w - 3) return _skin; // a hand
  return y == 1 ? _coatLight : (y == 4 ? _coatDark : _coat);
});

Px _keeperLantern() => drawn(10, 13, (x, y) {
  if (x == 0 || x == 9 || y == 0 || y == 12) return null;
  if (y <= 2) return (x >= 3 && x <= 6) ? Pal.metalDark : null; // the ring
  if (y == 3 || y == 11) return Pal.metalDark;
  if (x == 1 || x == 8) return Pal.metalDark;
  return Pal.lanternGlass;
});

/// A flame frame [f] of three, for the lantern's flip-book.
Px _flame(int f) => drawn(5, 7, (x, y) {
  final sway = [0, 1, -1][f] * (y < 3 ? 1 : 0);
  final dx = x + 0.5 - 2.5 - sway * 0.5;
  final half = y < 2 ? 0.6 : (y < 5 ? 1.4 : 1.0);
  if (dx.abs() > half || y == 6) return null;
  return y < 3 ? Pal.flameHi : (y < 5 ? Pal.flame : Pal.flameDark);
}, outline: false);

List<RigPart> _keeperParts(SetupPose setup) {
  final hand = setup.toSkeleton('lamp', 0, 0);
  final lantern = setup.toSkeleton('lamp', 7, 0);
  return [
    RigPart('sleeve_back', 'armL', _sleeve(13), slot: 'armL'),
    RigPart('boots', 'hips', _boots(), at: const (0, -3)),
    RigPart('coat', 'torso', _coatPart(), at: const (0, -14)),
    RigPart('head', 'head', _head(), at: const (1, -32)),
    RigPart('sleeve', 'armR', _sleeve(8), slot: 'armR'),
    RigPart('hand', 'foreArmR', _sleeve(8), slot: 'foreArmR'),
    RigPart('lantern', 'lamp', _keeperLantern(), at: (hand.$1, lantern.$2)),
  ];
}

Map<String, Px> keeperAtlasParts() {
  final setup = SetupPose(keeperBones);
  return {
    for (final p in _keeperParts(setup)) p.name: p.art,
    for (var f = 0; f < 3; f++) 'flame_$f': _flame(f),
  };
}

Skeleton2DFile keeperSkeleton(String atlasPath) {
  final setup = SetupPose(keeperBones);
  final parts = _keeperParts(setup);
  final flameAt = setup.toSkeleton('lamp', 7.5, 0);
  final flame = setup.region(RigPart('flame_0', 'lamp', _flame(0), at: (flameAt.$1, flameAt.$2)));
  return Skeleton2DFile(
    atlas: atlasPath,
    bones: keeperBones,
    slots: [
      for (final p in parts) Slot2D(name: p.slotName, bone: p.bone, attachment: p.slotName),
      const Slot2D(name: 'flame', bone: 'lamp', attachment: 'flame'),
    ],
    skins: [
      Skin2D(
        name: 'default',
        attachments: {
          for (final p in parts) p.slotName: {p.slotName: setup.region(p)},
          // A flip-book: three flames in turn.
          'flame': {
            'flame': Attachment2D(
              image: 'flame_0',
              x: flame.x,
              y: flame.y,
              rotation: flame.rotation,
              sequence: const ['flame_0', 'flame_1', 'flame_2'],
              fps: 8,
            ),
          },
        },
      ),
    ],
    clips: {
      // Breathing, the lantern swinging a little.
      'idle': Clip2D(
        name: 'idle',
        duration: 2.8,
        bones: {
          'torso': {'scaleX': keys([(0, 1), (1.4, 1.035), (2.8, 1)])},
          'head': {'rotate': wave(2, 2.8, phase: 0.1)},
          'armR': {'rotate': wave(3, 2.8)},
          'lamp': {'rotate': wave(9, 2.8, phase: 0.2)},
          'armL': {'rotate': wave(2, 2.8, phase: 0.5)},
        },
      ),
    },
  );
}

// ── Gull ─────────────────────────────────────────────────────────────────

const gullBones = [
  Bone2D(name: 'root'),
  Bone2D(name: 'body', parent: 'root', y: -6),
  Bone2D(name: 'neck', parent: 'body', x: 3, y: -2, rotation: -70, length: 3),
  Bone2D(name: 'head', parent: 'neck', x: 3, rotation: 70, length: 5),
  Bone2D(name: 'tail', parent: 'body', x: -5, y: -1, rotation: 170, length: 5),
  Bone2D(name: 'wing', parent: 'body', x: 2, y: -2, rotation: 172, length: 7),
];

Px _gullBody() => drawn(15, 9, (x, y) {
  final nx = (x + 0.5 - 7.5) / 6.5, ny = (y + 0.5 - 4.5) / 3.5;
  if (nx * nx + ny * ny > 1) return null;
  return ny > 0.3 ? Pal.cloudShade : Pal.white;
});

Px _gullHead() => drawn(11, 8, (x, y) {
  // A white head and a yellow beak to the right.
  if (x >= 7 && y >= 3 && y <= 4 && x <= 9) return y == 3 ? Pal.gold : Pal.goldShade;
  if (x == 9 && y == 4) return Pal.petalRed;
  final nx = (x + 0.5 - 4.5) / 3.5, ny = (y + 0.5 - 4) / 3;
  if (nx * nx + ny * ny > 1) return null;
  if (x == 5 && y == 3) return Pal.ink;
  return Pal.white;
});

Px _gullWing() => drawn(9, 5, (x, y) {
  if (x == 0 || y == 0 || x == 8 || y == 4) return null;
  if (y == 3 && x < 3) return null; // tapering into the body
  if (x >= 6) return Pal.inkSoft; // black tips
  return y == 1 ? Pal.cloudShade : (y == 3 ? Pal.metalDark : Pal.metal);
});

Px _gullTail() => drawn(7, 5, (x, y) {
  if (x == 0 || y == 0 || x == 6 || y == 4) return null;
  return x >= 4 ? Pal.inkSoft : Pal.cloudShade;
});

Px _gullLegs() => drawn(6, 5, (x, y) {
  if (y == 0 || y == 4 || x == 0 || x == 5) return null;
  return (x == 2 || x == 3 || y == 3) ? Pal.goldShade : null;
}, outline: false);

List<RigPart> _gullParts() => [
  RigPart('gull_legs', 'body', _gullLegs(), at: const (0, -2)),
  RigPart('gull_tail', 'tail', _gullTail(), inset: 0),
  RigPart('gull_body', 'body', _gullBody(), at: const (0, -6)),
  RigPart('gull_wing', 'wing', _gullWing(), inset: 1),
  RigPart('gull_head', 'head', _gullHead(), at: const (5, -13)),
];

Map<String, Px> gullAtlasParts() => {for (final p in _gullParts()) p.name: p.art};

Skeleton2DFile gullSkeleton(String atlasPath) {
  final setup = SetupPose(gullBones);
  final parts = _gullParts();
  return Skeleton2DFile(
    atlas: atlasPath,
    bones: gullBones,
    slots: [for (final p in parts) Slot2D(name: p.slotName, bone: p.bone, attachment: p.slotName)],
    skins: [
      Skin2D(name: 'default', attachments: {for (final p in parts) p.slotName: {p.slotName: setup.region(p)}}),
    ],
    clips: {
      'idle': Clip2D(
        name: 'idle',
        duration: 2.2,
        bones: {
          'head': {'rotate': keys([(0, 0), (0.25, -12), (0.45, 0), (1.3, 0), (1.45, 8), (1.6, 0), (2.2, 0)])},
          'tail': {'rotate': keys([(0, 0), (0.8, 0), (0.9, 14), (1.05, 0), (2.2, 0)])},
          'wing': {'rotate': keys([(0, 0), (1.7, 0), (1.8, -10), (1.95, 0), (2.2, 0)])},
          'body': {'y': keys([(0, 0), (1.1, 0.4), (2.2, 0)])},
        },
      ),
    },
  );
}
