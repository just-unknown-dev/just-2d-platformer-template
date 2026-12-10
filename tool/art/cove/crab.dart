// The Rockclaw crab: Tidewrack Cove's enemy, on a 2-D skeleton seen from
// the front — a shell, eyes on stalks, two claws that snap, and four legs
// whose feet foot placement sets on the rocks.
//
// Two skins: `default` (red) and `blue`, which swaps the shell and claws.
// The claws carry hitboxes (box parts) that only the snip shows: the clip
// keys them on as the claws close, so the game hurts whoever is inside
// them then (SkeletonHitboxSystem). The root is the middle of the crab's
// 20 × 12 pixel (40 × 24 world) collider, so the feet reach 6 below it.

import 'package:just_game_engine/just_game_engine.dart';

import '../pixel_kit.dart';
import '../rig_kit.dart';

/// A crab's colours: light, main, dark, deep.
typedef CrabLook = (int, int, int, int);

const CrabLook redCrab = (0xFFF58A66, 0xFFE0533F, 0xFFAA3030, 0xFF6E1E2A);
const CrabLook blueCrab = (0xFF84B6F0, 0xFF4A86D4, 0xFF2E5AA0, 0xFF1D3868);

const crabBones = [
  Bone2D(name: 'root'),
  Bone2D(name: 'body', parent: 'root'),
  Bone2D(name: 'eyeL', parent: 'body', x: -3, y: -5, rotation: -105, length: 4),
  Bone2D(name: 'eyeR', parent: 'body', x: 3, y: -5, rotation: -75, length: 4),
  Bone2D(name: 'armL', parent: 'body', x: -8, y: -2, rotation: -140, length: 6),
  Bone2D(name: 'clawL', parent: 'armL', x: 6, rotation: 55, length: 8),
  Bone2D(name: 'jawL', parent: 'clawL', x: 2, y: 2, rotation: 10, length: 5),
  Bone2D(name: 'armR', parent: 'body', x: 8, y: -2, rotation: -40, length: 6),
  Bone2D(name: 'clawR', parent: 'armR', x: 6, rotation: -55, length: 8),
  Bone2D(name: 'jawR', parent: 'clawR', x: 2, y: -2, rotation: -10, length: 5),
  // Legs: out and up to the knee, then down to a foot on the ground.
  Bone2D(name: 'legL1', parent: 'body', x: -7, y: 2, rotation: -160, length: 5),
  Bone2D(name: 'footL1', parent: 'legL1', x: 5, rotation: -100, length: 6),
  Bone2D(name: 'legL2', parent: 'body', x: -5, y: 3, rotation: -150, length: 4),
  Bone2D(name: 'footL2', parent: 'legL2', x: 4, rotation: -105, length: 5),
  Bone2D(name: 'legR1', parent: 'body', x: 7, y: 2, rotation: -20, length: 5),
  Bone2D(name: 'footR1', parent: 'legR1', x: 5, rotation: 100, length: 6),
  Bone2D(name: 'legR2', parent: 'body', x: 5, y: 3, rotation: -30, length: 4),
  Bone2D(name: 'footR2', parent: 'legR2', x: 4, rotation: 105, length: 5),
];

// ── Parts ────────────────────────────────────────────────────────────────

Px _shell(CrabLook c) {
  final (light, main, dark, deep) = c;
  return drawn(24, 15, (x, y) {
    // A dome: wide and round on top, flatter underneath.
    final nx = (x + 0.5 - 12) / 11, ny = (y + 0.5 - 9) / (y < 9 ? 8 : 5);
    if (nx * nx + ny * ny > 1) return null;
    if (y >= 11) return deep;
    final spot = noise(x ~/ 2, y ~/ 2, 3) > 0.82 && y < 9;
    if (spot) return light;
    if (ny < -0.6) return light;
    if (nx > 0.55 || y >= 9) return dark;
    // A grumpy mouth.
    if (y == 10 && x >= 10 && x <= 13) return deep;
    return main;
  });
}

Px _eye() => drawn(9, 6, (x, y) {
  // Lying along its bone: the stalk (left), the eye ball (right).
  if (x <= 4) return y >= 2 && y <= 3 ? Pal.creamShade : null;
  final nx = (x + 0.5 - 6.5) / 2.5, ny = (y + 0.5 - 3) / 2.5;
  if (nx * nx + ny * ny > 1) return null;
  if (x >= 6 && x <= 7 && y >= 2 && y <= 3) return Pal.ink;
  return y <= 1 ? Pal.white : Pal.cream;
});

Px _segment(CrabLook c, int w, int h, {bool point = false}) {
  final (light, main, dark, _) = c;
  return drawn(w, h, (x, y) {
    if (x == 0 || y == 0 || x == w - 1 || y == h - 1) return null;
    if (point && x > w - 4 && (y - h / 2 + 0.5).abs() > (w - 1 - x) / 2) return null;
    if (y == 1) return light;
    if (y == h - 2) return dark;
    return main;
  });
}

