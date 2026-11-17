/// The game's collision layers, as assets/project/physics.json names them.
abstract final class CollisionLayers {
  /// Ground, walls and anything not said otherwise.
  static const int world = 0;

  /// The players.
  static const int player = 1;

  /// Enemies.
  static const int enemy = 2;

  /// Coins, gems and other things to pick up.
  static const int pickup = 3;

  /// Crates, planks and other loose things.
  static const int prop = 4;

  /// What is left of a defeated enemy: it lies on the ground and nothing
  /// else touches it.
  static const int debris = 5;
}
