// The ruins' guardian: a mossy stone golem on a 2-D skeleton — parts on
// bones, its clips made in code as Rig Studio would keep them.
//
// Skeleton pixels are art pixels; the level's Skeleton2DComponent draws
// them two world units to a pixel (scale 0.5: skeleton pixels per unit).
// It faces right; +Y is down; the root is the entity's place, the middle
// of its 40 × 56 collider, so the feet reach 14 below it.

import 'dart:math' as math;
import 'dart:typed_data';

import 'package:just_game_engine/just_game_engine.dart';

import 'pixel_kit.dart';

const golemBones = [
  Bone2D(name: 'root'),
  Bone2D(name: 'hips', parent: 'root', y: 4),
  Bone2D(name: 'torso', parent: 'hips', rotation: -90, length: 14),
  // Along the torso is up; the head's +y is the way it faces.
  Bone2D(name: 'head', parent: 'torso', x: 13, y: 2, length: 8),
  Bone2D(name: 'vine.A', parent: 'torso', x: 12, y: -8, rotation: 168, length: 7),
  Bone2D(name: 'vine.B', parent: 'torso', x: 8, y: -9, rotation: 175, length: 6),
  Bone2D(name: 'upperArm.L', parent: 'torso', x: 11, y: -5, rotation: 185, length: 7),
  Bone2D(name: 'fist.L', parent: 'upperArm.L', x: 7, rotation: -15, length: 8),
  Bone2D(name: 'upperArm.R', parent: 'torso', x: 11, y: 6, rotation: 175, length: 7),
  Bone2D(name: 'fist.R', parent: 'upperArm.R', x: 7, rotation: -15, length: 8),
  Bone2D(name: 'thigh.L', parent: 'hips', x: -4, rotation: 90, length: 5),
  Bone2D(name: 'shin.L', parent: 'thigh.L', x: 5, length: 5),
  Bone2D(name: 'thigh.R', parent: 'hips', x: 4, rotation: 90, length: 5),
  Bone2D(name: 'shin.R', parent: 'thigh.R', x: 5, length: 5),
];

/// A picture on a bone: along it ([at] null: its left end [inset] before
/// the bone's start), or upright with its middle at [at] in the setup pose.
final class GolemPart {
  const GolemPart(this.name, this.bone, this.art, {this.at, this.inset = 1});
  final String name, bone;
  final Px art;
  final (double, double)? at;
  final int inset;
}

/// A stone block with a light top-left and a dark bottom-right.
Px _stone(int w, int h, {bool moss = false, int seed = 0, bool rune = false}) {
  final px = Px(w, h);
  px.ellipse(w / 2, h / 2, w / 2, h / 2, Pal.golem);
  px.rect(1, 1, w - 2, h - 2, Pal.golem);
  for (var y = 0; y < h; y++) {
    for (var x = 0; x < w; x++) {
      if (!px.opaque(x, y)) continue;
      final n = smoothNoise(x.toDouble(), y.toDouble(), 3, seed);
      if (n < 0.3) px.set(x, y, Pal.golemDark);
      if (n > 0.75) px.set(x, y, Pal.golemLight);
    }
  }
  px.rim(Pal.golem, Pal.golemLight, 0, -1);
  px.rim(Pal.golemDark, Pal.golemDeep, 0, 1);
  px.rim(Pal.golem, Pal.golemDark, 0, 1);
  if (moss) {
    for (var x = 0; x < w; x++) {
      final depth = 1 + (noise(x, 0, seed) * 3).floor();
      for (var y = 0; y < depth; y++) {
        px.over(x, y + (x == 0 || x == w - 1 ? 1 : 0), y == 0 ? Pal.moss : Pal.mossDark);
      }
    }
  }
  if (rune) {
    final cx = w ~/ 2, cy = h ~/ 2 + 1;
    px.vline(cx, cy - 2, cy + 2, Pal.rune);
    px.hline(cx - 2, cx + 2, cy, Pal.rune);
    px.set(cx - 1, cy - 1, Pal.rune);
    px.set(cx + 1, cy + 1, Pal.rune);
  }
  px.outline(Pal.ink);
  return px;
}

