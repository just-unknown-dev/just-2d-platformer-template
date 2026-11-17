// Pip, the 2D level's hero: a fox explorer in a teal scarf, drawn from
// shapes so every pose is a handful of numbers.
//
// 20 × 24 art pixels, facing right, feet on row 22 and their outline on 23:
// written two to a pixel, the frame is 40 × 48, the player's collider.

import 'dart:math' as math;

import 'pixel_kit.dart';

/// One pose of Pip.
class PipPose {
  const PipPose({
    this.bob = 0,
    this.front = (0, 0),
    this.back = (0, 0),
    this.tail = 0,
    this.ears = 0,
    this.scarf = 0,
    this.blink = false,
    this.hurt = false,
    this.lean = 0,
    this.tuck = false,
    this.mouth = false,
  });

  /// How far the body and head sink (1 = one art pixel).
  final int bob;

  /// Front and back leg: (forward offset, lift).
  final (int, int) front, back;

  /// Tail lift: positive raises the tip, negative streams it out behind.
  final double tail;

  /// Ears: 0 up, 1 swept back.
  final int ears;

  /// Scarf end: 0 hangs, 1 flutters, 2 streams up (falling).
  final int scarf;

  final bool blink, hurt, tuck, mouth;

  /// Head and body shift forward (run lean).
  final int lean;
}

const _w = 20, _h = 24;

/// Draws [pose] on a new 20 × 24 canvas.
Px drawPip(PipPose pose) {
  final px = Px(_w, _h);
  final b = pose.bob, l = pose.lean;

  // ── Tail, behind everything: a plume of discs from the rump out. ──────
  final tailBaseX = 6.0 + l * 0.5, tailBaseY = 15.5 + b;
  final lift = pose.tail;
  final tipX = 1.6, tipY = 15.0 - lift * 4.5;
  for (var i = 0; i <= 12; i++) {
    final t = i / 12;
    // A curve: out behind, then up toward the tip.
    final x = tailBaseX + (tipX - tailBaseX) * t;
    final y = tailBaseY + (tipY - tailBaseY) * (t * t) - math.sin(t * math.pi) * 1.2;
    // Thin at the rump, bushy in the middle, a small tip.
    final r = 0.9 + math.pow(math.sin(t * math.pi), 0.7) * 2.3;
    px.disc(x, y, r, Pal.fox);
  }
  // The white tip.
  px.disc(tipX + 0.6, tipY + 0.2, 1.5, Pal.cream);

  // ── Legs (back first). ─────────────────────────────────────────────────
  void leg(double x, (int, int) at, {required bool front}) {
    final lx = (x + at.$1).round(), lift = at.$2;
    final top = 17 + b;
    final foot = 21 - lift;
    final shade = front ? Pal.fox : Pal.foxShade;
    for (var y = top; y <= foot; y++) {
      px.set(lx, y, shade);
      px.set(lx + 1, y, shade);
    }
    // The paw, a little longer toward the front.
    px.rect(lx, foot, 3, 2, Pal.paw);
  }

  if (pose.tuck) {
    // Legs pulled up under the body: two stubs.
    px.rect(7 + l, 18 + b, 3, 2, Pal.paw);
    px.rect(12 + l, 18 + b, 3, 2, Pal.paw);
  } else {
    leg(7.0 + l, pose.back, front: false);
    leg(11.5 + l, pose.front, front: true);
  }

  // ── Body. ──────────────────────────────────────────────────────────────
  px.ellipse(10.0 + l, 15.2 + b, 4.6, 3.6, Pal.fox);
  px.ellipse(12.2 + l, 16.0 + b, 2.2, 2.6, Pal.cream);

  // ── Satchel at the hip. ────────────────────────────────────────────────
  px.rect(6 + l, 15 + b, 3, 3, Pal.satchel);
  px.set(6 + l, 17 + b, Pal.satchelShade);
  px.set(8 + l, 17 + b, Pal.satchelShade);
  px.set(7 + l, 15 + b, Pal.gold);

  // ── Head. ──────────────────────────────────────────────────────────────
  final hx = 11.6 + l, hy = 8.4 + b;
  // Ears behind the head.
  final back = pose.ears;
  px.polygon([
    (hx - 4.4, hy - 1.0),
    (hx - 3.2 - back * 2.2, hy - 7.2 + back * 2.5),
    (hx - 0.6, hy - 3.2),
  ], Pal.foxShade);
  px.polygon([
    (hx - 1.0, hy - 2.8),
    (hx + 0.6 - back * 2.4, hy - 7.6 + back * 2.6),
    (hx + 3.2, hy - 2.0),
  ], Pal.fox);
  // Inner ear.
  px.polygon([
    (hx - 0.1, hy - 3.0),
    (hx + 0.6 - back * 2.0, hy - 6.0 + back * 2.2),
    (hx + 1.9, hy - 2.6),
  ], Pal.paw);
  px.ellipse(hx, hy, 4.8, 3.9, Pal.fox);
  // Cheek ruff and muzzle.
  px.ellipse(hx + 1.0, hy + 2.2, 3.4, 1.7, Pal.cream);
  px.polygon([
    (hx + 2.2, hy - 0.2),
    (hx + 6.6, hy + 1.2),
    (hx + 6.4, hy + 2.2),
    (hx + 2.4, hy + 3.4),
  ], Pal.cream);
  px.set((hx + 6.2).floor(), (hy + 1.0).floor(), Pal.ink); // nose
  if (pose.mouth) {
    px.set((hx + 4.6).floor(), (hy + 2.6).floor(), Pal.paw);
    px.set((hx + 5.4).floor(), (hy + 2.6).floor(), Pal.paw);
  }

  // Eye.
  final ex = (hx + 2.0).floor(), ey = (hy - 1.0).floor();
  if (pose.hurt) {
    px.set(ex, ey, Pal.ink);
    px.set(ex + 1, ey + 1, Pal.ink);
    px.set(ex + 1, ey, Pal.ink);
    px.set(ex, ey + 1, Pal.ink);
  } else if (pose.blink) {
    px.hline(ex - 1, ex + 1, ey + 1, Pal.ink);
  } else {
    px.rect(ex, ey, 2, 2, Pal.ink);
    px.set(ex, ey, Pal.white);
  }

  // ── Scarf: a band at the neck and an end flying behind. ────────────────
  final sy = (hy + 3.6).floor();
  px.hline((hx - 3.6).floor(), (hx + 2.4).floor(), sy, Pal.scarf);
  px.hline((hx - 3.2).floor(), (hx + 1.8).floor(), sy + 1, Pal.scarfShade);
  final knotX = (hx - 3.6).floor();
  switch (pose.scarf) {
    case 0: // hangs
      px.rect(knotX - 1, sy + 1, 2, 3, Pal.scarf);
      px.set(knotX - 1, sy + 3, Pal.scarfShade);
    case 1: // flutters out behind
      px.hline(knotX - 4, knotX, sy, Pal.scarf);
      px.hline(knotX - 3, knotX - 1, sy + 1, Pal.scarfShade);
      px.set(knotX - 5, sy - 1, Pal.scarf);
    default: // streams up
      px.vline(knotX - 1, sy - 4, sy, Pal.scarf);
      px.vline(knotX - 2, sy - 3, sy - 1, Pal.scarfShade);
  }

  // ── Light and shade, then the ink outline. ─────────────────────────────
  px.rim(Pal.fox, Pal.foxLight, 0, -1);
  px.rim(Pal.fox, Pal.foxShade, 0, 1);
  px.rim(Pal.cream, Pal.creamShade, 0, 1);
  px.rim(Pal.scarf, Pal.scarfLight, 0, -1);
  px.outline(Pal.ink);
  return px;
}

