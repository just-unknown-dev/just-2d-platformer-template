// Builds the second 2D level — "Tidewrack Cove", a sea cove at sunset
// whose life is on 2-D skeletons — and writes it as the editor would on
// Save: assets/scenes/cove_2d.scene.json, second in scenes.json, and its
// tile map, assets/maps/cove_2d.map.json.
//
//     flutter test tool/make_cove_level.dart
//
// Run tool/make_cove_tilesets.dart and tool/make_cove_sprites.dart first:
// the level is drawn with their art (and the first level's shared
// materials, timelines and prefabs: tool/make_2d_level.dart writes those).
// The scene is ordinary editor output — open it in the editor and change
// anything; running this again starts it over.
//
// Pip runs left to right through four parts, each showing off part of the
// engine's 2-D bones:
//
// 1. The shore — the lighthouse keeper (a look-at turns its head to Pip, a
//    light rides its lantern bone in a socket, the flame is a flip-book),
//    Rockclaw crabs on the rocks (foot placement sets their legs on the
//    slopes; red and blue skins; their snapping claws are hitboxes the
//    clip shows), a tidepool tentacle (a bendable mesh a chain IK curls
//    toward Pip) and kelp swaying in it.
// 2. The docks — a crane whose two-bone IK arm follows the cargo platform
//    it carries over the water, a ferry raft whose lanterns spring bones
//    swing, gulls on the posts watching Pip go by.
// 3. The tide caves — the light dims, tentacles under a ledge, and a pit
//    of urchins crossed on glowing jellyfish: bouncy platforms whose
//    tentacles trail on spring bones as they bob.
// 4. The lighthouse cliff — crabs on the climb, evening coming on, and the
//    lighthouse, the goal.

import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;

import 'package:flutter/painting.dart' show Alignment, Color, Offset, Rect, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:just_game_engine/just_game_engine.dart';
import 'package:just_platformer_kit/just_platformer_kit.dart';
import 'package:just_2d_platformer_template/game/boot/game_boot.dart';
import 'package:just_2d_platformer_template/game/fx/ambient_particles.dart';
import 'package:just_ui_editor/just_ui_editor.dart';

import 'art/cove_tiles.dart';
import 'art/tile_ids.dart';
import 'level_2d/data_2d.dart';
import 'level_cove/terrain_cove.dart';

const _name = 'cove_2d';
const _scene = 'assets/scenes/$_name.scene.json';
const _map = 'assets/maps/$_name.map.json';

/// A cell, in world units.
const double _t = 32;

/// The level's right edge, in cells.
const _end = 232;

/// Skeleton pixels to a world unit: a half, so a skeleton's art pixel is
/// two world units, like every sprite in the level.
const double _px = 0.5;

/// The skeletons, as tool/make_cove_sprites.dart writes them.
abstract final class _Rigs {
  static const crab = 'assets/skeletons/crab.skeleton2d.json';
  static const tentacle = 'assets/skeletons/tentacle.skeleton2d.json';
  static const kelp = 'assets/skeletons/kelp.skeleton2d.json';
  static const jelly = 'assets/skeletons/jellyfish.skeleton2d.json';
  static const crane = 'assets/skeletons/crane.skeleton2d.json';
  static const lantern = 'assets/skeletons/hanging_lantern.skeleton2d.json';
  static const keeper = 'assets/skeletons/keeper.skeleton2d.json';
  static const gull = 'assets/skeletons/gull.skeleton2d.json';
}

late ComponentDefinitionRegistry _defs;
final _entities = <Map<String, dynamic>>[];
final _terrain = CoveTerrain();

void main() => test('makes $_name', () {
  final world = World()
    ..context.installAll(GameBoot.extensions)
    ..initialize();
  addTearDown(world.dispose);
  _defs = world.context.definitions;

  _setting();
  _shore();
  _docks();
  _caves();
  _cliff();
  File(_map)
    ..createSync(recursive: true)
    ..writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(_terrain.build().toJson())}\n');
  _add('Level Map', [TransformComponent(), LevelMapComponent(mapPath: _map)], first: true);

  final scene = {
    'version': SceneFormat.current,
    'name': _name,
    'mode': '2d',
    'entities': _entities,
    'editor': {'guides': [], 'bookmarks': {}, 'modules': {}, 'designer': 'platformer'},
  };
  File(_scene).writeAsStringSync('${const JsonEncoder.withIndent('  ').convert(scene)}\n');

  // Second in the manifest, after the first level: the one Next level
  // leads to.
  final manifest = File(SceneManifest.path);
  final names = manifest.existsSync() ? SceneManifest.parse(manifest.readAsStringSync()) : <String>[];
  names.remove(_name);
  final first = names.indexOf('platformer_2d');
  names.insert(first < 0 ? names.length : first + 1, _name);
  manifest.writeAsStringSync(SceneManifest.encode(names));
  expect(_entities, isNotEmpty);
});

// ── Helpers ──────────────────────────────────────────────────────────────

