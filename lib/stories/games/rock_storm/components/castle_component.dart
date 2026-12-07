import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame_forge2d/flame_forge2d.dart' hide World;
import 'package:flame_vector_graphics/commons/forge2d.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/components/storm_bodies.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/storm_shapes.dart';

/// What a rock's hit did to a ring segment.
enum RingHit() {
  /// Nothing: the hit was too soft, or came during the segment's cooldown.
  none,

  /// It took some of the segment's strength, and the segment is still there.
  damaged,

  /// It took the segment's last strength, and the segment is gone.
  destroyed,
}

/// The shield ring round the castle's core: [StormShapes.ringSegments]
/// segments on a turning kinematic body, as in Cinematronics' Star Castle.
///
/// Rocks bounce off the segments. Each hard hit takes a segment's strength
/// down by the rock's damage, and a segment with none left is gone, leaving a
/// gap that rocks can reach the core through. [restore] brings them all back.
///
/// It continues from a snapshot, if given: its turn, and each segment's hits
/// and cooldown.
class RingComponent(final double spin, {RingSnapshot? from}) extends StormBody {
  /// How many hits a segment takes.
  static const strength = 3;

  /// The segments' colors from 1 hit left to [strength].
  static const colors = [
    Color(0xFFF87171),
    Color(0xFFFB923C),
    Color(0xFF22D3EE),
  ];

  /// The least approach speed of a hit that weakens a segment, in meters a
  /// second.
  static const hardHit = 2.5;

  /// The least approach speed of a hit that kicks a rock back out, in meters
  /// a second.
  static const kickHit = 3.0;

  /// How fast a kick throws a rock back out, in meters a second.
  static const kick = 5.0;

  /// How long a weakened segment ignores more hits, in seconds.
  static const hitCooldown = 0.1;

  /// Each segment's hits left, 0 when it's gone.
  final _left = List.filled(StormShapes.ringSegments, 0);
  final _cooldowns = List.filled(StormShapes.ringSegments, 0.0);
  final _shapes = List<Shape?>.filled(StormShapes.ringSegments, null);
  final _drawings = List<PathComponent?>.filled(
    StormShapes.ringSegments,
    null,
  );
  final _flashes = List<FlashComponent?>.filled(
    StormShapes.ringSegments,
    null,
  );

  /// The snapshot that the ring continues from, if any.
  final RingSnapshot? _from = from;

  /// How many segments are left.
  int get segmentsLeft => _left.where((left) => left > 0).length;

  /// Its turn, and each segment's hits left and cooldown.
  RingSnapshot get snapshot => (
    body: body.snapshot,
    left: List.of(_left),
    cooldowns: List.of(_cooldowns),
  );

  @override
  Body createBody() => world.createBody(
    BodyDef(type: BodyType.kinematic, angularVelocity: spin),
  );

