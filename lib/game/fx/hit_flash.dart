import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';

/// A player hit flashes white: their 2-D material's flash
/// ([HitFlashSystem.material]) turned up at once and faded out over
/// [HitFlashSystem.fade] seconds.
///
/// The flash is a value of the player's own ([Material2DComponent.set]), not the
/// material's, so every other character drawn with it stays as it is; the
/// material file — edited in the editor's Material window — says the
/// flash's colour. Only players flash: they are made as the game runs, so
/// nothing saved in the scene is changed.
class HitFlashSystem extends System {
  /// The material players are drawn through: a white flash, off.
  static const String material = 'assets/materials/hit_flash.material2d.json';

  /// The value that is turned up and faded.
  static const String key = 'flash.amount';

  /// How long a flash takes to fade, in seconds.
  static const double fade = 0.3;

  final List<EventSubscription> _subscriptions = [];
  final Map<Entity, double> _left = {};

  @override
  List<Type> get requiredComponents => const [Material2DComponent];

  @override
  void onAddedToWorld() {
    _subscriptions.add(
      world.events.on<EntityDamagedEvent>((e) {
        final entity = e.entity;
        if (!entity.hasComponent<PlayerControlComponent>()) return;
        final m = entity.getComponent<Material2DComponent>();
        if (m == null) return;
        _left[entity] = fade;
        m.set(key, 1.0);
      }),
    );
  }

  @override
  void onRemovedFromWorld() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    _subscriptions.clear();
    _left.clear();
  }

  @override
  void update(double deltaTime) {
    if (_left.isEmpty) return;
    for (final entity in [..._left.keys]) {
      final m = entity.isAlive
          ? entity.getComponent<Material2DComponent>()
          : null;
      final left = _left[entity]! - deltaTime;
      if (m == null || left <= 0) {
        m?.remove(key);
        _left.remove(entity);
        continue;
      }
      _left[entity] = left;
      // Eased out: bright at once, gone softly.
      final t = left / fade;
      m.set(key, t * t);
    }
  }
}
