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
  static void registerAnimatorBindings(AnimatorBindings bindings) {
    bindings.register(
      'jumpsUsed',
      (e) => e.getComponent<PlayerControlComponent>()?.jumpsUsed.toDouble(),
    );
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