  /// The turning speed, in radians a second.
  set spinSpeed(double value) => body.angularVelocity = value;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    restore();
    if (_from case final from?) {
      for (var i = 0; i < StormShapes.ringSegments; i++) {
        _left[i] = from.left[i];
        _cooldowns[i] = from.cooldowns[i];
        if (_left[i] == 0) {
          _remove(i);
        } else {
          _drawings[i]!.tint(colors[_left[i] - 1]);
        }
      }
      body.goOnFrom(from.body);
    }
  }

  /// Brings back every segment at full strength.
  void restore() {
    for (var i = 0; i < StormShapes.ringSegments; i++) {
      if (_left[i] == 0) {
        final angle = 2 * math.pi * i / StormShapes.ringSegments;
        _shapes[i] = body.createShape(
          Polygon([
            for (final point in StormShapes.segment.points)
              point.clone()..rotate(angle),
          ]),
          ShapeDef(
            material: SurfaceMaterial(friction: 0.3, restitution: 0.9),
            filter: Filter(categoryBits: Category.ring),
            enableContactEvents: true,
            enableHitEvents: true,
            userData: i,
          ),
        );
        add(
          _drawings[i] = gameRef.drawing(
            StormShapes.segment.path,
            const Color(0xFFFFFFFF),
            width: StormShapes.castleStroke,
          )..angle = angle,
        );
        add(
          _flashes[i] = gameRef.flashFor(
            StormShapes.segment.path,
            colors.last,
            width: StormShapes.castleStroke,
          )..angle = angle,
        );
      }
      _left[i] = strength;
      _cooldowns[i] = 0;
      _drawings[i]!.tint(colors.last);
    }
  }

  /// Takes [damage] hits off the segment whose shape is [shape], after a hit
  /// at [speed] meters a second, and returns what the hit did.
  RingHit hit(Shape shape, double speed, int damage) {
    final i = shape.userData;
    if (i is! int || _left[i] == 0 || _cooldowns[i] > 0 || speed < hardHit) {
      return RingHit.none;
    }
    _cooldowns[i] = hitCooldown;
    _left[i] = math.max(0, _left[i] - damage);
    if (_left[i] > 0) {
      _drawings[i]!.tint(colors[_left[i] - 1]);
      return RingHit.damaged;
    }
    _remove(i);
    return RingHit.destroyed;
  }

  /// Takes segment [i]'s shape and drawing away.
  void _remove(int i) {
    _shapes[i]?.destroy();
    _shapes[i] = null;
    _drawings[i]?.removeFromParent();
    _drawings[i] = null;
    _flashes[i]?.removeFromParent();
    _flashes[i] = null;
  }

  /// Flashes the segment whose shape is [shape], in its color.
  @override
  void glowFlash(Shape shape) {
    final i = shape.userData;
    if (i is int && _left[i] > 0) {
      _flashes[i]?.flash(colors[_left[i] - 1]);
    }
  }

  /// The angle that segment [shape] is at now, in the world.
  double angleOf(Shape shape) {
    final i = shape.userData;
    return body.angle +
        (i is int ? 2 * math.pi * i / StormShapes.ringSegments : 0);
  }

  @override
  void update(double dt) {
    super.update(dt);
    for (var i = 0; i < _cooldowns.length; i++) {
      if (_cooldowns[i] > 0) {
        _cooldowns[i] -= dt;
      }
    }
  }
}

/// The castle's core, which the ship sits in. A rock that reaches it costs a
/// life.
class CoreComponent() extends StormBody {
  static const color = Color(0xFFE0F2FE);
  static const flameColor = Color(0xFFFB923C);

  /// The ship, which turns to aim.
  final ship = PositionComponent();
  late final PathComponent _flame;
  late final PathComponent _core;
  late final FlashComponent _flash;

  @override
  void glowFlash(Shape shape) => _flash.flash();

  /// Whether the ship shows its flame, while it fires.
  set firing(bool value) => _flame.opacity = value ? 1 : 0;

  /// Whether the ship shows, which it doesn't after the game is over.
  set shipShown(bool value) => ship.scale.setAll(value ? 1 : 0);

  /// Fades the core to [opacity], as it blinks after a hit.
  set coreOpacity(double value) => _core.opacity = value;

  @override
  Body createBody() => world.createBody(BodyDef())
    ..createShape(
      Circle(radius: StormShapes.coreRadius),
      ShapeDef(
        filter: Filter(categoryBits: Category.core),
        enableContactEvents: true,
      ),
    );

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    const width = StormShapes.castleStroke;
    addAll([
      _core = gameRef.drawing(StormShapes.core, color, width: width),
      _flash = gameRef.flashFor(StormShapes.core, color, width: width),
    ]);
    ship.addAll([
      gameRef.drawing(StormShapes.ship.path, color, width: width),
      _flame = gameRef.drawing(StormShapes.flame, flameColor, width: width)
        ..opacity = 0,
    ]);
    add(ship);
  }
}

/// What a [RingComponent] in a game with another renderer continues from: its
/// body, and each segment's hits left and cooldown.
typedef RingSnapshot = ({
  BodySnapshot body,
  List<int> left,
  List<double> cooldowns,
});
