import 'dart:math' as math;

import 'package:flutter/material.dart' show Icons;
import 'package:flutter/painting.dart' show Color, Offset, Size;
import 'package:just_game_engine/just_game_engine.dart';

/// What an [AmbientParticles2DComponent] fills its area with.
enum AmbientParticleKind {
  /// Slow yellow lights drifting about.
  fireflies,

  /// Leaves falling and blown sideways.
  leaves,

  /// Pale specks floating up in the light.
  pollen,

  /// Drops falling from a ceiling.
  drips,

  /// Foam thrown up where falling water lands.
  spray,

  /// Teal glints, around something magic.
  sparkles,

  /// Sparks rising from a flame.
  embers,

  /// Soft clouds of mist, low over water.
  mist,
}

/// A patch of ambient particles: an area [width] × [height] (world units,
/// centred on the entity) that [AmbientParticles2DSystem] keeps filled
/// with [kind], [density] times as thick as usual.
///
/// The engine's particle emitters are made in code; this is the part a
/// level saves, so the editor places and sizes them like anything else.
class AmbientParticles2DComponent extends Component {
  AmbientParticles2DComponent({
    this.kind = AmbientParticleKind.fireflies,
    this.width = 320,
    this.height = 160,
    this.density = 1,
  });

  /// What it emits.
  AmbientParticleKind kind;

  /// The area's size, world units.
  double width, height;

  /// How many, relative to the kind's usual rate.
  double density;
}

/// Gives every [AmbientParticles2DComponent] the particle emitter it
/// describes, and makes it again when the component is edited.
class AmbientParticles2DSystem extends System {
  final Map<Entity, String> _built = {};

  @override
  List<Type> get requiredComponents => const [
    TransformComponent,
    AmbientParticles2DComponent,
  ];

  @override
  int get priority => SystemPriorities.particles + 1;

  @override
  void update(double deltaTime) {
    final todo = <Entity>[];
    forEach((entity) {
      final c = entity.getComponent<AmbientParticles2DComponent>()!;
      final key = '${c.kind.name}/${c.width}/${c.height}/${c.density}';
      if (_built[entity] == key &&
          entity.hasComponent<ParticleEmitterComponent>()) {
        return;
      }
      _built[entity] = key;
      todo.add(entity);
    });
    for (final entity in todo) {
      final c = entity.getComponent<AmbientParticles2DComponent>()!;
      final at = entity.getComponent<TransformComponent>()!.position;
      final layer = entity.getComponent<LayerComponent>();
      entity.removeComponent<ParticleEmitterComponent>();
      entity.addComponent(
        ParticleEmitterComponent(
          emitter: AmbientParticles.emitter(
            c.kind,
            position: Vector3(at.x, at.y, 0),
            size: Size(c.width, c.height),
            density: c.density,
            layer: layer?.layer ?? 0,
            zOrder: layer?.zOrder ?? 20,
          ),
        ),
      );
    }
    _built.removeWhere((e, _) => !e.isAlive);
  }

  @override
  void onRemovedFromWorld() => _built.clear();
}

