import 'dart:math' as math;

import 'package:flutter/painting.dart' show Color, Offset;
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';

/// The 2D level's reactions to what happens in it — none of it gameplay:
///
/// - a pickup sparkles where it was, a stomped enemy leaves a puff, the
///   goal throws confetti;
/// - a checkpoint lamp lights when a player reaches it: its sprite plays
///   `lit` and a light comes on above it;
/// - a player who is hurt shows it for a moment: their animator's
///   `stunned` is set, and cleared after [stunSeconds].
///
/// Everything it makes is made at run time and goes with the level; it
/// never writes a field the level saved.
class LevelEffects2DSystem extends System {
  /// How long a hit shows on a player.
  static const double stunSeconds = 0.35;

  /// Where a lit checkpoint's light sits, above its lantern.
  static const Offset lampOffset = Offset(8, -34);

  final List<EventSubscription> _subscriptions = [];
  final Map<Entity, double> _stunned = {};
  final Set<Entity> _lit = {};

  @override
  List<Type> get requiredComponents => const [];

  @override
  void onAddedToWorld() {
    final events = world.events;
    _subscriptions.addAll([
      events.on<CollectiblePickedUpEvent>((e) {
        final at = _at(e.collectibleEntity);
        if (at != null) {
          _burst(ParticleEffects.sparkle(position: Vector3(at.dx, at.dy, 0)));
        }
      }),
      events.on<EnemyDefeatedEvent>((e) {
        final at = _at(e.enemyEntity);
        if (at == null) return;
        _burst(
          ParticleEmitter(
            position: Vector3(at.dx, at.dy + 8, 0),
            maxParticles: 18,
            emissionRate: 600,
            duration: 0.03,
            particleLifetime: 0.5,
            startSize: 6,
            endSize: 1,
            startColor: const Color(0xFFF4F1FF),
            endColor: const Color(0x00B3AA9C),
            emissionAngle: -math.pi / 2,
            emissionSpread: math.pi,
            speed: 90,
            speedVariation: 40,
            renderer: SquareParticleRenderer(),
            forces: [DragForce(coefficient: 0.12)],
          ),
        );
      }),
      events.on<CheckpointActivatedEvent>((e) => _light(e.checkpointEntity)),
      events.on<LevelCompletedEvent>((e) {
        final at = _at(e.goalEntity);
        if (at != null) {
          _burst(ParticleEffects.confetti(position: Vector3(at.dx, at.dy - 40, 0)));
        }
      }),
      events.on<EntityDamagedEvent>((e) {
        if (e.wasFatal || !e.entity.hasComponent<PlayerControlComponent>()) {
          return;
        }
        e.entity.getComponent<AnimatorComponent>()?.parameters['stunned'] = true;
        _stunned[e.entity] = stunSeconds;
      }),
    ]);
  }

  @override
  void onRemovedFromWorld() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    _subscriptions.clear();
    _stunned.clear();
    _lit.clear();
  }

  @override
  void update(double deltaTime) {
    for (final player in [..._stunned.keys]) {
      final left = _stunned[player]! - deltaTime;
      if (left > 0 && player.isAlive) {
        _stunned[player] = left;
        continue;
      }
      _stunned.remove(player);
      if (player.isAlive) {
        player.getComponent<AnimatorComponent>()?.parameters['stunned'] = false;
      }
    }
    _lit.removeWhere((e) => !e.isAlive);
  }

  Offset? _at(Entity entity) {
    final p = entity.getComponent<TransformComponent>()?.position;
    return p == null ? null : Offset(p.x, p.y);
  }

  /// A one-off emitter, gone when it is done.
  void _burst(ParticleEmitter emitter) {
    world.createEntityWithComponents([
      TransformComponent(
        position: Vector3(emitter.position.x, emitter.position.y, 0),
      ),
      ParticleEmitterComponent(emitter: emitter, removeEntityWhenComplete: true),
      LayerComponent(zOrder: 30),
    ], name: 'Burst');
  }

  /// Lights [checkpoint]'s lamp, once.
  void _light(Entity checkpoint) {
    if (!_lit.add(checkpoint)) return;
    checkpoint.getComponent<SpriteAnimationComponent>()?.switchClip('lit');
    final at = _at(checkpoint);
    if (at == null) return;
    world.createEntityWithComponents([
      TransformComponent(
        position: Vector3(at.dx + lampOffset.dx, at.dy + lampOffset.dy, 0),
      ),
      Light2DComponent(
        // Soft: by day a strong light washes everything out.
        color: const Color(0xFFFFC27A),
        intensity: 1.1,
        radius: 170,
        height: 60,
        castShadows: false,
      ),
    ], name: 'Checkpoint lamp');
    _burst(ParticleEffects.sparkle(position: Vector3(at.dx + lampOffset.dx, at.dy + lampOffset.dy, 0)));
  }
}
