// The 2D level's data files beside the scene: its materials, timelines,
// collision layers, tags and prefabs. tool/make_2d_level.dart writes them.

import 'dart:convert';
import 'dart:io';
import 'dart:ui' show Color, Offset;

import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';
import 'package:just_2d_platformer_template/game/boot/collision_layers.dart';

const _json = JsonEncoder.withIndent('  ');

void _write(String path, Object json) {
  File(path)
    ..createSync(recursive: true)
    ..writeAsStringSync('${_json.convert(json)}\n');
}

// ── Materials ────────────────────────────────────────────────────────────

abstract final class Materials2D {
  static const hitFlash = 'assets/materials/hit_flash.material2d.json';
  static const emissive = 'assets/materials/emissive.material2d.json';
  static const crystal = 'assets/materials/crystal.material2d.json';
  static const mushroom = 'assets/materials/mushroom.material2d.json';
  static const portal = 'assets/materials/portal.material2d.json';
  static const gem = 'assets/materials/gem.material2d.json';
  static const waterfall = 'assets/materials/waterfall.material2d.json';
  static const river = 'assets/materials/river.material2d.json';
  static const caveRock = 'assets/materials/cave_rock.material2d.json';
  static const caveWall = 'assets/materials/cave_wall.material2d.json';
  static const golemRune = 'assets/materials/golem.material2d.json';
  static const vignette = 'assets/materials/vignette.material2d.json';
}

void writeMaterials() {
  void m(String path, Material2DFile file) {
    expectValid(file.validate(), path);
    File(path)
      ..createSync(recursive: true)
      ..writeAsStringSync('${file.encode()}\n');
  }

  // A hit: the player's flash, turned up by HitFlashSystem.
  m(Materials2D.hitFlash, const Material2DFile(
    effects: {'flash': true},
    values: {'flash.color': 0xFFFFFFFF, 'flash.amount': 0.0},
  ));
  // Lit from within: lanterns and the like stay bright in the dark.
  m(Materials2D.emissive, const Material2DFile(effects: {'emissive': true}));
  // Crystals glow cyan.
  m(Materials2D.crystal, const Material2DFile(
    effects: {'emissive': true, 'glow': true},
    values: {'glow.color': 0xFF6FE6FF, 'glow.radius': 7.0, 'glow.strength': 1.2},
  ));
  m(Materials2D.mushroom, const Material2DFile(
    effects: {'emissive': true, 'glow': true},
    values: {'emissive.amount': 0.8, 'glow.color': 0xFF9DFF7A, 'glow.radius': 6.0},
  ));
  // The shrine's portal: lit, glowing and rippling.
  m(Materials2D.portal, const Material2DFile(
    effects: {'emissive': true, 'glow': true, 'wave': true},
    values: {
      'glow.color': 0xFF7FFFE0,
      'glow.radius': 10.0,
      'glow.strength': 1.4,
      'wave.amplitude': 1.5,
      'wave.wavelength': 24.0,
      'wave.speed': 2.0,
    },
  ));
  // Gems glint now and then.
  m(Materials2D.gem, const Material2DFile(
    effects: {'emissive': true, 'shine': true},
    values: {'emissive.amount': 0.4, 'shine.interval': 1.8, 'shine.width': 0.25},
  ));
  // The waterfall: its picture scrolls down, and wobbles.
  m(Materials2D.waterfall, const Material2DFile(
    effects: {'scroll': true, 'wave': true, 'emissive': true},
    values: {
      'scroll.speed': [0.0, 90.0],
      'wave.amplitude': 1.0,
      'wave.wavelength': 40.0,
      'wave.direction': 'vertical',
      'emissive.amount': 0.25,
    },
  ));
  // Open water sways (the Level Map's water layer).
  m(Materials2D.river, const Material2DFile(
    effects: {'wave': true},
    values: {'wave.amplitude': 1.2, 'wave.wavelength': 48.0, 'wave.speed': 1.2},
  ));
  // The cave's rock and wall catch the light: normal maps.
  m(Materials2D.caveRock, const Material2DFile(
    effects: {'normalMap': true},
    values: {'normalMap.map': 'assets/tilesets/cave_normal.png', 'normalMap.strength': 1.0},
  ));
  m(Materials2D.caveWall, const Material2DFile(
    effects: {'normalMap': true, 'tint': true},
    values: {
      'normalMap.map': 'assets/sprites/cave_wall_normal.png',
      'normalMap.strength': 1.2,
      'tint.color': 0xFFB8B0D8,
    },
  ));
  // The golem's runes: lit, with an outline so it reads against stone.
  m(Materials2D.golemRune, const Material2DFile(
    effects: {'outline': true},
    values: {'outline.color': 0xFF1E1A2B, 'outline.width': 1.0},
  ));
  // Over the whole screen: a soft vignette.
  m(Materials2D.vignette, const Material2DFile(
    kind: Material2DKind.screen,
    effects: {'vignette': true},
    values: {'vignette.amount': 0.3, 'vignette.softness': 0.6},
  ));
}