/// The emitters behind [AmbientParticleKind], and the component's
/// definition.
abstract final class AmbientParticles {
  /// An emitter of [kind] over [size] around [position].
  static ParticleEmitter emitter(
    AmbientParticleKind kind, {
    required Vector3 position,
    required Size size,
    double density = 1,
    int layer = 0,
    int zOrder = 20,
  }) {
    final area = size.width * size.height / (320 * 160);
    double rate(double base) => math.max(0.2, base * density * area);
    int most(double base, double life) =>
        math.max(4, (rate(base) * life * 1.5).ceil());
    // Square particles: pixels, like the rest of the art.
    return switch (kind) {
      AmbientParticleKind.fireflies => ParticleEmitter(
        position: position,
        spawnArea: size,
        maxParticles: most(5, 4),
        emissionRate: rate(5),
        particleLifetime: 4,
        lifetimeVariation: 1.2,
        startSize: 3,
        endSize: 3,
        sizeVariation: 1,
        startColor: const Color(0xFFFFF29A),
        endColor: const Color(0x00FFD84A),
        speed: 10,
        speedVariation: 6,
        renderer: SquareParticleRenderer(),
        forces: [NoiseForce(strength: 36, scale: 0.012, speed: 0.4)],
        layer: layer,
        zOrder: zOrder,
      ),
      AmbientParticleKind.leaves => ParticleEmitter(
        position: Vector3(position.x, position.y - size.height / 2, 0),
        spawnArea: Size(size.width, 8),
        maxParticles: most(2.5, 7),
        emissionRate: rate(2.5),
        particleLifetime: 7,
        lifetimeVariation: 1.5,
        startSize: 4,
        endSize: 4,
        sizeVariation: 1,
        startColor: const Color(0xFF86CC4E),
        endColor: const Color(0x00F0A22B),
        emissionAngle: math.pi / 2,
        emissionSpread: 0.6,
        speed: 22,
        speedVariation: 10,
        angularVelocity: 2,
        angularVelocityVariation: 2,
        renderer: SquareParticleRenderer(),
        forces: [
          WindForce(strength: 16, turbulence: 26, frequency: 0.4),
          const GravityForce(Offset(0, 6)),
        ],
        layer: layer,
        zOrder: zOrder,
      ),
      AmbientParticleKind.pollen => ParticleEmitter(
        position: position,
        spawnArea: size,
        maxParticles: most(7, 5),
        emissionRate: rate(7),
        particleLifetime: 5,
        lifetimeVariation: 1.5,
        startSize: 2,
        endSize: 2,
        sizeVariation: 0,
        startColor: const Color(0xCCFFF6D8),
        endColor: const Color(0x00FFF6D8),
        emissionAngle: -math.pi / 2,
        emissionSpread: 1.4,
        speed: 8,
        speedVariation: 4,
        renderer: SquareParticleRenderer(),
        forces: [NoiseForce(strength: 18, scale: 0.01, speed: 0.3)],
        layer: layer,
        zOrder: zOrder,
      ),
      AmbientParticleKind.drips => ParticleEmitter(
        position: Vector3(position.x, position.y - size.height / 2, 0),
        spawnArea: Size(size.width, 2),
        maxParticles: most(2, 1.4),
        emissionRate: rate(2),
        particleLifetime: 1.4,
        lifetimeVariation: 0.2,
        startSize: 2,
        endSize: 2,
        sizeVariation: 0,
        startColor: const Color(0xFF8FE8FF),
        endColor: const Color(0x408FE8FF),
        emissionAngle: math.pi / 2,
        emissionSpread: 0,
        speed: 0,
        speedVariation: 0,
        renderer: SquareParticleRenderer(),
        forces: [const GravityForce(Offset(0, 620))],
        layer: layer,
        zOrder: zOrder,
      ),
      AmbientParticleKind.spray => ParticleEmitter(
        position: position,
        spawnArea: size,
        maxParticles: most(40, 0.9),
        emissionRate: rate(40),
        particleLifetime: 0.9,
        lifetimeVariation: 0.3,
        startSize: 4,
        endSize: 1,
        sizeVariation: 1,
        startColor: const Color(0xFFD8F2FF),
        endColor: const Color(0x00D8F2FF),
        emissionAngle: -math.pi / 2,
        emissionSpread: 1.3,
        speed: 130,
        speedVariation: 50,
        renderer: SquareParticleRenderer(),
        forces: [const GravityForce(Offset(0, 320))],
        layer: layer,
        zOrder: zOrder,
      ),
      AmbientParticleKind.sparkles => ParticleEmitter(
        position: position,
        spawnArea: size,
        maxParticles: most(8, 1.4),
        emissionRate: rate(8),
        particleLifetime: 1.4,
        lifetimeVariation: 0.4,
        startSize: 5,
        endSize: 0.5,
        sizeVariation: 1,
        startColor: const Color(0xFF7FFFE0),
        endColor: const Color(0x00E6FCFF),
        emissionAngle: -math.pi / 2,
        emissionSpread: 1.0,
        speed: 18,
        speedVariation: 8,
        angularVelocity: math.pi,
        renderer: StarParticleRenderer(),
        layer: layer,
        zOrder: zOrder,
      ),
      AmbientParticleKind.embers => ParticleEmitter(
        position: position,
        spawnArea: size,
        maxParticles: most(5, 2.6),
        emissionRate: rate(5),
        particleLifetime: 2.6,
        lifetimeVariation: 0.8,
        startSize: 3,
        endSize: 1,
        sizeVariation: 1,
        startColor: const Color(0xFFFFC24A),
        endColor: const Color(0x00F07A2E),
        emissionAngle: -math.pi / 2,
        emissionSpread: 0.6,
        speed: 34,
        speedVariation: 12,
        renderer: SquareParticleRenderer(),
        forces: [NoiseForce(strength: 30, scale: 0.02, speed: 0.6)],
        layer: layer,
        zOrder: zOrder,
      ),
      AmbientParticleKind.mist => ParticleEmitter(
        position: position,
        spawnArea: size,
        maxParticles: most(1.6, 7),
        emissionRate: rate(1.6),
        particleLifetime: 7,
        lifetimeVariation: 2,
        startSize: 36,
        endSize: 64,
        sizeVariation: 10,
        startColor: const Color(0x22FFFFFF),
        endColor: const Color(0x00FFFFFF),
        emissionAngle: 0,
        emissionSpread: 0.4,
        speed: 8,
        speedVariation: 4,
        layer: layer,
        zOrder: zOrder,
      ),
    };
  }

