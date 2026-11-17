import 'package:flutter/painting.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_ui_editor/just_ui_editor.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';
import 'package:just_signals/just_signals.dart';

import '../input/game_input.dart';
import '../state/game_signals.dart';
import 'game_boot.dart';

/// Connects the engine's gameplay events to the HUD, and owns the players:
/// who is in, where they are, their deaths and respawns.
///
/// The systems deliberately do not do this themselves: a system that decided
/// what death *means* could not be reused by a game that wants a different
/// answer. They report what happened; this decides what to do about it.
///
/// Up to four play at once. Player 1 is whoever plays first; the others join
/// by holding Start (or Enter) on a device nobody is using, and come in at
/// the checkpoint. The checkpoint is shared; a player who dies comes back
/// there alone; the first to the goal wins for everyone. A player whose pad
/// is pulled out pauses the game until it — or another pad — comes back, or
/// until they are dropped.
class GameSession {
  GameSession({required this.engine, required this.signals});

  /// The running engine.
  final Engine engine;

  /// HUD state.
  final GameSignals signals;

  final List<EventSubscription> _subscriptions = [];
  final List<InputSubscription> _playerSubscriptions = [];
  final Map<int, Entity> _players = {};
  Vector3 _respawnPoint = Vector3.zero();

  /// The level playing (its scene's name), once one has started.
  String? get scene => _scene;
  String? _scene;

  /// How many levels `scenes.json` lists: the Complete screen offers Next
  /// level only when there is another.
  int _levels = 1;

  /// Player 1's character, once spawned.
  Entity? get player => _players[0];

  /// Every character, by player index.
  Map<int, Entity> get players => Map.unmodifiable(_players);

  PlayerInputManager get _input => engine.input.players;

  /// Loads [sceneName] — or the first scene in the manifest — spawns a
  /// character for everyone playing (player 1 at least), lets go of what
  /// the level before used and this one does not (`Engine.releaseUnused`),
  /// and starts listening. A restart keeps who is playing, and with what.
  ///
  /// The level is the JSON the editor saved, loaded through the engine; no
  /// generated code and nothing from the editor is involved.
  Future<void> start({String? sceneName}) async {
    final world = engine.world;
    final scenes = await SceneLoader.loadManifest();
    _levels = scenes.length;
    final name = sceneName ?? scenes.first;
    _scene = name;
    await SceneLoader.loadAsset(world, SceneAssets.pathFor(name));
    // The level's tile maps and their tilesets, before the first frame: the
    // player must not fall through ground whose collision is still loading.
    await LevelMaps.preload(world);

    // The level decides where the players start.
    _respawnPoint = _playerSpawn(world) ?? Vector3.zero();
    _players.clear();
    final playing = {0, for (final p in _input.players) p.index};
    for (final index in playing) {
      _spawn(index);
    }
    // The level is in: what the one before it left behind and this one does
    // not use — its maps, tilesets, materials and their images — goes.
    engine.releaseUnused();

    signals.resetForLevel(
      collectibles: _countCollectibles(world),
      startingHealth: 3,
    );
    for (final p in _input.players) {
      _showJoined(p);
    }

    _listen();
    // Local multiplayer starts with the first session; a restart keeps it.
    if (!_input.isStarted) _input.start();
    _input.joiningEnabled = true;
    if (_playerSubscriptions.isEmpty) _listenPlayers();
  }

  Entity _spawn(int index) {
    final at = Offset(_respawnPoint.x + index * _spacing, _respawnPoint.y);
    final entity = GameBoot.spawnPlayer(engine.world, at, playerIndex: index);
    _players[index] = entity;
    return entity;
  }

  /// How far apart players arriving together stand.
  static const double _spacing = 36;

  int? _indexOf(Entity entity) {
    for (final e in _players.entries) {
      if (e.value.id == entity.id) return e.key;
    }
    return null;
  }

  void _listen() {
    for (final s in _subscriptions) {
      s.cancel();
    }
    _subscriptions.clear();
    final events = engine.world.events;
    _subscriptions.addAll([
      events.on<CollectiblePickedUpEvent>((event) {
        signals.collected.value = signals.collected.value + event.value;
      }),
      events.on<EntityDamagedEvent>(_onDamaged),
      events.on<FellOutOfWorldEvent>((event) {
        final index = _indexOf(event.entity);
        if (index != null) _kill(index);
      }),
      events.on<CheckpointActivatedEvent>((event) {
        _respawnPoint = Vector3(
          event.respawnPosition.x,
          event.respawnPosition.y,
          0,
        );
      }),
      events.on<LevelCompletedEvent>(_onComplete),
    ]);
  }