/// The head: a stone with two glowing eyes looking right.
Px _head() {
  final px = _stone(11, 10, moss: true, seed: 7);
  px.rect(6, 4, 2, 2, Pal.rune);
  px.rect(9, 4, 1, 2, Pal.rune);
  px.set(6, 4, Pal.crystalHi);
  return px;
}

Px _vine(int len) {
  final px = Px(len + 2, 4);
  for (var x = 0; x < len; x++) {
    px.set(x + 1, 1 + (x % 3 == 1 ? 1 : 0), Pal.mossDark);
    if (x % 2 == 0) px.set(x + 1, 2, Pal.moss);
  }
  px.set(len, 1, Pal.glowSpot);
  return px;
}

final golemParts = [
  GolemPart('arm_back', 'upperArm.L', _stone(9, 6, seed: 1), inset: 1),
  GolemPart('fist_back', 'fist.L', _stone(10, 9, seed: 2), inset: 1),
  GolemPart('thigh_back', 'thigh.L', _stone(7, 7, seed: 3)),
  GolemPart('foot_back', 'shin.L', _stone(8, 7, seed: 4)),
  GolemPart('vine_a', 'vine.A', _vine(7), inset: 0),
  GolemPart('vine_b', 'vine.B', _vine(6), inset: 0),
  GolemPart('torso', 'torso', _stone(20, 18, moss: true, seed: 5, rune: true), at: (0, -3)),
  GolemPart('head', 'head', _head(), at: (3, -14)),
  GolemPart('thigh_front', 'thigh.R', _stone(7, 7, seed: 13)),
  GolemPart('foot_front', 'shin.R', _stone(8, 7, seed: 14)),
  GolemPart('arm_front', 'upperArm.R', _stone(9, 6, seed: 11), inset: 1),
  GolemPart('fist_front', 'fist.R', _stone(10, 9, seed: 12), inset: 1),
];

/// The parts packed in a row: the atlas image and each part's place.
(Px, Map<String, (int, int, int, int)>) golemAtlas() {
  const pad = 2;
  var x = pad, h = 0;
  final frames = <String, (int, int, int, int)>{};
  for (final p in golemParts) {
    frames[p.name] = (x, pad, p.art.width, p.art.height);
    x += p.art.width + pad;
    h = math.max(h, p.art.height + pad * 2);
  }
  final page = Px(x, h);
  for (final p in golemParts) {
    final f = frames[p.name]!;
    page.paste(p.art, f.$1, f.$2);
  }
  return (page, frames);
}

List<Key2D> _k(List<(double, double)> keys) => [
  for (final (t, v) in keys) Key2D(t, v, curve: Key2DCurve.bezier),
];

final golemClips = <String, Clip2D>{
  'idle': Clip2D(
    name: 'idle',
    duration: 1.6,
    bones: {
      'hips': {'y': _k([(0, 0), (0.8, 0.6), (1.6, 0)])},
      'torso': {'rotate': _k([(0, 1), (0.8, -1), (1.6, 1)])},
      'head': {'rotate': _k([(0, 0), (0.8, 3), (1.6, 0)])},
      'upperArm.L': {'rotate': _k([(0, 0), (0.8, 4), (1.6, 0)])},
      'upperArm.R': {'rotate': _k([(0, 0), (0.8, -4), (1.6, 0)])},
    },
  ),
  'walk': Clip2D(
    name: 'walk',
    duration: 0.9,
    bones: {
      'hips': {'y': _k([(0, 0), (0.22, -1), (0.45, 0), (0.67, -1), (0.9, 0)])},
      'torso': {'rotate': _k([(0, 4), (0.45, 2), (0.9, 4)])},
      // Forward is −: a thigh turned anticlockwise swings its foot ahead.
      'thigh.L': {'rotate': _k([(0, -22), (0.45, 20), (0.9, -22)])},
      'shin.L': {'rotate': _k([(0, 4), (0.22, 6), (0.45, 10), (0.67, 30), (0.9, 4)])},
      'thigh.R': {'rotate': _k([(0, 20), (0.45, -22), (0.9, 20)])},
      'shin.R': {'rotate': _k([(0, 10), (0.22, 30), (0.45, 4), (0.67, 6), (0.9, 10)])},
      'upperArm.L': {'rotate': _k([(0, 16), (0.45, -14), (0.9, 16)])},
      'upperArm.R': {'rotate': _k([(0, -14), (0.45, 16), (0.9, -14)])},
    },
  ),
  // Both fists up over the head, then down on the ground ahead: `slam` as
  // they land (the game shakes the camera and hurts whoever is in reach).
  'attack': Clip2D(
    name: 'attack',
    duration: 0.9,
    loop: false,
    bones: {
      'torso': {'rotate': _k([(0, 0), (0.35, -14), (0.5, 18), (0.9, 0)])},
      'head': {'rotate': _k([(0, 0), (0.35, -8), (0.5, 6), (0.9, 0)])},
      'upperArm.R': {'rotate': _k([(0, 0), (0.35, 160), (0.5, -60), (0.9, 0)])},
      'fist.R': {'rotate': _k([(0, 0), (0.35, 20), (0.5, -10), (0.9, 0)])},
      'upperArm.L': {'rotate': _k([(0, 0), (0.35, 170), (0.5, -50), (0.9, 0)])},
      'fist.L': {'rotate': _k([(0, 0), (0.35, 20), (0.5, -10), (0.9, 0)])},
    },
    events: const [(0.5, 'slam')],
  ),
  // Added over whatever plays: a jolt back.
  'hurt': Clip2D(
    name: 'hurt',
    duration: 0.4,
    loop: false,
    bones: {
      'torso': {'rotate': _k([(0, -12), (0.4, 0)])},
      'head': {'rotate': _k([(0, -16), (0.4, 0)])},
    },
  ),
};