void expectValid(List<Object> problems, String what) {
  if (problems.isNotEmpty) {
    throw StateError('$what: ${problems.join('; ')}');
  }
}

// ── Timelines ────────────────────────────────────────────────────────────

abstract final class Timelines2D {
  static const gemBob = 'assets/timelines/gem_bob.timeline.json';
  static const caveMood = 'assets/timelines/cave_mood.timeline.json';
  static const dusk = 'assets/timelines/dusk.timeline.json';
  static const shrineOpen = 'assets/timelines/shrine_open.timeline.json';
}

/// The day's light, the cave's and the summit's evening.
const dayAmbient = 0xFFFFFFFF;
const caveAmbient = 0xFF3C3A5C;
const duskAmbient = 0xFFFFC08C;

void writeTimelines() {
  // A gem floats up and down.
  _write(Timelines2D.gemBob, {
    'formatVersion': 3,
    'name': 'gem_bob',
    'duration': 1.6,
    'wrap': 'loop',
    'tracks': [
      {
        'kind': 'property',
        'component': 'TransformComponent',
        'field': 'position',
        'channel': 'y',
        'mode': 'relative',
        'keys': [
          {'t': 0.0, 'v': 0.0, 'i': 'eased', 'e': 'easeInOutSine'},
          {'t': 0.8, 'v': -6.0, 'i': 'eased', 'e': 'easeInOutSine'},
          {'t': 1.6, 'v': 0.0},
        ],
      },
    ],
  });
  // Into the cave the daylight goes; played backwards on the way out.
  _write(Timelines2D.caveMood, {
    'formatVersion': 3,
    'name': 'cave_mood',
    'duration': 1.2,
    'wrap': 'once',
    'tracks': [
      {
        'kind': 'property',
        'binding': {'name': 'Lighting'},
        'component': 'Lighting2DComponent',
        'field': 'ambient',
        'keys': [
          {'t': 0.0, 'v': dayAmbient, 'i': 'linear'},
          {'t': 1.2, 'v': caveAmbient},
        ],
      },
    ],
  });
  // Up on the summit the evening comes on.
  _write(Timelines2D.dusk, {
    'formatVersion': 3,
    'name': 'dusk',
    'duration': 3.0,
    'wrap': 'once',
    'tracks': [
      {
        'kind': 'property',
        'binding': {'name': 'Lighting'},
        'component': 'Lighting2DComponent',
        'field': 'ambient',
        'keys': [
          {'t': 0.0, 'v': dayAmbient, 'i': 'linear'},
          {'t': 3.0, 'v': duskAmbient},
        ],
      },
    ],
  });
  // Reaching the summit: the camera looks at the shrine for a moment, the
  // portal's light comes up and a chime plays.
  _write(Timelines2D.shrineOpen, {
    'formatVersion': 3,
    'name': 'shrine_open',
    'duration': 2.6,
    'wrap': 'once',
    'tracks': [
      {
        'kind': 'cameraShot',
        'blocks': [
          {'start': 0.0, 'length': 2.2, 'value': 'Shrine Camera', 'amount': 100},
        ],
      },
      {
        'kind': 'property',
        'binding': {'name': 'Portal Light'},
        'component': 'Light2DComponent',
        'field': 'intensity',
        'keys': [
          {'t': 0.0, 'v': 0.0, 'i': 'eased', 'e': 'easeOutCubic'},
          {'t': 1.4, 'v': 1.3},
        ],
      },
      {
        'kind': 'audio',
        'blocks': [
          {'start': 0.3, 'length': 1.0, 'value': 'assets/audio/checkpoint.wav', 'amount': 0.9},
        ],
      },
      {
        'kind': 'event',
        'events': [
          {'time': 1.4, 'name': 'shrine_open'},
        ],
      },
    ],
  });
}