  void _listenPlayers() {
    _playerSubscriptions.addAll([
      _input.joined.listen((p) {
        if (!_players.containsKey(p.index)) {
          final entity = _spawn(p.index);
          final health = entity.getComponent<HealthComponent>();
          signals.players[p.index].health.value = health?.health.round() ?? 3;
        }
        _showJoined(p);
      }),
      _input.left.listen((p) {
        final entity = _players.remove(p.index);
        if (entity != null) engine.world.destroyEntity(entity);
        signals.players[p.index].joined.value = false;
        if (signals.lostPlayer.value == p.index) _clearLost();
      }),
      _input.schemeChanged.listen(_showJoined),
      _input.deviceLost.listen((p) {
        signals.lostPlayer.value = p.index;
        engine.pause();
        _ui(const UiAction('ui.push', 'DeviceLost'));
      }),
      _input.deviceRegained.listen((p) {
        if (signals.lostPlayer.value == p.index) _clearLost();
      }),
    ]);
  }

  void _showJoined(PlayerInput p) {
    final s = signals.players[p.index];
    batch(() {
      s.joined.value = true;
      s.device.value = p.scheme?.name ?? p.device?.displayName ?? '';
    });
  }

  void _clearLost() {
    signals.lostPlayer.value = null;
    _ui(const UiAction('ui.hide', 'DeviceLost'));
  }

  /// Gives up on the player whose pad went: they leave, the game goes on.
  void dropLostPlayer() {
    final index = signals.lostPlayer.value;
    if (index == null) return;
    final player = _input[index];
    if (player != null) {
      _input.dropLost(player);
    } else {
      _clearLost();
    }
  }

  void _onDamaged(EntityDamagedEvent event) {
    final index = _indexOf(event.entity);
    if (index == null) return;

    final health = event.entity.getComponent<HealthComponent>();
    final value = health?.health.round() ?? 0;
    signals.players[index].health.value = value;
    if (index == 0) signals.health.value = value;

    if (event.wasFatal) {
      _kill(index);
    } else if (event.respawn) {
      // A hazard that sends you back (respawnOnHit): to the checkpoint, as
      // hurt as the hit left you.
      respawn(index, false);
    }
  }

  void _kill(int index) {
    final s = signals.players[index];
    if (s.isDead.value) return;
    batch(() {
      s.isDead.value = true;
      if (index == 0) signals.isDead.value = true;
      signals.deaths.value = signals.deaths.value + 1;
    });
    // Respawn immediately, alone, at the shared checkpoint. A death animation
    // would go here; the template keeps the loop tight so the level can be
    // iterated on quickly.
    respawn(index);
  }

  /// Returns player [index] to the last checkpoint with full health — or,
  /// without [heal], with the health they have.
  ///
  /// The transform write is what actually teleports the body — Physics2DSystem
  /// detects the divergence and pushes it through to the simulation.
  void respawn([int index = 0, bool heal = true]) {
    final player = _players[index];
    if (player == null || !player.isAlive) return;

    player.getComponent<TransformComponent>()?.setPositionXY(
      _respawnPoint.x,
      _respawnPoint.y,
    );
    player.getComponent<VelocityComponent>()?.setVelocityXY(0, 0);

    final health = player.getComponent<HealthComponent>();
    if (health != null && heal) health.health = health.maxHealth;

    final control = player.getComponent<PlayerControlComponent>();
    if (control != null) {
      control
        ..invulnerabilityTimer = 1.0
        ..jumpsUsed = 0
        ..jumpBufferTimer = 0
        ..coyoteTimer = 0;
    }

    final shown = heal
        ? health?.maxHealth.round() ?? 3
        : health?.health.round() ?? 0;
    final s = signals.players[index];
    batch(() {
      s.health.value = shown;
      s.isDead.value = false;
      if (index == 0) {
        signals.health.value = shown;
        signals.isDead.value = false;
      }
    });
  }

  void _onComplete(LevelCompletedEvent event) {
    if (signals.isComplete.value) return;
    batch(() {
      signals.isComplete.value = true;
      signals.winner.value = _indexOf(event.playerEntity);
    });
    // Nobody joins a finished level, and nobody plays on in it.
    _input.joiningEnabled = false;
    for (final p in _input.players) {
      p.actions.map(GameActions.playerMap)?.disable();
    }
    engine.pause();
    _ui(const UiAction('ui.push', 'Complete'));
    // Next level, only when there is another level to go on to.
    _ui(UiAction(_levels > 1 ? 'ui.show' : 'ui.hide', 'CompleteNext'));
  }

  void _ui(UiAction action) =>
      UiActions.of(engine.context)
          .run(action, UiActionContext(world: engine.world));

  /// Advances the HUD clock. Called once per frame while playing.
  void update(double deltaTime) {
    if (signals.isComplete.value) return;
    signals.tickTime(deltaTime);
  }

  /// Position of the level's player spawn point, if it has one — found the
  /// way the editor's Play button finds it.
  static Vector3? _playerSpawn(World world) {
    final point = SpawnPoints.first(world, GameSpawners.player);
    final p = point?.getComponent<TransformComponent>()?.position;
    return p == null ? null : Vector3(p.x, p.y, 0);
  }

  int _countCollectibles(World world) =>
      world.query([CollectibleComponent]).where((e) => e.isActive).length;

  /// Cancels every subscription.
  void dispose() {
    for (final subscription in _subscriptions) {
      subscription.cancel();
    }
    _subscriptions.clear();
    for (final subscription in _playerSubscriptions) {
      subscription.cancel();
    }
    _playerSubscriptions.clear();
  }
}