void _add(String name, List<Component> components, {String? parent, bool first = false}) {
  final e = {
    'name': name,
    'parentName': parent,
    'components': [for (final c in components) _defs.encode(c)!],
  };
  first ? _entities.insert(0, e) : _entities.add(e);
}

int _count = 0;
String _n(String what) => '$what ${++_count}';

TransformComponent _at(double x, double y, {double angle = 0, double sx = 1, double sy = 1}) =>
    TransformComponent(position: Vector3(x, y, 0), angle: angle, scale: Vector3(sx, sy, 1));

/// The world x of the middle of cell column [cx].
double _cx(num cx) => cx * _t + _t / 2;

/// The world y of the top of row [cy].
double _gy(num cy) => cy * _t;

SpriteComponent _sprite(String name, {bool flipX = false}) =>
    SpriteComponent(spritePath: 'assets/sprites/$name.png', pixelArt: true, flipX: flipX);

/// A picture standing on the ground at column [cx], [h] world units tall.
void _prop(String sprite, num cx, num row, double h, {int z = -4, String? material, bool shadow = false, double dx = 0, bool flip = false}) {
  _add(_n(sprite), [
    _at(_cx(cx) + dx, _gy(row) - h / 2),
    _sprite(sprite, flipX: flip),
    if (material != null) Material2DComponent(material: material),
    if (shadow) ShadowCaster2DComponent(depth: 8),
    LayerComponent(zOrder: z),
  ]);
}

void _coin(double x, double y) => _entities.add(prefabAt(_n('Coin'), Prefabs2D.coin, x, y));

/// Coins in an arc from ([x0], [y]) to ([x1], [y]), [rise] high.
void _arc(double x0, double x1, double y, int n, {double rise = 48}) {
  for (var i = 0; i < n; i++) {
    final t = n == 1 ? 0.5 : i / (n - 1);
    _coin(x0 + (x1 - x0) * t, y - math.sin(t * math.pi) * rise);
  }
}

void _gem(double x, double y) => _entities.add(prefabAt(_n('Gem'), Prefabs2D.gem, x, y));

void _crate(num cx, int row, {int stack = 0}) =>
    _entities.add(prefabAt(_n('Crate'), Prefabs2D.crate, _cx(cx), _gy(row) - 16 - stack * 32));

void _lantern(double x, double y) => _entities.add(prefabAt(_n('Lantern'), Prefabs2D.lantern, x, y));

void _sign(num cx, int row, String text) {
  final name = _n('Sign');
  _add(name, [
    _at(_cx(cx), _gy(row) - 16),
    _sprite('sign'),
    LayerComponent(zOrder: -3),
  ]);
  _add('$name text', [
    _at(_cx(cx), _gy(row) - 58),
    UiTextComponent(
      text: text,
      style: const UiTextStyle(
        size: 13,
        color: Color(0xFFFFFFFF),
        outline: UiTextOutline(color: Color(0xFF1E1A2B), width: 3),
      ),
      size: const Size(240, 24),
    ),
    LayerComponent(zOrder: 30),
  ]);
}

void _checkpoint(num cx, int row) {
  final x = _cx(cx), ground = _gy(row);
  _add(_n('Checkpoint'), [
    _at(x, ground - 32),
    SpriteAnimationComponent(atlasPath: 'assets/sprites/checkpoint.json', clip: 'off'),
    CheckpointComponent(respawnPosition: Vector3(x, ground - 24, 0), radius: 56),
    ShadowCaster2DComponent(depth: 8),
    LayerComponent(zOrder: -1),
  ]);
}

/// A moving platform: a sprite on a kinematic body following [points].
void _mover(String sprite, List<Offset> points, {double speed = 90, PlatformLoopMode mode = PlatformLoopMode.pingPong, double pause = 0.5, String? name, double width = 96, int z = 4}) {
  _add(name ?? _n('Moving Platform'), [
    _at(points.first.dx, points.first.dy),
    _sprite(sprite),
    RigidBody2DComponent(bodyType: Body2DType.kinematic, friction: 0.9),
    Collider2DComponent(size: Vector2(width, 14), offset: const Offset(0, -3), showDebugOutline: false),
    VelocityComponent(),
    PlatformComponent(),
    MovingPlatform2DComponent(waypoints: points, speed: speed, loopMode: mode, pauseSeconds: pause),
    ShadowCaster2DComponent(depth: 6),
    LayerComponent(zOrder: z),
  ]);
}

void _particles(AmbientParticleKind kind, double x, double y, double w, double h, {double density = 1, int z = 20, String layer = 'main'}) {
  _add(_n('Particles'), [
    _at(x, y),
    AmbientParticles2DComponent(kind: kind, width: w, height: h, density: density),
    LayerComponent(layerId: layer, layer: layer == 'main' ? LevelLayers.main : LevelLayers.foreground, zOrder: z),
  ]);
}

void _light(String name, double x, double y, int color, {double intensity = 1.6, double radius = 220, double height = 60, bool shadows = true}) {
  _add(name, [
    _at(x, y),
    Light2DComponent(color: Color(color), intensity: intensity, radius: radius, height: height, castShadows: shadows),
  ]);
}