// ── Collision layers and tags ────────────────────────────────────────────

void writeProject() {
  _write('assets/project/physics.json', {
    'version': 1,
    'layers': [
      {'index': CollisionLayers.world, 'name': 'World', 'description': 'Ground, walls, platforms.'},
      {'index': CollisionLayers.player, 'name': 'Player', 'color': 0xFF42A5F5},
      {'index': CollisionLayers.enemy, 'name': 'Enemy', 'color': 0xFFFF7A65},
      {'index': CollisionLayers.pickup, 'name': 'Pickup', 'color': 0xFFFFD447},
      {'index': CollisionLayers.prop, 'name': 'Prop', 'color': 0xFFA06E44},
      {
        'index': CollisionLayers.debris,
        'name': 'Debris',
        'color': 0xFF9A958A,
        'description': 'What is left of a defeated enemy: it lies on the ground and nothing else touches it.',
        'ignores': [CollisionLayers.player, CollisionLayers.enemy, CollisionLayers.pickup, CollisionLayers.prop],
      },
    ],
  });
  _write('assets/project/tags.json', {
    'version': 1,
    'tags': [
      {
        'name': 'player',
        'color': 4283417591,
        'description': 'Whoever is being played. Cameras, triggers and checkpoints look for it unless told otherwise.',
      },
      {
        'name': 'enemy',
        'color': 4294937189,
        'description': 'Given to enemies. The Level Designer shows them with an enemy icon.',
      },
      {'name': 'coin', 'color': 4294296898, 'description': 'Coins to collect.'},
      {'name': 'gem', 'color': 0xFF35D49A, 'description': 'Gems: harder to reach than coins.'},
    ],
  });
}

// ── Prefabs ──────────────────────────────────────────────────────────────

abstract final class Prefabs2D {
  static const coin = 'assets/prefabs/coin.prefab.json';
  static const gem = 'assets/prefabs/gem.prefab.json';
  static const slime = 'assets/prefabs/slime.prefab.json';
  static const emberSlime = 'assets/prefabs/ember_slime.prefab.json';
  static const bat = 'assets/prefabs/bat.prefab.json';
  static const crate = 'assets/prefabs/crate.prefab.json';
  static const lantern = 'assets/prefabs/lantern.prefab.json';
}

/// The one entity id each 2D prefab has.
const prefabRoot = 'root';