/// The skeleton file: bones, a slot per part, where each part sits, the
/// clips and the bone groups the animator's masks name.
Skeleton2DFile golemSkeleton(String atlasPath) {
  const bare = Skeleton2DFile(bones: golemBones);
  final data = Skeleton2DData.of(bare);
  final world = Float64List(data.boneCount * 6);
  worldOf2D(Pose2D(data), world);
  Attachment2D attach(GolemPart p) {
    final at = p.at;
    if (at == null) {
      return Attachment2D(image: p.name, x: p.art.width / 2 - p.inset);
    }
    final o = data.boneIndex(p.bone) * 6;
    final a = world[o], b = world[o + 1], c = world[o + 2], d = world[o + 3];
    final det = a * d - b * c;
    final dx = at.$1 - world[o + 4], dy = at.$2 - world[o + 5];
    return Attachment2D(
      image: p.name,
      x: (d * dx - b * dy) / det,
      y: (-c * dx + a * dy) / det,
      rotation: -math.atan2(c, a) * 180 / math.pi,
    );
  }

  return Skeleton2DFile(
    atlas: atlasPath,
    bones: golemBones,
    slots: [
      for (final p in golemParts) Slot2D(name: p.name, bone: p.bone, attachment: p.name),
    ],
    skins: [
      Skin2D(
        name: 'default',
        attachments: {
          for (final p in golemParts) p.name: {p.name: attach(p)},
        },
      ),
    ],
    groups: const {
      'upper': ['torso', 'head', 'upperArm.L', 'fist.L', 'upperArm.R', 'fist.R'],
      'legs': ['thigh.L', 'shin.L', 'thigh.R', 'shin.R'],
      'vines': ['vine.A', 'vine.B'],
    },
    clips: golemClips,
  );
}

/// Walks by speed; the slam on the upper body only; a flinch added over.
AnimatorGraph golemAnimator(String skeletonPath) => AnimatorGraph(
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
          AnimatorBlendMotion(clip: 'walk', threshold: 50),
        ],
      ),
    ),
  ],
  layers: const [
    AnimatorLayer(
      name: 'Attack',
      mask: AnimatorMask(bones: ['torso']),
      machine: AnimatorMachine(
        entry: 'ready',
        states: [
          AnimatorState(name: 'ready', empty: true, x: 300, y: 40),
          AnimatorState(name: 'slam', clip: 'attack', x: 520, y: 40),
        ],
        transitions: [
          AnimatorTransition(
            from: 'ready',
            to: 'slam',
            duration: 0.05,
            conditions: [AnimatorCondition(parameter: 'attack')],
          ),
          AnimatorTransition(from: 'slam', to: 'ready', hasExitTime: true, duration: 0.12),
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
