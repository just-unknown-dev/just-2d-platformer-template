// Tidewrack Cove's sea life on 2-D skeletons, each part a bendable mesh:
//
// - the tidepool tentacle: eight bones up out of a pool, one strip bent
//   along them; a chain IK (in the level) curls it toward a player who
//   comes near, and its tip carries a hitbox;
// - kelp: a blade on five bones, swaying in a wave that runs up it;
// - the jellyfish: a bell that pulses and four trailing tentacles, each a
//   strip on three bones that spring bones (in the level) swing as it
//   bobs.
//
// Roots: the tentacle's and the kelp's are where they grow from; the
// jellyfish's is the middle of its bell.

import 'package:just_game_engine/just_game_engine.dart';

import '../pixel_kit.dart';
import '../rig_kit.dart';

// ── Tentacle ─────────────────────────────────────────────────────────────

const _tentacleSegments = 8;
const _tentacleBone = 7.0;

final tentacleBones = [
  const Bone2D(name: 'root'),
  const Bone2D(name: 't1', parent: 'root', rotation: -90, length: _tentacleBone),
  for (var i = 2; i <= _tentacleSegments; i++)
    Bone2D(name: 't$i', parent: 't${i - 1}', x: _tentacleBone, length: _tentacleBone),
];

/// The tentacle lying left (base) to right (tip): purple, a pale
/// underside with suckers on its +y side.
Px _tentacleArt() {
  const w = 60, h = 14;
  return drawn(w, h, (x, y) {
    final half = 6.0 - 4.6 * x / (w - 1);
    final dy = y + 0.5 - h / 2;
    if (dy.abs() > half || x == 0 || x == w - 1) return null;
    final t = (dy + half) / (2 * half); // 0 top … 1 underside
    if (t > 0.62) {
      // Suckers along the underside.
      final s = (x % 5 == 2) && t > 0.72;
      return s ? 0xFFFFE1F6 : 0xFFF2A9E6;
    }
    if (t < 0.22) return 0xFFE39BEF;
    return noise(x ~/ 3, y, 9) > 0.85 ? 0xFF7A3490 : 0xFFB45BC8;
  }, outline: false)
    ..outline(0xFF4E1C63);
}

Map<String, Px> tentacleAtlasParts() => {'tentacle': _tentacleArt()};

Skeleton2DFile tentacleSkeleton(String atlasPath) {
  final setup = SetupPose(tentacleBones);
  final chain = [for (var i = 1; i <= _tentacleSegments; i++) 't$i'];
  return Skeleton2DFile(
    atlas: atlasPath,
    bones: tentacleBones,
    slots: const [
      Slot2D(name: 'tentacle', bone: 't1', attachment: 'tentacle'),
      // Its tip stings: shown always.
      Slot2D(name: 'tip hitbox', bone: 't8', attachment: 'hit'),
    ],
    skins: [
      Skin2D(
        name: 'default',
        attachments: {
          'tentacle': {'tentacle': setup.strip('tentacle', _tentacleArt(), chain, segments: 20, inset: 2)},
          'tip hitbox': {'hit': setup.box(-6, 9, 6)},
        },
      ),
    ],
    clips: {
      // A slow S that travels up it.
      'sway': Clip2D(
        name: 'sway',
        duration: 2.4,
        bones: {
          for (var i = 1; i <= _tentacleSegments; i++)
            't$i': {'rotate': wave(4.0 + i * 1.2, 2.4, phase: -i * 0.09)},
        },
      ),
    },
  );
}

/// Sways; `reach` (0 far … 1 near a player, the game's `playerNear`
/// binding) is what its chain IK's weight reads.
AnimatorGraph tentacleAnimator(String skeletonPath) => AnimatorGraph(
  atlasPath: skeletonPath,
  entry: 'sway',
  parameters: const [AnimatorParameter(name: 'reach', binding: 'playerNear')],
  states: const [AnimatorState(name: 'sway', x: 300, y: 40)],
);

// ── Kelp ─────────────────────────────────────────────────────────────────

const _kelpSegments = 5;
const _kelpBone = 10.0;

final kelpBones = [
  const Bone2D(name: 'root'),
  const Bone2D(name: 'k1', parent: 'root', rotation: -90, length: _kelpBone),
  for (var i = 2; i <= _kelpSegments; i++)
    Bone2D(name: 'k$i', parent: 'k${i - 1}', x: _kelpBone, length: _kelpBone),
];

/// A kelp blade lying left (holdfast) to right (tip), with gas floats.
Px _kelpArt() {
  const w = 54, h = 10;
  return drawn(w, h, (x, y) {
    final half = 2.2 + 2.0 * (x / w) * (1 - x / w) * 4 * 0.6;
    final ripple = (x % 6 < 3 ? 0.5 : -0.5);
    final dy = y + 0.5 - h / 2 + ripple * (x / w);
    if (x == 0 || x == w - 1) return null;
    if (dy.abs() > half) {
      // Floats on alternate sides.
      for (final fx in const [14, 27, 40]) {
        final side = fx == 27 ? -1 : 1;
        final ddx = x + 0.5 - fx, ddy = y + 0.5 - (h / 2 + side * 3.2);
        if (ddx * ddx + ddy * ddy <= 2.2) return ddy * side < 0 ? 0xFFE7C866 : 0xFFC9A646;
      }
      return null;
    }
    if (dy < -half + 1) return 0xFFA3C24A;
    if (dy > half - 1) return 0xFF465E1E;
    return 0xFF6E8F2E;
  }, outline: false)
    ..outline(0xFF2B3A12);
}