void writePrefabs(ComponentDefinitionRegistry definitions) {
  void p(String path, String name, List<Component> components) {
    final file = PrefabFile(
      name: name,
      entities: [
        PrefabEntity(
          id: prefabRoot,
          name: name,
          components: [for (final c in components) definitions.encode(c)!],
        ),
      ],
    );
    File(path)
      ..createSync(recursive: true)
      ..writeAsStringSync('${file.encode()}\n');
  }

  final origin = TransformComponent();
  p(Prefabs2D.coin, 'Coin', [
    origin,
    SpriteAnimationComponent(atlasPath: 'assets/sprites/coin.json', clip: 'spin'),
    RigidBody2DComponent(bodyType: Body2DType.static, isSensor: true, layer: CollisionLayers.pickup),
    Collider2DComponent(size: Vector2(18, 18), showDebugOutline: false),
    CollectibleComponent(),
    TagComponent('coin'),
    LayerComponent(zOrder: 6),
  ]);
  p(Prefabs2D.gem, 'Gem', [
    TransformComponent(),
    SpriteComponent(spritePath: 'assets/sprites/gem.png', pixelArt: true),
    Material2DComponent(material: Materials2D.gem),
    RigidBody2DComponent(bodyType: Body2DType.static, isSensor: true, layer: CollisionLayers.pickup),
    Collider2DComponent(size: Vector2(20, 24), showDebugOutline: false),
    CollectibleComponent(kind: 'gem'),
    TagComponent('gem'),
    TimelinePlayerComponent(timelinePath: Timelines2D.gemBob, playOnStart: true),
    LayerComponent(zOrder: 6),
  ]);
  List<Component> slime(String look, {required bool chases}) => [
    TransformComponent(),
    SpriteAnimationComponent(atlasPath: 'assets/sprites/$look.json', clip: 'walk'),
    AnimatorComponent(graphPath: 'assets/animators/$look.animator.json', faceVelocity: true),
    RigidBody2DComponent(
      mass: 1,
      friction: 0.2,
      lockRotation: true,
      layer: CollisionLayers.enemy,
    ),
    Collider2DComponent(size: Vector2(26, 18), offset: const Offset(0, 3), showDebugOutline: false),
    VelocityComponent(),
    PatrolEnemyComponent(
      behaviour: chases ? EnemyBehaviour.chase : EnemyBehaviour.patrol,
      speed: chases ? 95 : 55,
      patrolRange: 96,
      aggroRange: chases ? 260 : 400,
    ),
    HealthComponent(maxHealth: 1),
    TagComponent('enemy'),
    ShadowCaster2DComponent(depth: 6),
    LayerComponent(zOrder: 8),
  ];
  p(Prefabs2D.slime, 'Slime', slime('slime_green', chases: false));
  p(Prefabs2D.emberSlime, 'Ember Slime', slime('slime_ember', chases: true));
  p(Prefabs2D.bat, 'Bat', [
    TransformComponent(),
    SpriteAnimationComponent(atlasPath: 'assets/sprites/bat.json', clip: 'fly'),
    AnimatorComponent(graphPath: 'assets/animators/bat.animator.json', faceVelocity: true),
    // It flies: no gravity, and no ledges to turn at.
    RigidBody2DComponent(
      mass: 0.5,
      gravityScale: 0,
      lockRotation: true,
      layer: CollisionLayers.enemy,
    ),
    Collider2DComponent(size: Vector2(24, 14), showDebugOutline: false),
    VelocityComponent(),
    PatrolEnemyComponent(speed: 80, patrolRange: 140, turnAtLedge: false),
    HealthComponent(maxHealth: 1),
    TagComponent('enemy'),
    ShadowCaster2DComponent(depth: 5),
    LayerComponent(zOrder: 8),
  ]);
  p(Prefabs2D.crate, 'Crate', [
    TransformComponent(),
    SpriteComponent(spritePath: 'assets/sprites/crate.png', pixelArt: true),
    RigidBody2DComponent(mass: 1.2, friction: 0.7, layer: CollisionLayers.prop),
    Collider2DComponent(size: Vector2(32, 32), showDebugOutline: false),
    ShadowCaster2DComponent(depth: 8),
    LayerComponent(zOrder: 3),
  ]);
  // A lantern hangs lit, and lights what is round it.
  p(Prefabs2D.lantern, 'Lantern', [
    TransformComponent(),
    SpriteComponent(spritePath: 'assets/sprites/lantern.png', pixelArt: true),
    Material2DComponent(material: Materials2D.emissive),
    Light2DComponent(
      color: const Color(0xFFFFB863),
      intensity: 2.0,
      radius: 300,
      height: 70,
      castShadows: true,
    ),
    LayerComponent(zOrder: -1),
  ]);
}

/// A prefab instance at ([x], [y]), called [name], with more [overrides]
/// of its root's fields.
Map<String, dynamic> prefabAt(
  String name,
  String path,
  double x,
  double y, {
  String? parent,
  Map<(String, String), Object> overrides = const {},
}) => {
  'name': name,
  'parentName': parent,
  'prefab': PrefabInstance(
    path: path,
    overrides: [
      PrefabOverride(
        target: prefabRoot,
        component: 'TransformComponent',
        field: 'position',
        value: {'x': x, 'y': y, 'z': 0.0},
      ),
      for (final MapEntry(key: (component, field), :value) in overrides.entries)
        PrefabOverride(target: prefabRoot, component: component, field: field, value: value),
    ],
  ).toJson(),
};