  /// What a level saves of the component.
  static ComponentDefinition<AmbientParticles2DComponent> get definition =>
      ComponentDefinition<AmbientParticles2DComponent>(
        type: 'AmbientParticles2DComponent',
        hints: const ComponentHints(
          dimensions: Dimensions.twoD,
          name: 'Ambient particles',
          group: 'Effects',
          description:
              'Keeps an area filled with drifting particles — fireflies, '
              'falling leaves, drips, spray, sparkles, embers or mist.',
          icon: Icons.auto_awesome,
          accentColor: Color(0xFFFFD84A),
          fields: {
            'kind': FieldHint(label: 'Kind'),
            'width': FieldHint(label: 'Width'),
            'height': FieldHint(label: 'Height'),
            'density': FieldHint(
              label: 'Density',
              description: 'How many, relative to the kind\'s usual rate.',
            ),
          },
        ),
        create: AmbientParticles2DComponent.new,
        fields: [
          FieldDefinition(
            name: 'kind',
            kind: const EnumFieldType(
              AmbientParticleKind.values,
              fallback: AmbientParticleKind.fireflies,
              id: 'just_2d_platformer_template.ambientParticleKind',
            ),
            read: (c) => (c as AmbientParticles2DComponent).kind,
            write: (c, v) =>
                (c as AmbientParticles2DComponent).kind = v as AmbientParticleKind,
          ),
          _decimal('width', (c) => c.width, (c, v) => c.width = v),
          _decimal('height', (c) => c.height, (c, v) => c.height = v),
          _decimal('density', (c) => c.density, (c, v) => c.density = v),
        ],
      );
}

FieldDefinition _decimal(
  String name,
  double Function(AmbientParticles2DComponent) read,
  void Function(AmbientParticles2DComponent, double) write,
) => FieldDefinition(
  name: name,
  kind: FieldTypes.decimal,
  read: (c) => read(c as AmbientParticles2DComponent),
  write: (c, v) =>
      write(c as AmbientParticles2DComponent, (v as num).toDouble()),
  min: 0,
);
