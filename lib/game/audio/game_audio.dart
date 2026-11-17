import 'dart:math' as math;
import 'dart:ui' show Offset;

import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';

/// The game's sound files (made by `dart run tool/make_sounds.dart`).
abstract final class GameSounds {
  static const jump = 'assets/audio/jump.wav';
  static const doubleJump = 'assets/audio/double_jump.wav';
  static const land = 'assets/audio/land.wav';
  static const footsteps = [
    'assets/audio/footstep_1.wav',
    'assets/audio/footstep_2.wav',
    'assets/audio/footstep_3.wav',
  ];
  static const coin = 'assets/audio/coin.wav';
  static const hurt = 'assets/audio/hurt.wav';
  static const stomp = 'assets/audio/stomp.wav';
  static const crumble = 'assets/audio/crumble.wav';
  static const checkpoint = 'assets/audio/checkpoint.wav';
  static const levelComplete = 'assets/audio/level_complete.wav';
  static const bounce = 'assets/audio/bounce.wav';

  /// A loop: something turning (the 2D level's waterwheel).
  static const whirr = 'assets/audio/whirr.wav';

  /// A loop: the music (each level's `Music` entity streams it).
  static const music = 'assets/audio/music.wav';

  /// Every one-shot, loaded before the first is needed.
  static const all = [
    jump,
    doubleJump,
    land,
    ...footsteps,
    coin,
    hurt,
    stomp,
    crumble,
    checkpoint,
    levelComplete,
    bounce,
  ];
}

/// The sounds the play makes.
///
/// A player's own — jumps, a jump in the air, landings, steps — are heard
/// flat, as the player hears themself. What happens in the level is placed
/// where it happens, in 2-D: there is no `AudioListenerComponent`, so the
/// camera hears, and a coin taken at the right of the screen rings on the
/// right, quieter the further it is ([world2D]). A hurt, a fall and the
/// level's end are heard flat.
///
/// The level's own loops — the music, the moving ball's whirr — are its
/// `AudioStreamComponent` and `AudioSourceComponent`s.
class GameAudioSystem extends System {
  /// Plays through [audio].
  GameAudioSystem(this.audio, {math.Random? random}) : _random = random ?? math.Random();

  /// Where the sounds go.
  final AudioEngine audio;

  final math.Random _random;

  @override
  int get priority => SystemPriorities.gameplay;

  @override
  List<Type> get requiredComponents => [TransformComponent, PlayerControlComponent];

  /// How a sound in the level carries, in pixels: full within 250 of the
  /// middle of the screen, gone past 2000, a little muffled far off.
  static const Audio3DSettings world2D = Audio3DSettings(minDistance: 250, maxDistance: 2000, farCutoff: 2500);

  /// A step every this many pixels along the ground, plus a little more
  /// the faster the player runs.
  static const double strideLength = 105;

  /// Slower than this (px/s) along the ground is standing still.
  static const double stepSpeed = 60;

  /// A fall slower than this (px/s) lands without a sound.
  static const double landSpeed = 300;

  /// Bodies meeting slower than this (px/s) make no bounce.
  static const double bounceSpeed = 120;

  final List<EventSubscription> _subscriptions = [];

  /// Each player's jumps used, as last seen: one more is a jump.
  final Map<Entity, int> _jumps = {};

  /// How fast each player was falling at the end of the last step (+Y is
  /// down): what it lands with.
  final Map<Entity, double> _falling = {};

  /// How far each player has run since its last step.
  final Map<Entity, double> _stride = {};
  int _lastStep = -1;

  /// Each body's velocity at the end of the last step: how fast it came
  /// in — by the time a hit is told, it has bounced.
  final Map<Entity, Offset> _incoming = {};

  /// When each body last bounced, so one settling does not rattle.
  final Map<Entity, double> _lastBounce = {};
  double _clock = 0;

  @override
  void onAddedToWorld() {
    final events = world.events;
    _subscriptions.addAll([
      events.on<CollectiblePickedUpEvent>(
        (e) => _at(e.collectibleEntity, GameSounds.coin, pitch: _vary(0.03)),
      ),
      events.on<EnemyDefeatedEvent>((e) => _at(e.enemyEntity, GameSounds.stomp)),
      events.on<PlatformCrumbledEvent>((e) => _at(e.platformEntity, GameSounds.crumble)),
      events.on<CheckpointActivatedEvent>((e) => _at(e.checkpointEntity, GameSounds.checkpoint)),
      events.on<EntityDamagedEvent>((e) {
        if (e.entity.hasComponent<PlayerControlComponent>()) {
          audio.playSfx(GameSounds.hurt, volume: e.wasFatal ? 1 : 0.8);
        }
      }),
      events.on<FellOutOfWorldEvent>((e) {
        if (e.entity.hasComponent<PlayerControlComponent>()) {
          audio.playSfx(GameSounds.hurt, pitch: 0.8);
        }
      }),
      events.on<LevelCompletedEvent>((_) => audio.playSfx(GameSounds.levelComplete)),
      events.on<CollisionEnter2DEvent>(_bounce),
    ]);
    audio.preload(GameSounds.all);
  }