Map<String, Px> kelpAtlasParts() => {'kelp': _kelpArt()};

Skeleton2DFile kelpSkeleton(String atlasPath) {
  final setup = SetupPose(kelpBones);
  return Skeleton2DFile(
    atlas: atlasPath,
    bones: kelpBones,
    slots: const [Slot2D(name: 'kelp', bone: 'k1', attachment: 'kelp')],
    skins: [
      Skin2D(
        name: 'default',
        attachments: {
          'kelp': {
            'kelp': setup.strip('kelp', _kelpArt(), [for (var i = 1; i <= _kelpSegments; i++) 'k$i'], segments: 18, inset: 2),
          },
        },
      ),
    ],
    clips: {
      'sway': Clip2D(
        name: 'sway',
        duration: 3.2,
        bones: {
          for (var i = 1; i <= _kelpSegments; i++)
            'k$i': {'rotate': wave(3.0 + i * 1.5, 3.2, phase: -i * 0.12)},
        },
      ),
    },
  );
}

// ── Jellyfish ────────────────────────────────────────────────────────────

const _jellyTentacles = ['A', 'B', 'C', 'D'];
const _jellyX = [-7.0, -2.5, 2.5, 7.0];

final jellyBones = [
  const Bone2D(name: 'root'),
  const Bone2D(name: 'bell', parent: 'root'),
  for (var i = 0; i < 4; i++) ...[
    Bone2D(name: 't${_jellyTentacles[i]}1', parent: 'bell', x: _jellyX[i], y: 4, rotation: 90, length: 5),
    Bone2D(name: 't${_jellyTentacles[i]}2', parent: 't${_jellyTentacles[i]}1', x: 5, length: 5),
    Bone2D(name: 't${_jellyTentacles[i]}3', parent: 't${_jellyTentacles[i]}2', x: 5, length: 5),
  ],
];

/// The bell: a glassy dome, lit spots, a frilled rim.
Px _bell() => drawn(26, 15, (x, y) {
  final nx = (x + 0.5 - 13) / 12, ny = (y + 0.5 - 10) / 9;
  if (y > 12) return (x % 3 == 1 && x > 1 && x < 24) ? 0xFFF7B6E6 : null;
  if (nx * nx + ny * ny > 1) return null;
  if (y == 12) return 0xFFF7B6E6;
  if ((x - 9) * (x - 9) + (y - 5) * (y - 5) <= 2) return 0xFFFFF2FB;
  if (noise(x ~/ 2, y ~/ 2, 21) > 0.86) return 0xFFFFE6F7;
  return withAlpha(ny < -0.3 ? 0xFFFFC2EC : 0xFFF08BD3, 0xD8);
}, outline: false)
  ..outline(0xFF9C3C86);

/// A tentacle lying left (bell) to right (end): a frilly ribbon.
Px _jellyTentacle(int seed) => drawn(16, 5, (x, y) {
  final half = 1.6 - x / 16;
  final dy = y + 0.5 - 2.5 + (x % 4 < 2 ? 0.4 : -0.4);
  if (dy.abs() > half + 0.3) return null;
  return noise(x, y, seed) > 0.7 ? 0xFFFFE6F7 : withAlpha(0xFFF08BD3, 0xC0);
}, outline: false);

Map<String, Px> jellyAtlasParts() => {
  'bell': _bell(),
  for (var i = 0; i < 4; i++) 'tentacle${_jellyTentacles[i]}': _jellyTentacle(i),
};

Skeleton2DFile jellySkeleton(String atlasPath) {
  final setup = SetupPose(jellyBones);
  return Skeleton2DFile(
    atlas: atlasPath,
    bones: jellyBones,
    slots: [
      for (final t in _jellyTentacles) Slot2D(name: 'tentacle$t', bone: 't${t}1', attachment: 'tentacle$t'),
      const Slot2D(name: 'bell', bone: 'bell', attachment: 'bell'),
    ],
    skins: [
      Skin2D(
        name: 'default',
        attachments: {
          for (var i = 0; i < 4; i++)
            'tentacle${_jellyTentacles[i]}': {
              'tentacle${_jellyTentacles[i]}': setup.strip(
                'tentacle${_jellyTentacles[i]}',
                _jellyTentacle(i),
                ['t${_jellyTentacles[i]}1', 't${_jellyTentacles[i]}2', 't${_jellyTentacles[i]}3'],
                segments: 6,
                inset: 1,
              ),
            },
          'bell': {'bell': setup.region(RigPart('bell', 'bell', _bell(), at: const (0, -2)))},
        },
      ),
    ],
    clips: {
      // The bell squeezes and lets go.
      'pulse': Clip2D(
        name: 'pulse',
        duration: 1.4,
        bones: {
          'bell': {
            'scaleX': keys([(0, 1), (0.5, 1.12), (1.4, 1)]),
            'scaleY': keys([(0, 1), (0.5, 0.86), (1.4, 1)]),
          },
          for (final t in _jellyTentacles)
            't${t}2': {'rotate': wave(10, 1.4, phase: t.codeUnitAt(0) * 0.13)},
        },
      ),
    },
  );
}
