// Builds the 2D platformer — "Mossfall Ruins" — and writes it as the editor
// would on Save: assets/scenes/platformer_2d.scene.json, first in
// scenes.json, and its tile map, assets/maps/platformer_2d.map.json. Also
// writes the level's materials, timelines, prefabs, collision layers and
// tags (tool/level_2d/data_2d.dart).
//
//     flutter test tool/make_2d_level.dart
//
// Run tool/make_2d_tilesets.dart and tool/make_2d_sprites.dart first: the
// level is drawn with their art. The scene is ordinary editor output —
// open it in the editor and change anything; running this again starts it
// over.
//
// Pip runs left to right through five parts, each showing off part of the
// engine's 2D side:
//
// 1. The meadow — blob-terrain tiles, slopes, one-way planks, a spring,
//    spikes, slimes, crates, parallax hills and clouds, pollen and leaves.
// 2. The river and the mill — a rope bridge of hinged planks, a seesaw, a
//    waterwheel turned by a motor (its paddles fixed to it), a moving
//    platform, animated water with a wave material, a scrolling waterfall,
//    spray, a whirr heard where the wheel is.
// 3. The crystal cave — the daylight dims (a timeline on the Lighting2D,
//    started by a trigger), normal-mapped rock and wall lit by crystals and
//    lanterns that cast shadows, a crumbling bridge over spikes, bats,
//    bounce mushrooms, a cavern the camera pulls back to show (a camera
//    zone), a lift, an underground lake, drips.
// 4. The ruins — rigged stone golems (2-D skeletons with foot placement,
//    spring-bone vines and a slam that shakes the camera), stairs, stone
//    platforms on a looped path, a temple with crumbling bricks and torches.
// 5. The summit — swings on ropes (distance joints) over a chasm, dusk
//    coming on, and the shrine: a cut to it as you arrive (a timeline's
//    camera shot), its portal glowing, the goal.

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

import 'art/tile_ids.dart';
import 'level_2d/data_2d.dart';
import 'level_2d/terrain_2d.dart';

const _name = 'platformer_2d';
const _scene = 'assets/scenes/$_name.scene.json';

/// The level's tile map, in a file of its own: the Level Designer edits it
/// there and saves it back.
const _map = 'assets/maps/$_name.map.json';

/// A cell, in world units.
const double _t = 32;

/// The level's right edge, in cells.
const _end = 288;

late ComponentDefinitionRegistry _defs;
final _entities = <Map<String, dynamic>>[];
final _terrain = Terrain();

void main() => test('makes $_name', () {
  final world = World()
    ..context.installAll(GameBoot.extensions)
    ..initialize();
  addTearDown(world.dispose);
  _defs = world.context.definitions;

  writeMaterials();
  writeTimelines();
  writeProject();
  writePrefabs(_defs);

  _setting();
  _meadow();
  _river();
  _cave();
  _ruins();
  _summit();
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

  final manifest = File(SceneManifest.path);
  final names = manifest.existsSync() ? SceneManifest.parse(manifest.readAsStringSync()) : <String>[];
  names
    ..remove(_name)
    ..insert(0, _name);
  manifest.writeAsStringSync(SceneManifest.encode(names));
  expect(_entities, isNotEmpty);
});

// ── Helpers ──────────────────────────────────────────────────────────────

