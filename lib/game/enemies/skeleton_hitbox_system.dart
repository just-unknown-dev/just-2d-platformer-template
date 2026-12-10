import 'dart:ui' show Offset;

import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';

import 'hurt_player.dart';

/// Hitboxes: a 2-D skeleton's box parts hurt.
///
/// A box part is an outline nothing draws; whichever of a skeleton's are
/// shown now ([skeletonBoxes2D]) hurt a player whose body they touch —
/// thrown away from the skeleton. What shows a box is the skeleton's own
/// business: a crab's clip keys its claws' boxes on for the moment they
/// snap shut, a tentacle shows the box on its tip always. So the timing of
/// a hit is authored in Rig Studio, not here.
class SkeletonHitboxSystem extends System {
  /// Where on a player's body a box is felt, from its middle: the middle,
  /// head, feet and sides of the template's 32 × 48 player.
  static const List<Offset> feltAt = [
    Offset.zero,
    Offset(0, -18),
    Offset(0, 18),
    Offset(-12, 0),
    Offset(12, 0),
  ];

  @override
  List<Type> get requiredComponents => const [
    Skeleton2DComponent,
    TransformComponent,
  ];

  @override
  void update(double deltaTime) {
    final players = [
      for (final p in world.query(const [
        PlayerControlComponent,
        TransformComponent,
      ]))
        if (p.isActiveInHierarchy) p,
    ];
    if (players.isEmpty) return;
    forEach((skeleton) {
      final boxes = skeletonBoxes2D(skeleton);
      if (boxes.isEmpty) return;
      final at = skeleton.getComponent<TransformComponent>()!.position;
      for (final player in players) {
        final p = player.getComponent<TransformComponent>()!.position;
        final touched = boxes.values.any(
          (box) => feltAt.any(
            (o) => boxContains2D(box, Offset(p.x + o.dx, p.y + o.dy)),
          ),
        );
        if (!touched) continue;
        hurtPlayer(world, player, source: skeleton, away: p.x >= at.x ? 1 : -1);
      }
    });
  }
}
