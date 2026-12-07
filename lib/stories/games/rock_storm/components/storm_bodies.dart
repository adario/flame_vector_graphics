import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame_forge2d/flame_forge2d.dart' hide World;
import 'package:flame_vector_graphics/commons/forge2d.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/rock_storm_example.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/storm_shapes.dart';

/// The bodies' collision categories.
abstract final class Category() {
  static const wall = 1 << 1;
  static const rock = 1 << 2;
  static const shot = 1 << 3;
  static const shard = 1 << 4;
  static const ring = 1 << 5;
  static const core = 1 << 6;
  static const bumper = 1 << 7;
}

/// A body of Rock Storm, drawn by path components that the game makes, and
/// found from its Box2D body through the body's user data.
abstract class StormBody({super.priority})
    extends BodyComponent<RockStormExample> {
  /// Whether the game is done with it, so that no more contacts count.
  bool dead = false;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    renderBody = false;
    body.userData = this;
  }

  /// Flashes after a rock hits its [shape], where the renderer draws glows.
  void glowFlash(Shape shape) {}
}

/// A glow that flashes over a drawing, as Tube Runner's enemies flash.
///
/// Its [halo] draws the drawing's line again, with a glow. A flash fades it
/// out over [RockStormExample.flashTime] with its opacity, back to the plain
/// line under it, which doesn't import the path again. The renderer skips it
/// while its opacity is 0. Add it after the drawing, so that it's drawn over
/// it.
class FlashComponent(final PathComponent halo) extends Component {
  this {
    add(halo..opacity = 0);
  }

  double _left = 0;

  /// Lights the halo, to fade out over the flash's time, in [color] if
  /// given. A new color imports the path again.
  void flash([Color? color]) {
    _left = RockStormExample.flashTime;
    if (color != null && color != halo.paint.color.withValues(alpha: 1)) {
      halo.paint.color = color;
    }
    halo.opacity = 1;
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_left > 0) {
      _left = math.max(0, _left - dt);
      halo.opacity = _left / RockStormExample.flashTime;
    }
  }
}

/// The arena's walls along [points], in meters, drawn in [color].
class ArenaComponent(final List<Vector2> points, final Color color)
    extends StormBody {
  FlashComponent? _flash;
  @override
  Body createBody() {
    final body = world.createBody(BodyDef());
    for (var i = 0; i < points.length; i++) {
      body.createShape(
        Segment(point1: points[i], point2: points[(i + 1) % points.length]),
        ShapeDef(
          material: SurfaceMaterial(friction: 0.1, restitution: 0.9),
          filter: Filter(categoryBits: Category.wall),
          enableContactEvents: true,
        ),
      );
    }
    return body;
  }

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    final path = Path()
      ..addPolygon([for (final p in points) p.toOffset()], true);
    const width = 1.5 * StormShapes.stroke;
    addAll([
      gameRef.drawing(path, color, width: width),
      ?_flash = gameRef.flashFor(path, color, width: width),
    ]);
  }

  @override
  void glowFlash(Shape shape) => _flash?.flash();
}

/// A pop bumper at [center], which kicks the rocks that hit it away.
class BumperComponent(final Vector2 place, final Color color)
    extends StormBody {
  /// How fast a kick throws a rock away, in meters a second.
  static const kick = 9.0;

  /// How long a bumper stays lit after a hit, in seconds.
  static const flashTime = 0.15;

  double _flash = 0;
  late final PathComponent _drawing;

  /// Its glow flash, which replaces the lit drawing where the renderer draws
  /// glows.
  FlashComponent? _glow;

  @override
  Body createBody() => world.createBody(BodyDef(position: place))
    ..createShape(
      Circle(radius: StormShapes.bumperRadius),
      ShapeDef(
        material: SurfaceMaterial(friction: 0, restitution: 1),
        filter: Filter(categoryBits: Category.bumper),
        enableContactEvents: true,
      ),
    );

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    addAll([
      _drawing = gameRef.drawing(StormShapes.bumper, color),
      ?_glow = gameRef.flashFor(StormShapes.bumper, color),
    ]);
  }

  /// Lights the bumper for [flashTime], or flashes its glow where the
  /// renderer draws glows.
  void flash() {
    if (_glow case final glow?) {
      glow.flash();
      return;
    }
    _flash = flashTime;
    _drawing.tint(const Color(0xFFFFFFFF));
  }

  @override
  void glowFlash(Shape shape) => flash();

  @override
  void update(double dt) {
    super.update(dt);
    if (_flash > 0) {
      _flash -= dt;
      if (_flash <= 0) {
        _drawing.paint.colorFilter = null;
      }
    }
  }
}