/// [frame] turned a quarter [turns] times about its centre: Pip's roll.
Px rolled(Px frame, int turns) {
  var buffer = frame.buffer;
  for (var i = 0; i < turns % 4; i++) {
    final rotated = buffer.rotated90();
    // Square up the 20 × 24 frame so it stays 20 × 24 and centred.
    final out = PixelBuffer(_w, _h);
    out.paste(rotated, (_w - rotated.width) ~/ 2, (_h - rotated.height) ~/ 2);
    buffer = out;
  }
  return Px.of(buffer);
}

/// The clips: name → (poses, milliseconds per frame, loops).
final pipClips = <String, (List<PipPose>, int, bool)>{
  'idle': (
    const [
      PipPose(tail: 0.2),
      PipPose(tail: 0.35),
      PipPose(bob: 1, tail: 0.5),
      PipPose(bob: 1, tail: 0.35, blink: true),
      PipPose(tail: 0.2),
      PipPose(tail: 0.1),
    ],
    180,
    true,
  ),
  'run': (
    const [
      PipPose(front: (2, 1), back: (-2, 0), tail: -0.3, ears: 1, scarf: 1, lean: 1),
      PipPose(bob: 1, front: (1, 2), back: (-1, 0), tail: -0.15, ears: 1, scarf: 1, lean: 1),
      PipPose(front: (0, 0), back: (0, 2), tail: -0.3, ears: 1, scarf: 1, lean: 1),
      PipPose(front: (-2, 0), back: (2, 1), tail: -0.45, ears: 1, scarf: 1, lean: 1),
      PipPose(bob: 1, front: (-1, 0), back: (1, 2), tail: -0.3, ears: 1, scarf: 1, lean: 1),
      PipPose(front: (0, 2), back: (0, 0), tail: -0.15, ears: 1, scarf: 1, lean: 1),
    ],
    80,
    true,
  ),
  'jump': (
    const [
      PipPose(front: (2, 2), back: (-2, 1), tail: 0.6, scarf: 1, mouth: true),
      PipPose(front: (2, 3), back: (-2, 2), tail: 0.8, scarf: 1, mouth: true),
    ],
    120,
    false,
  ),
  'fall': (
    const [
      PipPose(front: (1, -1), back: (-1, -1), tail: 0.9, ears: 0, scarf: 2),
      PipPose(front: (1, 0), back: (-1, -1), tail: 1.0, ears: 0, scarf: 2),
    ],
    140,
    true,
  ),
  'land': (
    const [
      PipPose(bob: 2, front: (1, 0), back: (-1, 0), tail: 0.0, ears: 1),
      PipPose(bob: 1, tail: 0.1),
    ],
    90,
    false,
  ),
  'hurt': (
    const [
      PipPose(bob: 1, front: (-1, 1), back: (1, 0), tail: 0.9, ears: 1, hurt: true, mouth: true, scarf: 2),
      PipPose(front: (-1, 1), back: (1, 0), tail: 0.7, ears: 1, hurt: true, mouth: true, scarf: 2),
    ],
    140,
    false,
  ),
};

/// The roll a second jump plays: the jump pose, tucked, turned four ways.
List<Px> pipRoll() {
  final tucked = drawPip(const PipPose(tuck: true, tail: 0.8, ears: 1, scarf: 1));
  return [for (var i = 0; i < 4; i++) rolled(tucked, i)];
}