/// The fixed half of a pincer, lying along its bone, opening to +y.
Px _claw(CrabLook c) {
  final (light, main, dark, deep) = c;
  return drawn(12, 9, (x, y) {
    // A fat palm then a curved finger along the top.
    final palm = (x + 0.5 - 4) / 3.6, py = (y + 0.5 - 4.5) / 3.6;
    if (palm * palm + py * py <= 1) return py < -0.4 ? light : (py > 0.5 ? dark : main);
    if (x >= 6 && x <= 10 && y >= 1 && y <= 3 + (x == 10 ? -1 : 0)) {
      return y == 1 ? light : (y == 3 ? deep : main);
    }
    return null;
  });
}

/// The moving half of a pincer.
Px _jaw(CrabLook c) {
  final (light, main, dark, _) = c;
  return drawn(8, 5, (x, y) {
    if (x == 0 || x == 7 || y == 0 || y == 4) return null;
    if (x == 6 && y != 2) return null;
    return y == 1 ? light : (y == 3 ? dark : main);
  });
}

/// The crab's parts and where they hang, in draw order (first behind).
List<RigPart> crabParts(CrabLook c, {String suffix = ''}) {
  Px leg() => _segment(c, 7, 4);
  Px foot() => _segment(c, 8, 4, point: true);
  return [
    RigPart('eye$suffix', 'eyeL', _eye(), slot: 'eyeL', inset: 0),
    RigPart('eye$suffix', 'eyeR', _eye(), slot: 'eyeR', inset: 0),
    for (final side in ['L', 'R'])
      for (final n in ['2', '1']) ...[
        RigPart('foot$suffix', 'foot$side$n', foot(), slot: 'foot$side$n'),
        RigPart('leg$suffix', 'leg$side$n', leg(), slot: 'leg$side$n'),
      ],
    RigPart('shell$suffix', 'body', _shell(c), slot: 'shell', at: (0, -2)),
    RigPart('arm$suffix', 'armL', _segment(c, 8, 5), slot: 'armL'),
    RigPart('arm$suffix', 'armR', _segment(c, 8, 5), slot: 'armR'),
    RigPart('claw$suffix', 'clawL', _claw(c), slot: 'clawL'),
    RigPart('jaw$suffix', 'jawL', _jaw(c), slot: 'jawL'),
    RigPart('claw$suffix', 'clawR', _claw(c), slot: 'clawR', dy: 0),
    RigPart('jaw$suffix', 'jawR', _jaw(c), slot: 'jawR'),
  ];
}

/// What the `blue` skin swaps: the shell and the claws.
const _blueParts = {'shell', 'arm', 'claw', 'jaw'};

/// The `blue` skin's parts.
Iterable<RigPart> _blue() => crabParts(blueCrab, suffix: '_blue').where((p) => _blueParts.contains(p.name.replaceAll('_blue', '')));

/// Every picture the crab's skins use, by region name.
Map<String, Px> crabAtlasParts() => {
  for (final p in crabParts(redCrab)) p.name: p.art,
  for (final p in _blue()) p.name: p.art,
};

// ── Clips ────────────────────────────────────────────────────────────────

final crabClips = <String, Clip2D>{
  'idle': Clip2D(
    name: 'idle',
    duration: 1.2,
    bones: {
      'body': {'y': keys([(0, 0), (0.6, 0.6), (1.2, 0)])},
      'armL': {'rotate': wave(5, 1.2)},
      'armR': {'rotate': wave(-5, 1.2)},
      'jawL': {'rotate': keys([(0, 0), (0.5, 0), (0.6, 18), (0.75, 0), (1.2, 0)])},
      'jawR': {'rotate': keys([(0, 0), (0.55, 0), (0.65, -18), (0.8, 0), (1.2, 0)])},
      'eyeL': {'rotate': wave(8, 1.2, phase: 0.2)},
      'eyeR': {'rotate': wave(-8, 1.2, phase: 0.45)},
    },
  ),
  // Scuttling: the legs swing in turn (the feet stay on the ground).
  'walk': Clip2D(
    name: 'walk',
    duration: 0.5,
    bones: {
      'body': {'y': keys([(0, 0), (0.125, -0.7), (0.25, 0), (0.375, -0.7), (0.5, 0)])},
      'legL1': {'rotate': wave(16, 0.5)},
      'legL2': {'rotate': wave(16, 0.5, phase: 0.5)},
      'legR1': {'rotate': wave(16, 0.5, phase: 0.5)},
      'legR2': {'rotate': wave(16, 0.5)},
      'eyeL': {'rotate': wave(10, 0.5)},
      'eyeR': {'rotate': wave(10, 0.5, phase: 0.25)},
    },
  ),
  // Claws up, jaws open, then a snap in front: the hitboxes show for the
  // snap (`snip`).
  'attack': Clip2D(
    name: 'attack',
    duration: 0.7,
    loop: false,
    bones: {
      'armL': {'rotate': keys([(0, 0), (0.22, 40), (0.34, -25), (0.7, 0)])},
      'armR': {'rotate': keys([(0, 0), (0.22, -40), (0.34, 25), (0.7, 0)])},
      'clawL': {'rotate': keys([(0, 0), (0.22, -20), (0.34, 30), (0.7, 0)])},
      'clawR': {'rotate': keys([(0, 0), (0.22, 20), (0.34, -30), (0.7, 0)])},
      'jawL': {'rotate': keys([(0, 0), (0.22, 40), (0.32, 0), (0.7, 0)])},
      'jawR': {'rotate': keys([(0, 0), (0.22, -40), (0.32, 0), (0.7, 0)])},
      'body': {'y': keys([(0, 0), (0.22, -1.5), (0.34, 1), (0.7, 0)])},
    },
    attachments: const {
      'clawL hitbox': [(0, ''), (0.28, 'hit'), (0.48, '')],
      'clawR hitbox': [(0, ''), (0.28, 'hit'), (0.48, '')],
    },
    events: const [(0.32, 'snip')],
  ),
  'hurt': Clip2D(
    name: 'hurt',
    duration: 0.35,
    loop: false,
    bones: {
      'body': {'rotate': keys([(0, 12), (0.35, 0)])},
      'eyeL': {'rotate': keys([(0, -30), (0.35, 0)])},
      'eyeR': {'rotate': keys([(0, 30), (0.35, 0)])},
    },
  ),
};