/// A crystal cluster with its glow and light, standing on row [row].
void _crystal(num cx, int row, {bool pink = false}) {
  final h = pink ? 32.0 : 44.0;
  _add(_n(pink ? 'Pink Crystal' : 'Crystal'), [
    _at(_cx(cx), _gy(row) - h / 2),
    _sprite(pink ? 'crystal_pink' : 'crystal_blue'),
    Material2DComponent(material: Materials2D.crystal),
    Light2DComponent(color: Color(pink ? 0xFFFF86D2 : 0xFF6FD8FF), intensity: 1.8, radius: pink ? 200 : 260, height: 40, castShadows: true),
    LayerComponent(zOrder: -3),
  ]);
}

/// Copies of a wide picture end to end, parallax [f] — enough to fill the
/// view while the camera goes from [fromX] to [toX] (world x).
void _band(String sprite, double w, double h, double y, double f, double fy, {required double fromX, required double toX, int? below, int layer = -980, String? material, double camStart = 480}) {
  final left = camStart + f * (fromX - camStart) - 700;
  final right = camStart + f * (toX - camStart) + 700;
  if (below != null) {
    _add(_n('$sprite fill'), [
      _at((left + right) / 2, y + h / 2 + 600 - 1),
      Rectangle2DComponent(width: right - left + w, height: 1200, fillStyle: ShapePaintStyle(color: Color(below))),
      if (material != null) Material2DComponent(material: material),
      ParallaxRectComponent(scrollFactorX: f, scrollFactorY: fy),
      LayerComponent(layerId: 'background', layer: layer),
    ]);
  }
  for (var x = left; x < right; x += w) {
    _add(_n(sprite), [
      _at(x + w / 2, y),
      _sprite(sprite),
      if (material != null) Material2DComponent(material: material),
      ParallaxRectComponent(scrollFactorX: f, scrollFactorY: fy),
      LayerComponent(layerId: 'background', layer: layer),
    ]);
  }
}

// ── The cove's skeletons ─────────────────────────────────────────────────

/// A Rockclaw crab standing on row [row] at column [cx]: it scuttles, snips
/// at Pip with the hitboxes on its claws, and its feet find the rocks —
/// the left legs bend one way and the right the other, so the right feet
/// are placed by a child of its own.
void _crab(num cx, int row, {bool blue = false, double range = 80}) {
  final name = _n(blue ? 'Blue Crab' : 'Crab');
  final x = _cx(cx), y = _gy(row) - 12;
  _add(name, [
    _at(x, y),
    Skeleton2DComponent(skeleton: _Rigs.crab, skin: blue ? 'default, blue' : '', scale: _px, pixelArt: true, zOrder: 8),
    AnimatorComponent(graphPath: 'assets/animators/crab.animator.json', faceVelocity: true),
    RigidBody2DComponent(mass: 2, friction: 0.2, lockRotation: true, layer: CollisionLayers.enemy),
    Collider2DComponent(size: Vector2(40, 24), showDebugOutline: false),
    VelocityComponent(),
    PatrolEnemyComponent(speed: blue ? 60 : 45, patrolRange: range, aggroRange: 0),
    HealthComponent(maxHealth: 1),
    TagComponent('enemy'),
    FootPlacement2DComponent(feet: const ['footL1', 'footL2'], hips: 'body', probeUp: 8, probeDown: 12, maxDrop: 5, bendPositive: false),
    ShadowCaster2DComponent(depth: 8),
    LayerComponent(zOrder: 8),
  ]);
  _add('$name right feet', [
    _at(x, y),
    FootPlacement2DComponent(feet: const ['footR1', 'footR2'], probeUp: 8, probeDown: 12, maxDrop: 5, bendPositive: true),
  ], parent: name);
}

/// A tentacle growing from row [row] (a pool's bed) at column [cx]: it
/// sways, and curls toward the nearest player as they come near — its
/// animator's `reach` (the game's `playerNear` binding) is its chain IK's
/// weight. Its tip stings (a hitbox).
void _tentacle(num cx, num row, {double reach = 0.7}) {
  _add(_n('Tentacle'), [
    _at(_cx(cx), _gy(row)),
    Skeleton2DComponent(skeleton: _Rigs.tentacle, scale: _px, pixelArt: true, zOrder: -1),
    AnimatorComponent(graphPath: 'assets/animators/tentacle.animator.json'),
    ChainIK2DComponent(rootBone: 't2', tipBone: 't8', target: const EntityTarget.tag('player'), weight: reach, weightParam: 'reach'),
    LayerComponent(zOrder: -1),
  ]);
}

/// Kelp growing from row [row] at column [cx], a bendable blade swaying.
void _kelp(num cx, num row, {double speed = 1, bool flip = false, double size = 1, int z = -2}) {
  _add(_n('Kelp'), [
    _at(_cx(cx), _gy(row)),
    Skeleton2DComponent(skeleton: _Rigs.kelp, clip: 'sway', speed: speed, flipX: flip, scale: _px / size, pixelArt: true, zOrder: z),
    LayerComponent(zOrder: z),
  ]);
}