/// Adds an entity; [first] puts it at the front (parents before children).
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
void _prop(String sprite, num cx, int row, double h, {int z = -4, String? material, bool shadow = false, double dx = 0}) {
  _add(_n(sprite), [
    _at(_cx(cx) + dx, _gy(row) - h / 2),
    _sprite(sprite),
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

void _slime(num cx, int row, {bool ember = false, double range = 96}) => _entities.add(
  prefabAt(
    _n(ember ? 'Ember Slime' : 'Slime'),
    ember ? Prefabs2D.emberSlime : Prefabs2D.slime,
    _cx(cx),
    _gy(row) - 12,
    overrides: {('PatrolEnemyComponent', 'patrolRange'): range},
  ),
);

void _bat(num cx, double y, {double range = 140}) => _entities.add(
  prefabAt(_n('Bat'), Prefabs2D.bat, _cx(cx), y, overrides: {('PatrolEnemyComponent', 'patrolRange'): range}),
);

void _crate(num cx, int row, {int stack = 0}) =>
    _entities.add(prefabAt(_n('Crate'), Prefabs2D.crate, _cx(cx), _gy(row) - 16 - stack * 32));

void _lantern(double x, double y) => _entities.add(prefabAt(_n('Lantern'), Prefabs2D.lantern, x, y));

/// A sign at column [cx] on row [row], and words over it.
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
      size: const Size(220, 24),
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
  final w = width;
  _add(name ?? _n('Moving Platform'), [
    _at(points.first.dx, points.first.dy),
    _sprite(sprite),
    RigidBody2DComponent(bodyType: Body2DType.kinematic, friction: 0.9),
    Collider2DComponent(size: Vector2(w, 14), offset: const Offset(0, -3), showDebugOutline: false),
    VelocityComponent(),
    PlatformComponent(),
    MovingPlatform2DComponent(waypoints: points, speed: speed, loopMode: mode, pauseSeconds: pause),
    ShadowCaster2DComponent(depth: 6),
    LayerComponent(zOrder: z),
  ]);
}

/// Ambient particles over an area.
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
  final sprite = pink ? 'crystal_pink' : 'crystal_blue';
  final h = pink ? 32.0 : 44.0;
  final name = _n(pink ? 'Pink Crystal' : 'Crystal');
  _add(name, [
    _at(_cx(cx), _gy(row) - h / 2),
    _sprite(sprite),
    Material2DComponent(material: Materials2D.crystal),
    Light2DComponent(
      color: Color(pink ? 0xFFFF86D2 : 0xFF6FD8FF),
      intensity: 1.8,
      radius: pink ? 200 : 260,
      height: 40,
      castShadows: true,
    ),
    LayerComponent(zOrder: -3),
  ]);
}

/// Copies of a wide picture end to end, parallax [f] — enough to fill the
/// view while the camera goes from [fromX] to [toX] (world x).
void _band(String sprite, double w, double h, double y, double f, double fy, {required double fromX, required double toX, int? below, int layer = -980, String? material, double camStart = 480}) {
  // Rendered x = X + (1 - f)(camX - camStart): on screen it sits at
  // X - camStart - f(camX - camStart).
  final left = camStart + f * (fromX - camStart) - 700;
  final right = camStart + f * (toX - camStart) + 700;
  if (below != null) {
    // A fill of the band's colour below it, so a raised camera never sees
    // past its bottom.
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

// ── The setting: light, sky, camera, bounds, music ───────────────────────

void _setting() {
  // One light for the level: plain daylight until a timeline changes it.
  _add('Lighting', [Lighting2DComponent(ambient: const Color(dayAmbient), ambientIntensity: 1, shadowSoftness: 0.4)]);
  _add('Screen Grade', [ScreenMaterialComponent(material: Materials2D.vignette)]);
  _add('Music', [AudioStreamComponent(path: 'assets/audio/music.wav', volume: 0.3)]);

  _add('LevelBounds', [
    TransformComponent(),
    LevelBoundsComponent(
      bounds: const Rect.fromLTWH(0, -1200, _end * _t, 1552),
      killPlaneY: 520,
    ),
  ]);
  _add('PlayerSpawn', [
    _at(_cx(4), _gy(0) - 24),
    SpawnComponent(),
    LayerComponent(),
  ]);
  // Everyone playing, framed together.
  _add('Players', [
    TransformComponent(),
    CameraTargetGroupComponent(
      members: [CameraGroupMember(target: const EntityTarget.tag('player'), radius: 40)],
    ),
  ]);
  _add('MainCamera', [
    _at(_cx(4), _gy(0) - 80),
    VirtualCameraComponent(follow: const EntityTarget.name('Players'), zoom: 2),
    // Pip sits a little below the middle, room above for jumps; the
    // lookahead leads only sideways (the platform snap owns the vertical).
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
    // The camera holds its height through a jump: it rises only when Pip
    // gets near the top of the screen (a double jump, a spring), follows
    // a fall quickly, and settles on the ground Pip lands on.
    CameraPlatformSnapComponent(jumpRoom: 0.45, fallDamping: 0.12),
    CameraConfinerComponent(boundsName: 'LevelBounds'),
    CameraGroupFramingComponent(padding: 0.3, minZoom: 1.3, maxZoom: 2),
    CameraImpulseListenerComponent(),
  ]);

  // The sky, pinned to the camera; the sun nearly so.
  _add('Sky', [
    _at(480, -300),
    Rectangle2DComponent(
      width: 2600,
      height: 1800,
      fillStyle: const ShapePaintStyle(
        color: Color(0xFFFFFFFF),
        gradient: ShapeGradient.linear(
          colors: [Color(0xFF4E8FE0), Color(0xFF8CC6F0), Color(0xFFCDEBF5), Color(0xFFFCE7B8)],
          stops: [0.0, 0.42, 0.62, 0.78],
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
    _at(860, -330),
    Circle2DComponent(
      radius: 90,
      // A glow, no outline (a circle's default is a faint white ring).
      strokeStyle: const ShapePaintStyle(color: Color(0x00000000)),
      strokeWidth: 0,
      fillStyle: const ShapePaintStyle(
        color: Color(0xFFFFFFFF),
        gradient: ShapeGradient.radial(
          colors: [Color(0xFFFFF6D0), Color(0x66FFF2B8), Color(0x00FFF2B8)],
          stops: [0.0, 0.35, 1.0],
        ),
      ),
    ),
    Material2DComponent(material: Materials2D.emissive),
    ParallaxRectComponent(scrollFactorX: 0.02, scrollFactorY: 0.02),
    LayerComponent(layerId: 'background', layer: -995),
  ]);
  // Clouds drift past slowly.
  final rng = math.Random(7);
  for (var i = 0; i < 14; i++) {
    final x = 200.0 + i * 210 + rng.nextDouble() * 80;
    _add(_n('Cloud'), [
      _at(x, -520 + rng.nextDouble() * 240),
      _sprite('cloud_${1 + i % 3}', flipX: i.isOdd),
      Material2DComponent(material: Materials2D.emissive),
      ParallaxRectComponent(scrollFactorX: 0.12 + (i % 3) * 0.03, scrollFactorY: 0.05),
      LayerComponent(layerId: 'background', layer: -990),
    ]);
  }
  // Mountains far off, the whole way; hills and forest by the meadow and
  // river; the ruins on the skyline later.
  const level = _end * _t;
  // Far things are lit from within: they keep their colours when the light
  // in the level changes (the cave, the evening).
  _band('mountains', 512, 144, -190, 0.08, 0.06, fromX: 480, toX: level, below: 0xFF7E9AB6, layer: -985, material: Materials2D.emissive);
  _band('hills', 512, 128, -120, 0.25, 0.15, fromX: 480, toX: level, below: 0xFF5A9573, layer: -975);
  _band('forest', 512, 160, -90, 0.45, 0.3, fromX: 480, toX: level, below: 0xFF2D603F, layer: -965);
  // The ruins on the skyline slide in from the right as you near them,
  // behind the hills.
  for (var i = 0; i < 3; i++) {
    _add(_n('ruins_skyline'), [
      _at(2460 + i * 512.0, -240),
      _sprite('ruins_skyline'),
      Material2DComponent(material: Materials2D.emissive),
      ParallaxRectComponent(scrollFactorX: 0.2, scrollFactorY: 0.15),
      LayerComponent(layerId: 'background', layer: -980),
    ]);
  }
}

// ── 1. The meadow (columns 0-63) ─────────────────────────────────────────

void _meadow() {
  final t = _terrain;
  t.fill(-4, 1, -36); // the wall at the left edge
  t.fill(2, 14, 0);
  // A gentle hill.
  t.slope(15, -1, MeadowTiles.gentleUpLow);
  t.slope(16, -1, MeadowTiles.gentleUpHigh);
  t.fill(17, 24, -1);
  t.slope(25, -1, MeadowTiles.slopeDown);
  t.fill(26, 35, 0);
  // Planks to jump up through, a spring up to an island with a gem.
  t.ledge(27, 30, -4);
  t.special(33, -1, MeadowTiles.spring);
  t.fill(34, 38, -9, -8);
  // A gap with spikes in it.
  t.fill(36, 38, 2);
  t.carve(36, 38, 0, 1);
  t.spikes(36, 38, 1);
  t.fill(39, 40, 0);
  // A steeper hill.
  t.slope(41, -1, MeadowTiles.slopeUp);
  t.fill(42, 42, -1);
  t.slope(43, -2, MeadowTiles.slopeUp);
  t.fill(44, 49, -2);
  t.slope(50, -2, MeadowTiles.slopeDown);
  t.slope(51, -1, MeadowTiles.slopeDown);
  t.fill(52, 69, 0);
  t.ledge(56, 59, -4);

  // Grass, flowers and stones.
  for (final (x, tile) in [
    (3, MeadowTiles.tuftA), (6, MeadowTiles.flowersRed), (9, MeadowTiles.tuftB),
    (12, MeadowTiles.flowersYellow), (18, MeadowTiles.tuftA), (20, MeadowTiles.flowersRed),
    (23, MeadowTiles.mushroom), (28, MeadowTiles.tuftB), (31, MeadowTiles.rock),
    (45, MeadowTiles.flowersYellow), (47, MeadowTiles.tuftA), (53, MeadowTiles.fence),
    (54, MeadowTiles.fence), (55, MeadowTiles.fence), (60, MeadowTiles.flowersRed),
    (63, MeadowTiles.tuftB), (69, MeadowTiles.rock),
  ]) {
    t.deco(x, t.surface(x) - 1, tile);
  }
  t.deco(35, -10, MeadowTiles.flowersYellow);

  _sign(6, 0, 'Mossfall Ruins  →');
  _prop('tree', 10, 0, 128, z: -6);
  _prop('bush', 13, 0, 24, z: -3);
  _prop('tree', 21, -1, 128, z: -6, dx: 8);
  _prop('bush', 46, -2, 24, z: -3);
  _prop('tree', 48, -2, 128, z: -6);
  _prop('bush', 58, 0, 24, z: -3);

  _arc(_cx(8), _cx(12), _gy(0) - 40, 5);
  _arc(_cx(18), _cx(23), _gy(-1) - 40, 4, rise: 24);
  _arc(_cx(27), _cx(30), _gy(-4) - 40, 4, rise: 20);
  _arc(_cx(36), _cx(38), _gy(0) - 70, 3, rise: 30);
  _gem(_cx(36), _gy(-9) - 28);
  _arc(_cx(44), _cx(49), _gy(-2) - 40, 5, rise: 24);
  _arc(_cx(56), _cx(59), _gy(-4) - 40, 4, rise: 18);

  _slime(20, -1, range: 80);
  _slime(46, -2, ember: true);
  _sign(34, 0, 'Jump twice to roll higher!');
  // A seesaw on dry ground, where a fling lands safely.
  _seesaw(_cx(66.5), _gy(0));
  _crate(54, 0);
  _crate(55, 0);
  _crate(55, 0, stack: 1);

  _particles(AmbientParticleKind.pollen, _cx(30), _gy(0) - 140, 1400, 240, density: 0.8);
  _particles(AmbientParticleKind.leaves, _cx(21), _gy(-1) - 200, 260, 40, density: 1.2);
  _particles(AmbientParticleKind.leaves, _cx(48), _gy(-2) - 200, 260, 40, density: 1.2);

  _checkpoint(62, 0);
}

// ── 2. The river and the mill (columns 64-121) ───────────────────────────

void _river() {
  final t = _terrain;
  // The river: a bed, water, and the bridge over it.
  t.fill(70, 84, 3);
  t.pool(70, 84, 0, 2);
  t.fill(85, 92, 0);
  // The mill pond, the overhang the water falls from, the cliff after.
  t.fill(93, 106, 3);
  t.pool(93, 106, 0, 2);
  t.fill(95, 103, -14, -12);
  t.fill(107, 109, -3);
  t.fill(110, 112, -5);
  t.fill(113, 121, -7);
  for (final (x, tile) in [(86, MeadowTiles.tuftA), (91, MeadowTiles.reeds), (108, MeadowTiles.tuftB), (115, MeadowTiles.flowersRed), (119, MeadowTiles.tuftA)]) {
    t.deco(x, t.surface(x) - 1, tile);
  }
  for (final x in [70, 84, 93, 106]) {
    t.deco(x, -1, MeadowTiles.reeds);
  }

  _sign(67, 0, 'Mind the river');
  // The deck hangs a little above the water: it sags under its own weight
  // and Pip's, and must not dip into the water (which sends you back).
  _bridge(70 * _t, 85 * _t, -22);
  _waterwheel(_cx(99.5), -40);
  _mover('platform_wood', [Offset(_cx(94), _gy(-3)), Offset(_cx(105), _gy(-3))], speed: 75, pause: 0.8);

  // Water falls from under the overhang onto the wheel.
  _add('Waterfall', [
    // From under the overhang (its bottom at 352 up) down into the pond.
    _at(_cx(99.5), -176, sx: 1.5, sy: 352 / 128),
    _sprite('waterfall'),
    Material2DComponent(material: Materials2D.waterfall),
    LayerComponent(zOrder: -8),
  ]);
  _particles(AmbientParticleKind.spray, _cx(99.5), -2, 120, 8, density: 1.2, layer: 'foreground', z: 5);
  _particles(AmbientParticleKind.mist, _cx(99.5), -30, 360, 60, density: 1);
  // The wheel whirrs, heard nearby.
  _add('Wheel Sound', [
    _at(_cx(99.5), -40),
    AudioSourceComponent(clipPath: 'assets/audio/whirr.wav', loop: true, is3D: true, volume: 0.35, minDistance: 80, maxDistance: 640),
  ]);

  _arc(_cx(72), _cx(83), _gy(0) - 50, 7, rise: 30);
  _arc(_cx(87), _cx(90), _gy(0) - 90, 3, rise: 16);
  _arc(_cx(94), _cx(105), _gy(-3) - 50, 6, rise: 20);
  _gem(_cx(99), _gy(-14) - 28);
  _arc(_cx(113), _cx(118), _gy(-7) - 40, 4, rise: 16);
  _slime(116, -7, range: 64);
  _slime(89, 0, range: 48);
  _prop('tree', 120, -7, 128, z: -6);
  _prop('bush', 90, 0, 24, z: -3);
  _checkpoint(117, -7);
}

/// A rope bridge from [x0] to [x1] (world x) at height [y]: planks hinged
/// end to end, hung from a post at each end.
void _bridge(double x0, double x1, double y) {
  const plank = 28.0, step = 30.0;
  final count = ((x1 - x0) / step).round();
  final gap = (x1 - x0 - count * step) / 2;
  _add('Bridge Post L', [
    _at(x0, y + 4),
    Rectangle2DComponent(width: 8, height: 52, fillStyle: const ShapePaintStyle(color: Color(0xFF74492E))),
    RigidBody2DComponent(bodyType: Body2DType.static),
    Collider2DComponent(size: Vector2(4, 4), showDebugOutline: false),
    LayerComponent(zOrder: 5),
  ]);
  var previous = 'Bridge Post L';
  for (var i = 0; i < count; i++) {
    final name = 'Bridge Plank ${i + 1}';
    _add(name, [
      _at(x0 + gap + step * i + step / 2, y),
      _sprite('bridge_plank'),
      RigidBody2DComponent(mass: 0.4, friction: 0.9, layer: CollisionLayers.prop),
      Collider2DComponent(size: Vector2(plank, 8), showDebugOutline: false),
      // Hinged to the one before at their touching ends.
      HingeJoint2DComponent(
        connectedBody: EntityTarget.name(previous),
        anchor: const Offset(-step / 2, 0),
        connectedAnchor: Offset(i == 0 ? gap : step / 2, i == 0 ? -2 : 0),
      ),
      LayerComponent(zOrder: 4),
    ]);
    previous = name;
  }
  _add('Bridge Post R', [
    _at(x1, y + 4),
    Rectangle2DComponent(width: 8, height: 52, fillStyle: const ShapePaintStyle(color: Color(0xFF74492E))),
    RigidBody2DComponent(bodyType: Body2DType.static),
    Collider2DComponent(size: Vector2(4, 4), showDebugOutline: false),
    HingeJoint2DComponent(
      connectedBody: EntityTarget.name(previous),
      anchor: Offset(-gap, -2),
      connectedAnchor: const Offset(step / 2, 0),
    ),
    LayerComponent(zOrder: 5),
  ]);
}

/// A seesaw: a log on a stone pivot whose top is at ([x], [ground] - 24).
void _seesaw(double x, double ground) {
  _add('Seesaw Pivot', [
    _at(x, ground - 12),
    Polygon2DComponent(
      vertices: const [Offset(0, -12), Offset(16, 12), Offset(-16, 12)],
      fillStyle: const ShapePaintStyle(color: Color(0xFF9C917C)),
    ),
    RigidBody2DComponent(bodyType: Body2DType.static),
    Collider2DComponent(shape: Collider2DShape.matchShape, showDebugOutline: false),
    LayerComponent(zOrder: 3),
  ]);
  _add('Seesaw', [
    _at(x, ground - 32),
    _sprite('log'),
    RigidBody2DComponent(mass: 2, friction: 0.9, layer: CollisionLayers.prop),
    Collider2DComponent(size: Vector2(160, 14), showDebugOutline: false),
    HingeJoint2DComponent(
      connectedBody: const EntityTarget.name('Seesaw Pivot'),
      anchor: const Offset(0, 8),
      connectedAnchor: const Offset(0, -12),
      useLimits: true,
      minAngle: -14,
      maxAngle: 14,
    ),
    ShadowCaster2DComponent(depth: 6),
    LayerComponent(zOrder: 4),
  ]);
}

/// The waterwheel at ([x], [y]): the wheel turned by a motor on a hinge
/// about its axle, and four paddles riding round it — kinematic platforms
/// on a circle of waypoints, kept level, so they can be stood on.
void _waterwheel(double x, double y) {
  _add('Wheel Axle', [
    _at(x, y),
    RigidBody2DComponent(bodyType: Body2DType.static, groupIndex: -9),
    Collider2DComponent(shape: Collider2DShape.circle, radius: 2, showDebugOutline: false),
  ]);
  _add('Waterwheel', [
    _at(x, y),
    _sprite('wheel'),
    // It only turns: on the Debris layer, in its axle's group, it touches
    // nothing.
    RigidBody2DComponent(mass: 3, groupIndex: -9, layer: CollisionLayers.debris),
    Collider2DComponent(shape: Collider2DShape.circle, radius: 10, showDebugOutline: false),
    HingeJoint2DComponent(
      connectedBody: const EntityTarget.name('Wheel Axle'),
      enableMotor: true,
      // Degrees a second: a turn every twelve seconds, clockwise, as the
      // paddles go.
      motorSpeed: -30,
      motorMaxTorque: 200000,
    ),
    LayerComponent(zOrder: -5),
  ]);
  const r = 64.0, steps = 16;
  final ring = [
    for (var i = 0; i < steps; i++)
      Offset(x + math.cos(i * 2 * math.pi / steps) * r, y + math.sin(i * 2 * math.pi / steps) * r),
  ];
  for (var p = 0; p < 4; p++) {
    final from = p * steps ~/ 4;
    _mover(
      'paddle',
      [for (var i = 0; i < steps; i++) ring[(from + i) % steps]],
      speed: 38,
      mode: PlatformLoopMode.loop,
      pause: 0,
      name: 'Paddle ${p + 1}',
      width: 48,
      z: 4,
    );
  }
}

// ── 3. The crystal cave (columns 122-189) ────────────────────────────────

void _cave() {
  final t = _terrain;
  t.fill(caveStart, ruinsStart - 1, -40);
  // The way in, and down.
  t.carve(122, 126, -13, -8);
  t.carve(127, 130, -13, -4);
  t.slope(127, -7, CaveTiles.slopeDown);
  t.slope(128, -6, CaveTiles.slopeDown);
  t.slope(129, -5, CaveTiles.slopeDown);
  t.slope(130, -4, CaveTiles.slopeDown);
  // The crystal hall.
  t.carve(131, 140, -11, -4);
  // The spike pit, a crumbling bridge over it, teeth above.
  t.carve(141, 150, -11, 1);
  t.spikes(141, 150, 1);
  t.crumble(142, 145, -3);
  t.crumble(147, 149, -3);
  for (var x = 143; x <= 148; x++) {
    t.special(x, -11, CaveTiles.stalactites);
  }
  // Up to the cavern by mushroom.
  t.carve(151, 157, -11, -4);
  t.special(155, -4, CaveTiles.bounceShroom);
  // The cavern: ledges over an underground lake, a lift.
  t.carve(158, 180, -22, 2);
  t.pool(158, 180, 0, 2);
  t.ledge(158, 161, -7);
  t.ledge(163, 166, -11);
  t.ledge(171, 174, -13);
  t.ledge(176, 179, -9);
  // Out, up into daylight.
  t.carve(181, 189, -16, -9);
  t.slope(186, -9, CaveTiles.slopeUp);
  t.slope(187, -10, CaveTiles.slopeUp);
  t.slope(188, -11, CaveTiles.slopeUp);
  t.fill(189, 189, -11);
  t.carve(185, 189, -40, -12);

  for (final (x, y, tile) in [
    (132, -4, CaveTiles.crystalBlue), (135, -4, CaveTiles.shrooms), (138, -4, CaveTiles.pebbles),
    (152, -4, CaveTiles.glowMoss), (153, -4, CaveTiles.shrooms), (157, -4, CaveTiles.crystalPink),
    (182, -9, CaveTiles.pebbles), (184, -9, CaveTiles.shrooms),
  ]) {
    t.deco(x, y, tile);
  }
  for (final x in [131, 134, 137, 152, 156, 160, 165, 170, 175]) {
    final ceiling = x >= 158 ? -23 : -12;
    t.deco(x, ceiling + 1, CaveTiles.mossHang);
  }
  for (final x in [124, 139, 151, 153]) {
    t.deco(x, x < 130 ? -8 : -4, CaveTiles.stalagmite);
  }

  // The cave's back wall: normal-mapped stone the lights pick out.
  for (var x = (caveStart + 1) * _t; x < 185 * _t; x += 254) {
    for (var y = -800.0; y < 160; y += 190) {
      _add(_n('Cave Wall'), [
        _at(x + 128, y + 96),
        _sprite('cave_wall'),
        Material2DComponent(material: Materials2D.caveWall),
        LayerComponent(layerId: 'background', layer: -150),
      ]);
    }
  }

  // The light goes as you go in, and comes back as you leave.
  _add('Cave Mood', [TimelinePlayerComponent(timelinePath: Timelines2D.caveMood)]);
  _add('Cave Trigger', [
    _at((caveStart + 3 + ruinsStart - 3) / 2 * _t, -300),
    TimelineTriggerComponent(
      width: (ruinsStart - caveStart - 6) * _t,
      height: 1400,
      playerName: 'Cave Mood',
      enterAction: TimelineTriggerAction.play,
      exitAction: TimelineTriggerAction.reverse,
    ),
  ]);

  _sign(121, -7, 'Crystal Cave');
  _lantern(_cx(124), _gy(-12) + 14);
  _crystal(133, -3);
  _crystal(139, -3, pink: true);
  _crystal(159, -7);
  _crystal(165, -11, pink: true);
  _crystal(173, -13);
  _crystal(183, -8, pink: true);
  _lantern(_cx(146), _gy(-10) + 16);
  _lantern(_cx(168), _gy(-21) + 16);
  _light('Lake Light', _cx(169), -16, 0xFF3FA7C9, intensity: 1.4, radius: 380, height: 90);

  // Bounce mushrooms: soft and glowing.
  for (final cx in [152.0, 162.0]) {
    final row = cx < 158 ? -3 : 3;
    _add(_n('Bounce Mushroom'), [
      _at(_cx(cx), _gy(row) - 12),
      _sprite('mushroom_pad'),
      Material2DComponent(material: Materials2D.mushroom),
      RigidBody2DComponent(bodyType: Body2DType.static),
      Collider2DComponent(size: Vector2(36, 12), offset: const Offset(0, -4), showDebugOutline: false),
      PlatformComponent(kind: PlatformKind.bouncy, bounceImpulse: 1650),
      Light2DComponent(color: const Color(0xFF9DFF7A), intensity: 1.0, radius: 120, height: 30, castShadows: false),
      LayerComponent(zOrder: 4),
    ]);
  }

  // The lift in the cavern, up and down.
  _mover('platform_stone', [Offset(_cx(168.5), _gy(-2)), Offset(_cx(168.5), _gy(-12))], speed: 70, pause: 1.0);

  _bat(135, _gy(-8), range: 120);
  _bat(146, _gy(-7), range: 100);
  _bat(168, _gy(-16), range: 180);
  _bat(176, _gy(-12), range: 100);

  _arc(_cx(131), _cx(139), _gy(-3) - 40, 6, rise: 20);
  _arc(_cx(142), _cx(149), _gy(-3) - 46, 6, rise: 24);
  _arc(_cx(158), _cx(161), _gy(-7) - 40, 3, rise: 12);
  _arc(_cx(163), _cx(166), _gy(-11) - 40, 3, rise: 12);
  _gem(_cx(172.5), _gy(-13) - 36);
  _arc(_cx(176), _cx(179), _gy(-9) - 40, 3, rise: 12);

  _particles(AmbientParticleKind.drips, _cx(136), _gy(-11) + 4, 300, 4, density: 1);
  _particles(AmbientParticleKind.drips, _cx(169), _gy(-22) + 4, 600, 4, density: 1.5);
  _particles(AmbientParticleKind.fireflies, _cx(169), _gy(-8), 600, 360, density: 0.6);

  // The cavern: the camera pulls back to show all of it.
  _add('Cavern Camera', [
    _at(_cx(169), _gy(-10)),
    ...PlatformerCamera.zone(size: const Size(23 * 32, 24 * 32), zoom: 1.35, priority: 1),
    CameraConfinerComponent(boundsName: 'LevelBounds'),
  ]);

  _checkpoint(183, -8);
}

// ── 4. The ruins (columns 190-239) ───────────────────────────────────────

void _ruins() {
  final t = _terrain;
  t.fill(190, 199, -11);
  t.slope(200, -12, RuinsTiles.stairsUp);
  t.slope(201, -13, RuinsTiles.stairsUp);
  t.slope(202, -14, RuinsTiles.stairsUp);
  t.fill(203, 207, -14);
  // A pit of spikes, crossed on stone platforms.
  t.fill(208, 216, -6);
  t.spikes(208, 216, -7);
  // The temple: a floor with crumbling bricks over spikes, a roof.
  t.fill(217, 220, -14);
  t.crumble(221, 223, -14);
  t.fill(221, 223, -9);
  t.spikes(221, 223, -10);
  t.fill(224, 233, -14);
  t.fill(217, 229, -25, -23);
  for (var x = 218; x <= 228; x++) {
    for (var y = -22; y <= -15; y++) {
      t.back[(x, y)] = (2, RuinsTiles.backFill);
    }
  }
  t.deco(219, -19, RuinsTiles.torch);
  t.deco(227, -19, RuinsTiles.torch);
  for (final x in [218, 222, 226]) {
    t.deco(x, -22, x.isEven ? RuinsTiles.vineA : RuinsTiles.vineB);
  }
  // Up by slabs and a rune pad to the summit path.
  t.special(231, -15, RuinsTiles.runeSpring);
  t.ledge(233, 235, -18);
  t.ledge(236, 238, -21);
  t.fill(234, 238, -14);
  t.fill(239, 247, -22);
  for (final (x, tile) in [(191, RuinsTiles.mossTuft), (195, RuinsTiles.rubble), (198, RuinsTiles.mossTuft), (205, RuinsTiles.rubble), (225, RuinsTiles.mossTuft), (230, RuinsTiles.rubble)]) {
    t.deco(x, t.surface(x) - 1, tile);
  }

  _sign(192, -11, 'Stomp the guardians');
  for (final (cx, row, broken) in [(193, -11, false), (197, -11, true), (204, -14, false), (206, -14, true)]) {
    _prop(broken ? 'pillar_broken' : 'pillar', cx, row, broken ? 56 : 96, z: -7);
  }
  _prop('statue', 191, -11, 80, z: -5, shadow: true);
  for (final cx in [217.5, 229.5]) {
    _prop('pillar', cx, -14, 96, z: -1);
  }
  _light('Torch Light 1', _cx(219), _gy(-19) + 8, 0xFFFFA94A, intensity: 1.4, radius: 200, shadows: false);
  _light('Torch Light 2', _cx(227), _gy(-19) + 8, 0xFFFFA94A, intensity: 1.4, radius: 200, shadows: false);
  _particles(AmbientParticleKind.embers, _cx(219), _gy(-19) + 6, 10, 4, density: 0.6);
  _particles(AmbientParticleKind.embers, _cx(227), _gy(-19) + 6, 10, 4, density: 0.6);

  _golem(196, -11, range: 96);
  _golem(227, -14, range: 64);
  _slime(237, -22, ember: true, range: 64);

  // Stone platforms round a loop over the spikes.
  final y = _gy(-14);
  _mover('platform_stone', [
    Offset(_cx(208), y),
    Offset(_cx(216), y),
    Offset(_cx(216), y - 70),
    Offset(_cx(208), y - 70),
  ], speed: 80, mode: PlatformLoopMode.loop, pause: 0.2);
  _mover('platform_stone', [
    Offset(_cx(216), y - 70),
    Offset(_cx(208), y - 70),
    Offset(_cx(208), y),
    Offset(_cx(216), y),
  ], speed: 80, mode: PlatformLoopMode.loop, pause: 0.2);

  _arc(_cx(192), _cx(198), _gy(-11) - 40, 5, rise: 20);
  _arc(_cx(208), _cx(216), _gy(-14) - 110, 6, rise: 30);
  _arc(_cx(218), _cx(228), _gy(-14) - 40, 7, rise: 16);
  _gem(_cx(223), _gy(-14) - 110);
  _arc(_cx(233), _cx(238), _gy(-21) - 40, 4, rise: 30);
  _checkpoint(243, -22);
}

/// A stone golem standing on row [row] at column [cx]: a 2-D skeleton the
/// animator walks and swings; feet set on the ground, vines swinging.
void _golem(num cx, int row, {double range = 96}) {
  _add(_n('Golem'), [
    _at(_cx(cx), _gy(row) - 28),
    // Half a world unit to a skeleton pixel: drawn two world units to an
    // art pixel, like every sprite in the level.
    Skeleton2DComponent(skeleton: 'assets/skeletons/golem.skeleton2d.json', scale: 0.5, pixelArt: true, zOrder: 8),
    AnimatorComponent(graphPath: 'assets/animators/golem.animator.json', faceVelocity: true),
    // An ink outline round its parts, so stone reads against stone.
    Material2DComponent(material: Materials2D.golemRune),
    RigidBody2DComponent(mass: 3, friction: 0.2, lockRotation: true, layer: CollisionLayers.enemy),
    Collider2DComponent(size: Vector2(40, 56), showDebugOutline: false),
    VelocityComponent(),
    PatrolEnemyComponent(speed: 40, patrolRange: range, aggroRange: 0),
    HealthComponent(maxHealth: 1),
    TagComponent('enemy'),
    FootPlacement2DComponent(feet: const ['shin.L', 'shin.R'], hips: 'hips', probeUp: 6, probeDown: 10, maxDrop: 6),
    SpringBones2DComponent(chains: const ['vine.A', 'vine.B'], stiffness: 0.3, drag: 0.25, gravity: 300),
    ShadowCaster2DComponent(depth: 10),
    LayerComponent(zOrder: 8),
  ]);
}

// ── 5. The summit (columns 240-287) ──────────────────────────────────────

void _summit() {
  final t = _terrain;
  // The chasm (248-259): swings across it, a plank between them.
  t.ledge(253, 254, -25);
  t.fill(260, 266, -22);
  t.slope(267, -23, MeadowTiles.gentleUpLow);
  t.slope(268, -23, MeadowTiles.gentleUpHigh);
  t.fill(269, _end - 1, -23);
  t.fill(_end - 3, _end + 3, -40); // the wall at the right edge
  for (final (x, tile) in [
    (240, MeadowTiles.tuftA), (242, MeadowTiles.flowersYellow), (245, MeadowTiles.tuftB),
    (261, MeadowTiles.flowersRed), (264, MeadowTiles.tuftA), (270, MeadowTiles.flowersYellow),
    (272, MeadowTiles.tuftB), (274, MeadowTiles.flowersRed), (276, MeadowTiles.tuftA),
    (283, MeadowTiles.flowersYellow),
  ]) {
    t.deco(x, t.surface(x) - 1, tile);
  }

  _swing('Swing 1', _cx(250.5), _gy(-30), 190, push: 160);
  _swing('Swing 2', _cx(256.5), _gy(-30), 190, push: -160);
  _arc(_cx(249), _cx(258), _gy(-24) - 50, 6, rise: 40);
  _gem(_cx(253.5), _gy(-25) - 70);
  _prop('tree', 263, -22, 128, z: -6);
  _prop('bush', 271, -23, 24, z: -3);
  _prop('tree', 286, -23, 128, z: -6);
  _sign(262, -22, 'The shrine awaits');
  _slime(275, -23, range: 96);

  // The evening comes on up here.
  _add('Dusk', [TimelinePlayerComponent(timelinePath: Timelines2D.dusk)]);
  _add('Dusk Trigger', [
    _at(_cx(265), _gy(-26)),
    TimelineTriggerComponent(
      width: 46 * _t,
      height: 800,
      playerName: 'Dusk',
      enterAction: TimelineTriggerAction.play,
      exitAction: TimelineTriggerAction.reverse,
    ),
  ]);
  _particles(AmbientParticleKind.fireflies, _cx(276), _gy(-23) - 140, 700, 260, density: 1.2);

  // The shrine, its portal, the goal.
  final sx = _cx(279), ground = _gy(-23);
  _add('Shrine', [
    _at(sx, ground - 56),
    _sprite('shrine'),
    ShadowCaster2DComponent(depth: 12),
    LayerComponent(zOrder: -3),
  ]);
  _add('Portal', [
    _at(sx, ground - 54),
    SpriteAnimationComponent(atlasPath: 'assets/sprites/portal.json', clip: 'swirl'),
    Material2DComponent(material: Materials2D.portal),
    LayerComponent(zOrder: -2),
  ]);
  _add('Portal Light', [
    _at(sx, ground - 54),
    Light2DComponent(color: const Color(0xFF7FFFE0), intensity: 0, radius: 240, height: 70, castShadows: false),
  ]);
  _particles(AmbientParticleKind.sparkles, sx, ground - 60, 70, 90, density: 1);
  _add('Goal', [
    _at(sx, ground - 40),
    RigidBody2DComponent(bodyType: Body2DType.static, isSensor: true),
    Collider2DComponent(size: Vector2(40, 80), showDebugOutline: false),
    GoalComponent(),
  ]);
  _add('Shrine Camera', [
    _at(sx - 80, ground - 120),
    VirtualCameraComponent(priority: 0, zoom: 1.6),
  ]);
  _add('Shrine Opening', [TimelinePlayerComponent(timelinePath: Timelines2D.shrineOpen)]);
  _add('Shrine Trigger', [
    _at(_cx(271), ground - 100),
    TimelineTriggerComponent(width: 64, height: 400, playerName: 'Shrine Opening', oneShot: true),
  ]);
}

/// A swinging seat on a rope [length] long from an anchor at ([x], [y]),
/// pushed off at [push].
void _swing(String name, double x, double y, double length, {double push = 0}) {
  _add('$name Anchor', [
    _at(x, y),
    Circle2DComponent(radius: 5, fillStyle: const ShapePaintStyle(color: Color(0xFF6F7A8F))),
    RigidBody2DComponent(bodyType: Body2DType.static),
    Collider2DComponent(shape: Collider2DShape.circle, radius: 3, showDebugOutline: false),
    LayerComponent(zOrder: 4),
  ]);
  _add(name, [
    _at(x, y + length),
    _sprite('swing'),
    RigidBody2DComponent(
      mass: 1.5,
      friction: 1,
      lockRotation: true,
      initialVelocity: Offset(push, 0),
      layer: CollisionLayers.prop,
    ),
    Collider2DComponent(size: Vector2(60, 10), showDebugOutline: false),
    DistanceJoint2DComponent(
      connectedBody: EntityTarget.name('$name Anchor'),
      anchor: const Offset(0, -6),
      length: length - 6,
    ),
    PlatformComponent(),
    LayerComponent(zOrder: 4),
  ]);
}
