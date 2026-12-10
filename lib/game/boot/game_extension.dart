import 'dart:math' as math;

import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';

import '../fx/ambient_particles.dart';

/// What the game itself teaches the engine, beyond its kits: the
/// components its levels save that are its own, and the animator bindings
/// its graphs read.
abstract final class GameExtension {
  /// Installed last, after the kits (GameBoot.extensions).
  static const ContextExtension extension = _GameExtension();

  /// The game's own components.
  static List<ComponentDefinition> get definitions => [
    AmbientParticles.definition,
  ];

  /// Bindings a graph's parameters can read:
  ///
  /// - `jumpsUsed` — how many of their jumps a 2D player has used since
  ///   they were last on the ground: 2 is the second jump, which Pip rolls.
  /// - `playerNear` — how near the nearest player is: 0 at [farAway] world
  ///   units or more, 1 at [nearBy] or less, easing in between. A
  ///   tidepool tentacle's chain IK reads its weight from it, so it curls
  ///   toward Pip as they come close.
  static void registerAnimatorBindings(AnimatorBindings bindings) {
    bindings.register(
      'jumpsUsed',
      (e) => e.getComponent<PlayerControlComponent>()?.jumpsUsed.toDouble(),
    );
    bindings.register('playerNear', playerNear);
  }

  /// Where `playerNear` is 0, and where it is 1: world units.
  static const double farAway = 260, nearBy = 80;

  /// The `playerNear` binding's value for [entity].
  static double playerNear(Entity entity) {
    final world = entity.world;
    final at = entity.getComponent<TransformComponent>()?.position;
    if (world == null || at == null) return 0;
    var nearest = double.infinity;
    for (final p in world.query(const [
      PlayerControlComponent,
      TransformComponent,
    ])) {
      if (!p.isActiveInHierarchy) continue;
      final q = p.getComponent<TransformComponent>()!.position;
      final dx = q.x - at.x, dy = q.y - at.y;
      final d = dx * dx + dy * dy;
      if (d < nearest) nearest = d;
    }
    if (nearest == double.infinity) return 0;
    final t = ((farAway - math.sqrt(nearest)) / (farAway - nearBy)).clamp(
      0.0,
      1.0,
    );
    return t * t * (3 - 2 * t);
  }
}

final class _GameExtension implements RefreshableExtension {
  const _GameExtension();

  @override
  String get id => 'just_2d_platformer_template.game';

  @override
  void install(EngineContext context) {
    context.definitions.registerAll(GameExtension.definitions, ifAbsent: true);
    GameExtension.registerAnimatorBindings(context.animatorBindings);
  }

  @override
  void refresh(EngineContext context) {
    context.definitions.refresh(GameExtension.definitions);
    GameExtension.registerAnimatorBindings(context.animatorBindings);
  }
}