/// A jellyfish at column [cx], height [y]: a bouncy platform bobbing [bob]
/// up and down, glowing, its tentacles trailing on spring bones.
void _jelly(num cx, double y, {double bob = 20, double speed = 24, double bounce = 1100}) {
  final x = _cx(cx);
  _add(_n('Jellyfish'), [
    _at(x, y),
    Skeleton2DComponent(skeleton: _Rigs.jelly, clip: 'pulse', scale: _px, pixelArt: true, zOrder: 4),
    Material2DComponent(material: Materials2D.emissive),
    RigidBody2DComponent(bodyType: Body2DType.kinematic, friction: 0.9),
    Collider2DComponent(size: Vector2(44, 12), offset: const Offset(0, -13), showDebugOutline: false),
    VelocityComponent(),
    PlatformComponent(kind: PlatformKind.bouncy, bounceImpulse: bounce),
    MovingPlatform2DComponent(waypoints: [Offset(x, y), Offset(x, y - bob)], speed: speed, pauseSeconds: 0.15),
    SpringBones2DComponent(chains: const ['tA1', 'tB1', 'tC1', 'tD1'], stiffness: 0.12, drag: 0.18, gravity: 260),
    Light2DComponent(color: const Color(0xFFFF8AD8), intensity: 1.4, radius: 190, height: 50, castShadows: false),
    LayerComponent(zOrder: 4),
  ]);
}

/// A lantern hanging from ([x], [y]) on a chain spring bones swing, a light
/// in a socket on its lantern bone; under [parent] when given, so it rides
/// (and swings with) whatever that is.
void _hangingLantern(String name, double x, double y, {String? parent}) {
  _add(name, [
    _at(x, y),
    Skeleton2DComponent(skeleton: _Rigs.lantern, scale: _px, pixelArt: true, zOrder: 5),
    SpringBones2DComponent(chains: const ['c1'], stiffness: 0.05, drag: 0.1, gravity: 900),
    LayerComponent(zOrder: 5),
  ], parent: parent);
  _add('$name light', [
    _at(x, y + 60),
    Socket2DComponent(bone: 'lamp'),
    Light2DComponent(color: const Color(0xFFFFC870), intensity: 0.7, radius: 120, height: 40, castShadows: false),
  ], parent: name);
}

/// A gull standing at ([x], [y]), watching the nearest player.
void _gull(double x, double y, {bool flip = false}) {
  _add(_n('Gull'), [
    _at(x, y),
    Skeleton2DComponent(skeleton: _Rigs.gull, clip: 'idle', flipX: flip, scale: _px, pixelArt: true, zOrder: 6),
    LookAt2DComponent(bones: const ['neck', 'head'], target: const EntityTarget.tag('player'), clampDegrees: 45),
    LayerComponent(zOrder: 6),
  ]);
}

/// A pier post standing in the water with its top at row [row].
void _post(num cx, int row, {bool gull = false}) {
  _add(_n('Pier Post'), [
    _at(_cx(cx), _gy(row) + 48),
    _sprite('pier_post'),
    LayerComponent(zOrder: -5),
  ]);
  if (gull) _gull(_cx(cx), _gy(row) - 2, flip: cx.round().isOdd);
}

// ── The setting: light, sky, camera, bounds, music ───────────────────────