  @override
  void onRemovedFromWorld() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    _subscriptions.clear();
  }

  @override
  void update(double deltaTime) {
    if (deltaTime <= 0) return;
    _clock += deltaTime;
    for (final player in entities) {
      final control = player.getComponent<PlayerControlComponent>()!;
      final velocity = player.getComponent<RigidBody2DComponent>()?.linearVelocity ?? Offset.zero;

      // A jump: one more jump used than last step (a respawn resets them).
      final jumps = control.jumpsUsed;
      if (jumps > (_jumps[player] ?? 0)) {
        audio.playSfx(jumps >= 2 ? GameSounds.doubleJump : GameSounds.jump, volume: 0.8, pitch: _vary(0.02));
      }
      _jumps[player] = jumps;

      final fell = _falling[player] ?? 0;
      if (control.justLanded && fell >= landSpeed) {
        audio.playSfx(GameSounds.land, volume: (fell / 1600).clamp(0.4, 1.0));
        _stride[player] = 0;
      }
      _falling[player] = velocity.dy;

      // Steps, by how far it has run on the ground.
      final speed = velocity.dx.abs();
      if (!control.isGrounded || speed < stepSpeed) {
        // The first step comes soon after it sets off.
        _stride[player] = strideLength * 0.7;
        continue;
      }
      final gone = (_stride[player] ?? 0) + speed * deltaTime;
      final stride = strideLength + speed * 0.05;
      if (gone < stride) {
        _stride[player] = gone;
        continue;
      }
      _stride[player] = gone - stride;
      audio.playSfx(_nextStep(), volume: (0.4 + speed / 1400).clamp(0.0, 0.7), pitch: _vary(0.06));
    }

    // How fast each body goes, for the bounces of the next step.
    for (final body in world.query([RigidBody2DComponent])) {
      _incoming[body] = body.getComponent<RigidBody2DComponent>()!.linearVelocity;
    }
    for (final map in [_incoming, _lastBounce, _jumps, _falling, _stride]) {
      map.removeWhere((entity, _) => !entity.isAlive);
    }
  }

  /// Two bodies met: a bounce where they touch, as loud as they hit. A
  /// player's own contacts are its landings, heard already.
  void _bounce(CollisionEnter2DEvent e) {
    if (e.entityA.hasComponent<PlayerControlComponent>() || e.entityB.hasComponent<PlayerControlComponent>()) return;
    final a = _incoming[e.entityA] ?? Offset.zero;
    final b = _incoming[e.entityB] ?? Offset.zero;
    final d = a - b;
    final closing = (d.dx * e.normal.dx + d.dy * e.normal.dy).abs();
    if (closing < bounceSpeed) return;
    for (final entity in [e.entityA, e.entityB]) {
      if (_clock - (_lastBounce[entity] ?? -1) < 0.08) return;
    }
    _lastBounce[e.entityA] = _lastBounce[e.entityB] = _clock;
    audio.playSfx(
      GameSounds.bounce,
      volume: ((closing - bounceSpeed) / 1000).clamp(0.15, 1.0),
      pitch: _vary(0.08),
      position3D: Audio3DPosition(e.point.dx, e.point.dy, 0),
      settings3D: world2D,
    );
  }

  /// [sound] where [entity] is, heard from the camera.
  void _at(Entity entity, String sound, {double pitch = 1}) {
    final p = entity.getComponent<TransformComponent>()?.position;
    audio.playSfx(
      sound,
      pitch: pitch,
      position3D: p == null ? null : Audio3DPosition(p.x, p.y, 0),
      settings3D: world2D,
    );
  }

  /// A footstep, never the same one twice in a row.
  String _nextStep() {
    final count = GameSounds.footsteps.length;
    var i = _random.nextInt(_lastStep < 0 ? count : count - 1);
    if (_lastStep >= 0 && i >= _lastStep) i++;
    _lastStep = i;
    return GameSounds.footsteps[i];
  }

  /// A pitch around 1, by up to [amount] either way.
  double _vary(double amount) => 1 + (_random.nextDouble() * 2 - 1) * amount;
}
