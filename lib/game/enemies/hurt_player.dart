import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';

/// Hurts [player] as the kit's enemies hurt: a point of health, a second's
/// safety, thrown [away] (+1 right, −1 left) and up, and an
/// [EntityDamagedEvent] from [source] (the hit flash, the sound, the HUD
/// and the respawn listen for it).
///
/// Does nothing — and says so, returning false — while the player is
/// still safe from the last hit.
bool hurtPlayer(
  World world,
  Entity player, {
  required Entity source,
  required double away,
  double push = 420,
  double lift = 480,
}) {
  final control = player.getComponent<PlayerControlComponent>();
  if (control == null || control.invulnerabilityTimer > 0) return false;
  final health = player.getComponent<HealthComponent>();
  if (health != null && health.isInvulnerable) return false;
  final fatal = health != null && health.health <= 1;
  health?.damage(1);
  control.invulnerabilityTimer = 1;
  player.getComponent<VelocityComponent>()?.setVelocityXY(away * push, -lift);
  world.events.fire(
    EntityDamagedEvent(
      entity: player,
      amount: 1,
      sourceEntity: source,
      wasFatal: fatal,
    ),
  );
  return true;
}