void _setting() {
  _add('Lighting', [Lighting2DComponent(ambient: const Color(dayAmbient), ambientIntensity: 1, shadowSoftness: 0.4)]);
  _add('Screen Grade', [ScreenMaterialComponent(material: Materials2D.vignette)]);
  _add('Music', [AudioStreamComponent(path: 'assets/audio/music.wav', volume: 0.3)]);

  _add('LevelBounds', [
    TransformComponent(),
    LevelBoundsComponent(bounds: const Rect.fromLTWH(0, -1200, _end * _t, 1552), killPlaneY: 520),
  ]);
  _add('PlayerSpawn', [_at(_cx(4), _gy(0) - 24), SpawnComponent(), LayerComponent()]);
  _add('Players', [
    TransformComponent(),
    CameraTargetGroupComponent(members: [CameraGroupMember(target: const EntityTarget.tag('player'), radius: 40)]),
  ]);
  _add('MainCamera', [
    _at(_cx(4), _gy(0) - 80),
    VirtualCameraComponent(follow: const EntityTarget.name('Players'), zoom: 2),
    CameraFramingComponent(
      screenY: 0.12,
      deadZoneWidth: 0.1,
      deadZoneHeight: 0.02,
      softZoneWidth: 0.7,
      softZoneHeight: 0.9,
      dampingX: 0.35,
      dampingY: 0.4,
      lookaheadTime: 0.25,
    ),
    CameraPlatformSnapComponent(jumpRoom: 0.45, fallDamping: 0.12),
    CameraConfinerComponent(boundsName: 'LevelBounds'),
    CameraGroupFramingComponent(padding: 0.3, minZoom: 1.3, maxZoom: 2),
    CameraImpulseListenerComponent(),
  ]);

  // A sunset sky, pinned to the camera, the sun low over the sea.
  _add('Sky', [
    _at(480, -300),
    Rectangle2DComponent(
      width: 2600,
      height: 1800,
      fillStyle: const ShapePaintStyle(
        color: Color(0xFFFFFFFF),
        gradient: ShapeGradient.linear(
          colors: [Color(0xFF34407E), Color(0xFF8A68B0), Color(0xFFF0947C), Color(0xFFFFD08E)],
          stops: [0.0, 0.4, 0.64, 0.78],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
    ),
    Material2DComponent(material: Materials2D.emissive),
    ParallaxRectComponent(scrollFactorX: 0, scrollFactorY: 0),
    LayerComponent(layerId: 'background', layer: -1000),
  ]);
  _add('Sun', [
    _at(820, -170),
    Circle2DComponent(
      radius: 120,
      // A glow, no outline (a circle's default is a faint white ring).
      strokeStyle: const ShapePaintStyle(color: Color(0x00000000)),
      strokeWidth: 0,
      fillStyle: const ShapePaintStyle(
        color: Color(0xFFFFFFFF),
        gradient: ShapeGradient.radial(
          colors: [Color(0xFFFFF0C0), Color(0x88FFC890), Color(0x00FFB080)],
          stops: [0.0, 0.32, 1.0],
        ),
      ),
    ),
    Material2DComponent(material: Materials2D.emissive),
    ParallaxRectComponent(scrollFactorX: 0.02, scrollFactorY: 0.02),
    LayerComponent(layerId: 'background', layer: -995),
  ]);
  final rng = math.Random(11);
  for (var i = 0; i < 14; i++) {
    _add(_n('Cloud'), [
      _at(200.0 + i * 220 + rng.nextDouble() * 80, -540 + rng.nextDouble() * 220),
      _sprite('cloud_${1 + i % 3}', flipX: i.isOdd),
      Material2DComponent(material: Materials2D.emissive),
      ParallaxRectComponent(scrollFactorX: 0.12 + (i % 3) * 0.03, scrollFactorY: 0.05),
      LayerComponent(layerId: 'background', layer: -990),
    ]);
  }
  const level = _end * _t;
  // Headlands far off on the horizon, the sea all the way, dunes along
  // the shore and the cliff. Lit from within: the cave's dark and the
  // evening leave them as they are.
  // The sea's horizon is its top row; the headlands stand on it (their
  // foot just below), so both move up and down alike.
  const horizon = -110.0;
  _band('cove_cliffs', 512, 160, horizon + 4 - 80, 0.05, 0.06, fromX: 480, toX: level, layer: -985, material: Materials2D.emissive);
  _band('cove_sea', 512, 128, horizon + 64, 0.08, 0.06, fromX: 480, toX: level, below: CovePal.seaAbyss, layer: -980, material: Materials2D.emissive);
  _band('cove_dunes', 512, 112, -20, 0.3, 0.2, fromX: 480, toX: level, below: CovePal.duneDeep, layer: -970);
}

// ── 1. The shore (columns 0-59) ──────────────────────────────────────────

void _shore() {
  final t = _terrain;
  t.fill(-4, 1, -36); // the wall at the left edge
  t.fill(2, 18, 0);
  t.slope(19, -1, ShoreTiles.gentleUpLow);
  t.slope(20, -1, ShoreTiles.gentleUpHigh);
  t.fill(21, 26, -1);
  // Rocks the crabs walk over: up, along, down.
  t.slope(27, -2, ShoreTiles.slopeUp);
  t.fill(28, 31, -2);
  t.slope(32, -2, ShoreTiles.slopeDown);
  t.slope(33, -1, ShoreTiles.slopeDown);
  t.fill(34, 35, 0);
  // The tidepool.
  t.fill(36, 41, 3);
  t.pool(36, 41, 0, 2);
  t.fill(42, 59, 0);
  t.ledge(46, 49, -4);
  for (final (x, tile) in [
    (3, ShoreTiles.shellA), (7, ShoreTiles.seagrassA), (11, ShoreTiles.pebbles), (14, ShoreTiles.starfish),
    (17, ShoreTiles.seagrassB), (22, ShoreTiles.rock), (24, ShoreTiles.shellB), (29, ShoreTiles.seagrassA),
    (35, ShoreTiles.pebbles), (43, ShoreTiles.driftwood), (45, ShoreTiles.seagrassB), (51, ShoreTiles.shellA),
    (54, ShoreTiles.seagrassA), (57, ShoreTiles.starfish),
  ]) {
    t.deco(x, t.surface(x) - 1, tile);
  }

  _prop('shack', 6, 0, 104, z: -6, shadow: true);
  _keeper(10, 0);
  _sign(13, 0, 'Tidewrack Cove  →');
  _prop('rowboat', 16, 0, 36, z: -4, flip: true);
  _prop('rope_coil', 17.5, 0, 16, z: -3);

  _arc(_cx(20), _cx(26), _gy(-1) - 40, 5, rise: 24);
  _arc(_cx(28), _cx(31), _gy(-2) - 40, 4, rise: 16);
  _arc(_cx(36), _cx(41), _gy(0) - 70, 5, rise: 44);
  _gem(_cx(47.5), _gy(-4) - 28);
  _arc(_cx(51), _cx(56), _gy(0) - 40, 5, rise: 20);

  _crab(23, -1, range: 64);
  _crab(29.5, -2, range: 40);
  _crab(52, 0, blue: true, range: 96);

  // The tidepool: kelp and a tentacle that reaches for whoever jumps it.
  // Rooted under the surface (the bed is row 3), standing well out of it.
  _kelp(36.4, 2.4, speed: 0.9);
  _kelp(37.2, 2.6, speed: 1.15, flip: true, size: 1.2);
  _tentacle(38.8, 1.6);
  _kelp(40.6, 2.4, speed: 1.05, size: 1.1);
  _sign(34, 0, 'Mind the tidepool!');

  _prop('barrel', 44, 0, 32, z: -3);
  _prop('barrel', 44.6, 0, 32, z: -4, dx: 6);
  _crate(57, 0);
  _crate(58, 0);
  _crate(58, 0, stack: 1);
  _post(59, 0, gull: true);

  _particles(AmbientParticleKind.mist, _cx(30), _gy(0) - 60, 1500, 120, density: 0.5);
  _particles(AmbientParticleKind.sparkles, _cx(38.5), _gy(0) - 10, 200, 20, density: 0.6);
  _checkpoint(55, 0);
}

/// The lighthouse keeper standing on row [row] at column [cx]: a look-at
/// turns its head toward Pip, its lantern swings, a light rides the
/// lantern bone in a socket.
void _keeper(num cx, int row) {
  final x = _cx(cx), y = _gy(row);
  _add('Keeper', [
    _at(x, y),
    Skeleton2DComponent(skeleton: _Rigs.keeper, clip: 'idle', scale: _px, pixelArt: true, zOrder: -2),
    LookAt2DComponent(bones: const ['head'], target: const EntityTarget.tag('player'), clampDegrees: 30),
    ShadowCaster2DComponent(depth: 8),
    LayerComponent(zOrder: -2),
  ]);
  _add('Keeper Lantern Light', [
    _at(x + 24, y - 30),
    Socket2DComponent(bone: 'lamp'),
    Light2DComponent(color: const Color(0xFFFFC870), intensity: 1.4, radius: 200, height: 50, castShadows: false),
  ], parent: 'Keeper');
  _particles(AmbientParticleKind.embers, x + 24, y - 40, 20, 10, density: 0.3);
}

// ── 2. The docks (columns 60-123) ────────────────────────────────────────

void _docks() {
  final t = _terrain;
  // The sea under the docks, and three piers over it.
  t.fill(60, 115, 5);
  t.pool(60, 115, 1, 4);
  t.ledge(60, 73, 0);
  t.ledge(82, 93, 0);
  t.ledge(102, 115, 0);
  t.fill(116, 123, 0);
  // The tide caves' mouth: rock hanging over the way in.
  t.fill(121, 123, -40, -7);
  t.deco(118, -1, ShoreTiles.seagrassB);
  t.deco(121, -1, ShoreTiles.shellB);

  for (final cx in [61, 65, 69, 73, 82, 86, 90, 93, 102, 106, 110, 114]) {
    _post(cx, 0, gull: cx == 65 || cx == 90 || cx == 110);
  }
  _prop('fish_net', 67, 0, 60, z: -6);
  _prop('buoy', 64.5, 0, 44, z: -3);
  _prop('barrel', 70, 0, 32, z: -3);
  _sign(62, 0, 'Ride the crane  →');

  // The crane on the first pier carries a platform over the gap; its arm
  // follows the platform by IK.
  _crane(72, Offset(74 * _t + 48, 10), Offset(82 * _t - 48, 10));
  _arc(_cx(75), _cx(80), _gy(0) - 90, 5, rise: 30);

  _crab(88, 0, range: 96);
  _prop('rope_coil', 84, 0, 16, z: -3);
  _crate(92, 0);

  // A ferry raft over the next gap, a lantern on a pole at each end that
  // swings as the raft starts and stops.
  _ferry(Offset(94 * _t + 48, 10), Offset(102 * _t - 48, 10));
  _arc(_cx(95), _cx(100), _gy(0) - 80, 5, rise: 30);
  _gem(_cx(98), _gy(-7));

  _crab(108, 0, blue: true, range: 96);
  _prop('barrel', 104, 0, 32, z: -3);
  _prop('buoy', 113, 0, 44, z: -3);
  _arc(_cx(117), _cx(122), _gy(0) - 40, 4, rise: 16);
  _particles(AmbientParticleKind.spray, _cx(92), _gy(1) - 4, 1800, 10, density: 0.6, layer: 'foreground', z: 5);
  _checkpoint(120, 0);
}

/// The dock crane: its mast at column [mastCx] on the pier, a cargo platform
/// going between [from] and [to], the hook hung over it, the rope between.
/// The crane's arm bends (two-bone IK) to keep its end on the hook.
void _crane(num mastCx, Offset from, Offset to) {
  const cargo = 'Crane Cargo', hook = 72.0;
  _mover('platform_wood', [from, to], name: cargo, speed: 60, pause: 1.2);
  _add('Crane Rope', [
    _at(from.dx, from.dy - 6 - (hook - 6) / 2),
    Rectangle2DComponent(width: 3, height: hook - 6, fillStyle: const ShapePaintStyle(color: Color(0xFFD9B77E))),
    LayerComponent(zOrder: 3),
  ], parent: cargo);
  _add('Crane Hook', [_at(from.dx, from.dy - hook)], parent: cargo);
  _add('Crane', [
    _at(_cx(mastCx), _gy(0)),
    Skeleton2DComponent(skeleton: _Rigs.crane, clip: 'idle', scale: _px, pixelArt: true, zOrder: -3),
    TwoBoneIK2DComponent(bone: 'jib', target: const EntityTarget.name('Crane Hook')),
    LayerComponent(zOrder: -3),
  ]);
}

/// The ferry raft between [from] and [to], a lantern on a pole at each end.
void _ferry(Offset from, Offset to) {
  const raft = 'Ferry Raft';
  _mover('platform_wood', [from, to], name: raft, speed: 80, pause: 0.9);
  for (final (side, dx) in [('L', -40.0), ('R', 40.0)]) {
    final x = from.dx + dx, top = from.dy - 96;
    _add('Ferry Pole $side', [
      _at(x, from.dy - 48),
      Rectangle2DComponent(width: 4, height: 92, fillStyle: const ShapePaintStyle(color: Color(0xFF74492E))),
      LayerComponent(zOrder: 3),
    ], parent: raft);
    _add('Ferry Arm $side', [
      _at(x - dx * 0.2, top),
      Rectangle2DComponent(width: 18, height: 4, fillStyle: const ShapePaintStyle(color: Color(0xFF74492E))),
      LayerComponent(zOrder: 3),
    ], parent: raft);
    _hangingLantern('Ferry Lantern $side', x - dx * 0.4, top + 2, parent: raft);
  }
}

// ── 3. The tide caves (columns 124-175) ──────────────────────────────────

void _caves() {
  final t = _terrain;
  // Rock overhead the whole way, higher over the jellyfish pit.
  t.fill(124, 175, -40, -9);
  t.carve(142, 158, -16, -9);
  t.fill(124, 130, 0);
  // A pool with tentacles; a ledge over it for the careful.
  t.fill(131, 137, 3);
  t.pool(131, 137, 0, 2);
  t.ledge(132, 136, -4);
  t.fill(138, 141, 0);
  // The pit: urchins below, jellyfish to cross on.
  t.fill(142, 158, 2);
  t.spikes(142, 158, 1);
  t.fill(159, 175, 0);
  // The back wall reaches down into the pools and the pit.
  t.wall(124, 175, -16, 3);
  for (final x in [126, 129, 139, 160, 164, 168, 172]) {
    t.deco(x, -8, CaveTiles.mossHang);
  }
  for (final (x, tile) in [(125, CaveTiles.pebbles), (128, CaveTiles.shrooms), (140, CaveTiles.glowMoss), (161, CaveTiles.pebbles), (166, CaveTiles.shrooms), (170, CaveTiles.glowMoss)]) {
    t.deco(x, t.surface(x) - 1, tile);
  }

  // The light dims inside.
  _add('Cave Mood', [TimelinePlayerComponent(timelinePath: Timelines2D.caveMood)]);
  _add('Cave Trigger', [
    _at(_cx(150), _gy(-6)),
    TimelineTriggerComponent(
      width: 50 * _t,
      height: 600,
      playerName: 'Cave Mood',
      enterAction: TimelineTriggerAction.play,
      exitAction: TimelineTriggerAction.reverse,
    ),
  ]);

  _crystal(125, 0);
  _lantern(_cx(130), _gy(-1) - 40);
  _tentacle(132.6, 1.6, reach: 0.75);
  _tentacle(135.6, 1.6, reach: 0.75);
  _arc(_cx(131), _cx(137), _gy(0) - 60, 5, rise: 30);
  _arc(_cx(132), _cx(136), _gy(-4) - 40, 4, rise: 12);
  _crystal(139, 0, pink: true);
  _checkpoint(140, 0);

  // The jellyfish pit, and a camera that pulls back to show it.
  for (final (cx, lift, speed) in [(145, 0.0, 22.0), (150, 1.0, 27.0), (155, 0.5, 24.0)]) {
    _jelly(cx, _gy(-1) - lift * 24, speed: speed);
  }
  _arc(_cx(144), _cx(149), _gy(-7), 5, rise: 40);
  _arc(_cx(151), _cx(156), _gy(-7), 5, rise: 40);
  _gem(_cx(150), _gy(-13));
  _add('Pit Camera', [
    _at(_cx(150), _gy(-6)),
    ...PlatformerCamera.zone(size: const Size(19 * 32, 18 * 32), zoom: 1.4, priority: 1),
    CameraConfinerComponent(boundsName: 'LevelBounds'),
  ]);
  _particles(AmbientParticleKind.drips, _cx(150), _gy(-16) + 4, 500, 4, density: 1.2);
  _particles(AmbientParticleKind.mist, _cx(150), _gy(0), 520, 60, density: 0.8);

  _crystal(162, 0);
  _crab(165, 0, blue: true, range: 80);
  _crystal(169, 0, pink: true);
  _arc(_cx(160), _cx(166), _gy(0) - 40, 5, rise: 18);
  _lantern(_cx(172), _gy(-1) - 40);
  _particles(AmbientParticleKind.drips, _cx(134), _gy(-9) + 4, 300, 4, density: 1);
}

// ── 4. The lighthouse cliff (columns 176-231) ────────────────────────────

void _cliff() {
  final t = _terrain;
  t.fill(176, 181, 0);
  t.slope(182, -1, ShoreTiles.slopeUp);
  t.fill(183, 184, -1);
  t.slope(185, -2, ShoreTiles.slopeUp);
  t.fill(186, 193, -2);
  t.ledge(190, 193, -5);
  t.fill(194, 199, -6);
  t.slope(200, -7, ShoreTiles.gentleUpLow);
  t.slope(201, -7, ShoreTiles.gentleUpHigh);
  t.fill(202, 211, -7);
  t.ledge(208, 211, -10);
  t.fill(212, _end - 1, -12);
  t.fill(_end - 3, _end + 3, -40); // the wall at the right edge
  for (final (x, tile) in [
    (178, ShoreTiles.seagrassA), (180, ShoreTiles.pebbles), (184, ShoreTiles.shellB), (187, ShoreTiles.rock),
    (195, ShoreTiles.seagrassB), (198, ShoreTiles.shellA), (204, ShoreTiles.seagrassA), (206, ShoreTiles.pebbles),
    (213, ShoreTiles.seagrassB), (216, ShoreTiles.rock), (219, ShoreTiles.seagrassA), (228, ShoreTiles.shellA),
  ]) {
    t.deco(x, t.surface(x) - 1, tile);
  }

  _sign(178, 0, 'The lighthouse  ↑');
  _crab(188, -2, range: 56);
  _arc(_cx(190), _cx(193), _gy(-5) - 40, 4, rise: 16);
  _gull(_cx(196), _gy(-6));
  _crab(205, -7, blue: true, range: 72);
  _arc(_cx(202), _cx(207), _gy(-7) - 40, 5, rise: 20);
  _arc(_cx(208), _cx(211), _gy(-10) - 40, 4, rise: 16);
  _checkpoint(197, -6);
  _crab(218, -12, range: 112);
  _gull(_cx(214), _gy(-12), flip: true);
  _prop('barrel', 222, -12, 32, z: -3);
  _prop('rope_coil', 223.5, -12, 16, z: -3);

  // The evening comes on up here.
  _add('Dusk', [TimelinePlayerComponent(timelinePath: Timelines2D.dusk)]);
  _add('Dusk Trigger', [
    _at(_cx(215), _gy(-14)),
    TimelineTriggerComponent(
      width: 36 * _t,
      height: 900,
      playerName: 'Dusk',
      enterAction: TimelineTriggerAction.play,
      exitAction: TimelineTriggerAction.reverse,
    ),
  ]);

  // The lighthouse: the goal at its door, its lamp lit.
  final lx = _cx(226), ground = _gy(-12);
  _add('Lighthouse', [
    _at(lx, ground - 120),
    _sprite('lighthouse'),
    ShadowCaster2DComponent(depth: 14),
    LayerComponent(zOrder: -4),
  ]);
  _light('Lighthouse Lamp', lx, ground - 212, 0xFFFFE6A0, intensity: 2.2, radius: 420, height: 90, shadows: false);
  _gull(lx + 22, ground - 186, flip: true);
  _particles(AmbientParticleKind.sparkles, lx, ground - 40, 60, 80, density: 1);
  _add('Goal', [
    _at(lx, ground - 40),
    RigidBody2DComponent(bodyType: Body2DType.static, isSensor: true),
    Collider2DComponent(size: Vector2(40, 80), showDebugOutline: false),
    GoalComponent(),
  ]);
  _add('Lighthouse Camera', [
    _at(lx - 120, ground - 160),
    ...PlatformerCamera.zone(size: const Size(14 * 32, 16 * 32), zoom: 1.5, priority: 2),
    CameraConfinerComponent(boundsName: 'LevelBounds'),
  ]);
  _particles(AmbientParticleKind.fireflies, _cx(220), ground - 140, 600, 240, density: 0.8);
}