/// A rock of [size], outline [variant], which starts at [start] moving at
/// [velocity] and turning at [spin] radians a second, or continues from a
/// snapshot, if given.
class RockComponent({
  required final RockSize size,
  required final int variant,
  required final Vector2 start,
  required final Vector2 velocity,
  required final double spin,
  BodySnapshot? from,
}) extends StormBody {
  /// The snapshot that the rock continues from, if any.
  final BodySnapshot? _from = from;

  /// The rocks' colors, by size.
  static const colors = {
    RockSize.large: Color(0xFF7C9CFF),
    RockSize.medium: Color(0xFFFB7185),
    RockSize.small: Color(0xFFFDE047),
  };

  Color get color => colors[size]!;

  RockShape get shape => StormShapes.rocks[size]![variant];

  @override
  Body createBody() {
    final body = world.createBody(
      BodyDef(
        type: BodyType.dynamic,
        position: start,
        linearVelocity: velocity,
        angularVelocity: spin,
        linearDamping: 0.02,
      ),
    );
    for (final piece in shape.pieces) {
      body.createShape(
        Polygon(piece),
        ShapeDef(
          material: SurfaceMaterial(friction: 0.2, restitution: 0.8),
          filter: Filter(categoryBits: Category.rock),
          enableContactEvents: true,
          enableHitEvents: true,
        ),
      );
    }
    return body..goOnFrom(_from);
  }

  FlashComponent? _flash;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    addAll([
      gameRef.drawing(shape.path, color),
      ?_flash = gameRef.flashFor(shape.path, color),
    ]);
  }

  @override
  void glowFlash(Shape shape) => _flash?.flash();
}

/// An edge of something destroyed, which flies apart as the lines of an
/// explosion in a vector game do, tumbles, and fades out over [life]
/// seconds.
class ShardComponent({
  required final Edge edge,
  required final Vector2 start,
  required final double startAngle,
  required final Vector2 velocity,
  required final double spin,
  required final Color color,
  required final double life,
}) extends StormBody {
  double _age = 0;
  late final PathComponent _drawing;

  /// Whether it has faded out.
  bool get over => _age >= life;

  @override
  Body createBody() =>
      world.createBody(
        BodyDef(
          type: BodyType.dynamic,
          position: start,
          rotation: Rot.fromAngle(startAngle),
          linearVelocity: velocity,
          angularVelocity: spin,
          linearDamping: 0.4,
          angularDamping: 0.2,
          allowFastRotation: true,
        ),
      )..createShape(
        Polygon(edge.box),
        ShapeDef(
          density: 0.5,
          material: SurfaceMaterial(friction: 0.1, restitution: 0.6),
          filter: Filter(
            categoryBits: Category.shard,
            maskBits:
                Category.wall | Category.rock | Category.bumper | Category.ring,
          ),
        ),
      );

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    // White, tinted: every color shares the edge's import.
    add(
      _drawing = gameRef.drawing(edge.path, const Color(0xFFFFFFFF))
        ..tint(color),
    );
  }

  @override
  void update(double dt) {
    super.update(dt);
    _age += dt;
    // Fades out over the last half of its life.
    _drawing.opacity = (2 - 2 * _age / life).clamp(0.0, 1.0);
    if (over && !isRemoving) {
      removeFromParent();
    }
  }
}

/// A shot from the ship, which flies for [life] seconds and bounces off the
/// walls and bumpers up to [maxBounces] times.
class ShotComponent(
  final Vector2 start,
  final Vector2 velocity, {

  /// How long it has flown, in seconds.
  var double age = 0,

  /// How many times it has bounced, which multiplies its score.
  var int bounces = 0,
}) extends StormBody {
  static const speed = 42.0;
  static const radius = 0.2;
  static const life = 1.4;
  static const maxBounces = 2;
  static const color = Color(0xFFE0F2FE);

  late final PathComponent _drawing;

  @override
  Body createBody() =>
      world.createBody(
        BodyDef(
          type: BodyType.dynamic,
          position: start,
          linearVelocity: velocity,
          isBullet: true,
          fixedRotation: true,
        ),
      )..createShape(
        Circle(radius: radius),
        ShapeDef(
          density: 0.2,
          material: SurfaceMaterial(friction: 0, restitution: 1),
          filter: Filter(
            categoryBits: Category.shot,
            maskBits: Category.wall | Category.rock | Category.bumper,
          ),
          enableContactEvents: true,
        ),
      );

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    add(_drawing = gameRef.drawing(StormShapes.shot, color));
    _aim();
  }

  /// Points the dash along the shot's velocity.
  void _aim() {
    final v = body.linearVelocity;
    _drawing.angle = math.atan2(v.y, v.x);
  }

  @override
  void update(double dt) {
    super.update(dt);
    age += dt;
    _aim();
    if (age >= life && !isRemoving) {
      dead = true;
      removeFromParent();
    }
  }
}