/// The skeleton file: bones, slots in draw order, the two skins with the
/// claws' hitboxes, clips and the groups the animator's masks name.
Skeleton2DFile crabSkeleton(String atlasPath) {
  final setup = SetupPose(crabBones);
  final red = crabParts(redCrab);
  return Skeleton2DFile(
    atlas: atlasPath,
    bones: crabBones,
    slots: [
      for (final p in red) Slot2D(name: p.slotName, bone: p.bone, attachment: p.slotName),
      const Slot2D(name: 'clawL hitbox', bone: 'clawL'),
      const Slot2D(name: 'clawR hitbox', bone: 'clawR'),
    ],
    skins: [
      Skin2D(
        name: 'default',
        attachments: {
          for (final p in red) p.slotName: {p.slotName: setup.region(p)},
          'clawL hitbox': {'hit': setup.box(-2, 12, 6)},
          'clawR hitbox': {'hit': setup.box(-2, 12, 6)},
        },
      ),
      Skin2D(
        name: 'blue',
        attachments: {
          for (final p in _blue()) p.slotName: {p.slotName: setup.region(p)},
        },
      ),
    ],
    groups: const {
      'claws': ['armL', 'clawL', 'jawL', 'armR', 'clawR', 'jawR'],
      'legs': ['legL1', 'footL1', 'legL2', 'footL2', 'legR1', 'footR1', 'legR2', 'footR2'],
    },
    clips: crabClips,
  );
}

/// Scuttles by speed; stops to snip; flinches over all.
AnimatorGraph crabAnimator(String skeletonPath) => AnimatorGraph(
  atlasPath: skeletonPath,
  entry: 'move',
  parameters: const [
    AnimatorParameter(name: 'speed', binding: 'speedX'),
    AnimatorParameter(name: 'attack', type: AnimatorParameterType.trigger),
    AnimatorParameter(name: 'flinch', type: AnimatorParameterType.trigger),
  ],
  states: const [
    AnimatorState(
      name: 'move',
      x: 300,
      y: 40,
      blend: AnimatorBlendTree(
        parameter: 'speed',
        motions: [
          AnimatorBlendMotion(clip: 'idle'),
          AnimatorBlendMotion(clip: 'walk', threshold: 45),
        ],
      ),
    ),
  ],
  layers: const [
    // The whole crab braces for a snip: a layer without a mask, so the
    // clip's keys for the claws' hitboxes (slots) apply as well as its bones.
    AnimatorLayer(
      name: 'Snip',
      machine: AnimatorMachine(
        entry: 'ready',
        states: [
          AnimatorState(name: 'ready', empty: true, x: 300, y: 40),
          AnimatorState(name: 'snip', clip: 'attack', x: 520, y: 40),
        ],
        transitions: [
          AnimatorTransition(
            from: 'ready',
            to: 'snip',
            duration: 0.05,
            conditions: [AnimatorCondition(parameter: 'attack')],
          ),
          AnimatorTransition(from: 'snip', to: 'ready', hasExitTime: true, duration: 0.1),
        ],
      ),
    ),
    AnimatorLayer(
      name: 'Flinch',
      blending: AnimatorLayerBlending.additive,
      machine: AnimatorMachine(
        entry: 'still',
        states: [
          AnimatorState(name: 'still', empty: true, x: 300, y: 40),
          AnimatorState(name: 'flinch', clip: 'hurt', x: 520, y: 40),
        ],
        transitions: [
          AnimatorTransition(
            from: 'still',
            to: 'flinch',
            conditions: [AnimatorCondition(parameter: 'flinch')],
          ),
          AnimatorTransition(from: 'flinch', to: 'still', hasExitTime: true, duration: 0.05),
        ],
      ),
    ),
  ],
);
