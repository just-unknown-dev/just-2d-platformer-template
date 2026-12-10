import 'dart:ui' show Offset;

import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';

import '../boot/collision_layers.dart';
import 'hurt_player.dart';

/// What the 2-D skeletal enemies (the ruins' golems) do beyond the kit's
/// patrol: a golem slams its fists down (its animator's `attack` trigger,
/// played on its upper body) when a player is close in front of it — as
/// they land, [slamDelay] in, the camera shakes and a player in reach on
/// the ground ahead is hurt and thrown back; it flinches (`flinch`, added
/// over all) when it is hurt and lives; and when stomped it leaves a body
/// behind — a copy of its skeleton that goes limp, thrown away from
/// whoever stomped it, gone after [bodySeconds]. The kit removes the enemy
/// itself.
///
/// An enemy whose skeleton has hitboxes (box parts — the cove's crabs)
/// strikes with those instead: its attack clip shows them as it lands and
/// SkeletonHitboxSystem does the hurting, so there is no slam here.
class SkeletonEnemySystem extends System {
  /// [brain] shakes the camera when a slam lands; without one nothing
  /// shakes.
  SkeletonEnemySystem({this.brain});

  /// The camera brain a slam shakes.
  final CameraBrain? brain;

  /// How near (world units, ahead of it) a player must be for a slam.
  static const double swingRange = 56;

  /// Seconds between slams.
  static const double swingEvery = 1.8;

  /// Seconds from the trigger to the fists landing (the clip's `slam`).
  static const double slamDelay = 0.5;

  /// How far ahead of it the slam reaches, world units.
  static const double slamReach = 72;

  /// How long a stomped enemy's body lies before it goes.
  static const double bodySeconds = 3;

  final List<EventSubscription> _subscriptions = [];
  final Map<Entity, double> _cooldown = {};
  final Map<Entity, double> _bodies = {};
  final Map<Entity, double> _slams = {};

  @override
  List<Type> get requiredComponents => const [
    Skeleton2DComponent,
    PatrolEnemyComponent,
    AnimatorComponent,
  ];

  @override
  void onAddedToWorld() {
    _subscriptions
      ..add(world.events.on<EnemyDefeatedEvent>(_defeated))
      ..add(
        world.events.on<EntityDamagedEvent>((e) {
          if (e.wasFatal) return;
          if (!e.entity.hasComponent<Skeleton2DComponent>()) return;
          e.entity.getComponent<AnimatorComponent>()?.setTrigger('flinch');
        }),
      );
  }

  @override
  void onRemovedFromWorld() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    _subscriptions.clear();
    _cooldown.clear();
    _bodies.clear();
    _slams.clear();
  }

  @override
  void update(double deltaTime) {
    final players = [
      for (final p in world.query(const [PlayerControlComponent]))
        if (p.isActiveInHierarchy) p,
    ];
    forEach((golem) {
      final left = (_cooldown[golem] ?? 0) - deltaTime;
      _cooldown[golem] = left;
      if (left > 0) return;
      final at = golem.getComponent<TransformComponent>()!.position;
      final facing = golem.getComponent<PatrolEnemyComponent>()!.facing;
      for (final player in players) {
        final p = player.getComponent<TransformComponent>()?.position;
        if (p == null) continue;
        final ahead = (p.x - at.x) * facing;
        if (ahead < 0 || ahead > swingRange || (p.y - at.y).abs() > 24) {
          continue;
        }
        golem.getComponent<AnimatorComponent>()!.setTrigger('attack');
        _cooldown[golem] = swingEvery;
        if (!_hasHitboxes(golem)) _slams[golem] = slamDelay;
        break;
      }
    });
    _cooldown.removeWhere((e, _) => !e.isAlive);
    for (final golem in [..._slams.keys]) {
      final left = _slams[golem]! - deltaTime;
      if (left > 0 && golem.isAlive) {
        _slams[golem] = left;
        continue;
      }
      _slams.remove(golem);
      if (golem.isAlive) _slam(golem, players);
    }
    for (final body in [..._bodies.keys]) {
      final left = _bodies[body]! - deltaTime;
      if (left > 0 && body.isAlive) {
        _bodies[body] = left;
        continue;
      }
      _bodies.remove(body);
      if (body.isAlive) world.destroyEntity(body);
    }
  }

  /// The fists land: the camera shakes, and a player on the ground in
  /// reach ahead is hurt, as the kit's enemies hurt — health, a moment's
  /// safety, thrown back, [EntityDamagedEvent].
  void _slam(Entity golem, List<Entity> players) {
    final at = golem.getComponent<TransformComponent>()?.position;
    final facing = golem.getComponent<PatrolEnemyComponent>()?.facing ?? 1;
    if (at == null) return;
    brain?.emitImpulse(
      CameraImpulse(
        position: Offset(at.x + facing * 30, at.y + 20),
        amplitude: 7,
        duration: 0.35,
      ),
    );
    for (final player in players) {
      final p = player.getComponent<TransformComponent>()?.position;
      final control = player.getComponent<PlayerControlComponent>();
      if (p == null || control == null || !control.isGrounded) continue;
      final ahead = (p.x - at.x) * facing;
      if (ahead < 0 || ahead > slamReach || (p.y - at.y).abs() > 40) continue;
      hurtPlayer(world, player, source: golem, away: facing.toDouble());
    }
  }

  /// Whether [enemy]'s skeleton has box parts in any skin.
  static bool _hasHitboxes(Entity enemy) {
    final file = enemy.getComponent<Skeleton2DComponent>()?.instance?.data.file;
    if (file == null) return false;
    return file.skins.any(
      (skin) => skin.attachments.values.any(
        (byName) => byName.values.any((a) => a.kind == Attachment2DKind.box),
      ),
    );
  }

  /// A stomped golem's body: its skeleton again, going limp where it
  /// stood, thrown away from [EnemyDefeatedEvent.byEntity].
  void _defeated(EnemyDefeatedEvent e) {
    final golem = e.enemyEntity;
    final skeleton = golem.getComponent<Skeleton2DComponent>();
    final at = golem.getComponent<TransformComponent>()?.position;
    if (skeleton == null || at == null) return;
    final by = e.byEntity.getComponent<TransformComponent>()?.position;
    final away = by == null || by.x <= at.x ? 1.0 : -1.0;
    final ragdoll = Ragdoll2DComponent(
      radius: 3,
      mass: 4,
      limitDegrees: 70,
      getUpSeconds: 0,
      // It lies where it fell; nobody trips on it.
      layer: CollisionLayers.debris,
    )..goLimp(impulse: Offset(away * 240, -320));
    final body = world.createEntityWithComponents([
      TransformComponent(position: Vector3(at.x, at.y, 0)),
      Skeleton2DComponent(
        skeleton: skeleton.skeleton,
        skin: skeleton.skin,
        scale: skeleton.scale,
        flipX: skeleton.facesLeft,
        layer: skeleton.layer,
        zOrder: skeleton.zOrder,
        pixelArt: skeleton.pixelArt,
        castsShadows: skeleton.castsShadows,
      ),
      ragdoll,
    ], name: '${golem.name ?? 'Enemy'} body');
    _bodies[body] = bodySeconds;
  }
}
