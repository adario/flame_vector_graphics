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

  /// Flashes after a rock hits its [shape].
  void glowFlash(Shape shape) {}
}

/// One of the lines that a [FlashComponent] draws: its [drawing] of the
/// flashing drawing's path, as a band of a glow's halo or core.
///
/// A band of the halo has its [halo] alpha, the alpha that the halo has
/// where the band is the innermost. A band of the core has none, and its
/// color moves [hot] of the way toward white, as the mesh renderer's core
/// does.
class FlashLine(
  final PathComponent drawing, {
  final double? halo,
  final double hot = 0,
});

/// A glow that flashes on a drawing, as Tube Runner's enemies flash.
///
/// Its [lines] draw the drawing's line again, over it. Where the renderer
/// draws glows, one line has the glow. Elsewhere, bands of wider lines stand
/// in for the glow's halo and narrower ones for its core, which shade as the
/// mesh renderer's glow does. A flash lights them and fades them out over
/// [RockStormExample.flashTime] with their opacity, which doesn't import the
/// path again. It draws nothing while it's dark.
class FlashComponent(Color color, final List<FlashLine> lines)
    extends PositionComponent {
  this {
    for (final line in lines) {
      add(line.drawing..paint.color = _colorOf(line, color, 0));
    }
    _color = color;
  }

  late Color _color;
  double _left = 0;

  /// Whether it's flashing, and so drawn.
  bool get lit => _left > 0;

  /// [line]'s color in [color], at [alpha].
  static Color _colorOf(FlashLine line, Color color, double alpha) {
    final white = math.max(color.r, math.max(color.g, color.b));
    final k = 0.9 * line.hot;
    return Color.from(
      alpha: alpha,
      red: color.r + (white - color.r) * k,
      green: color.g + (white - color.g) * k,
      blue: color.b + (white - color.b) * k,
    );
  }

  /// Lights the lines, to fade out over the flash's time, in [color] if
  /// given. A new color imports the paths again.
  void flash([Color? color]) {
    _left = RockStormExample.flashTime;
    if (color != null && color != _color) {
      _color = color;
      for (final line in lines) {
        line.drawing.paint.color = _colorOf(line, color, 0);
      }
    }
    _fade();
  }

  /// Sets the lines' opacity for the flash's strength.
  ///
  /// The bands are stacked, each over the wider ones, so each band's own
  /// alpha makes the stack's alpha the halo's where it's the innermost, and
  /// the stack's color the core's faded by the strength, as the mesh renderer
  /// fades it.
  void _fade() {
    final strength = _left / RockStormExample.flashTime;
    var under = 0.0;
    var hotUnder = 0.0;
    for (final line in lines) {
      final halo = line.halo;
      if (halo == null) {
        final hot = line.hot;
        line.drawing.opacity = hot <= hotUnder
            ? strength
            : strength * (hot - hotUnder) / (hot - strength * hotUnder);
        hotUnder = hot;
        continue;
      }
      final alpha = halo * strength;
      line.drawing.opacity = under >= 1
          ? 0
          : (1 - (1 - alpha) / (1 - under)).clamp(0.0, 1.0);
      under = alpha;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    if (_left > 0) {
      _left = math.max(0, _left - dt);
      _fade();
    }
  }

  @override
  void renderTree(Canvas canvas) {
    if (_left > 0) {
      super.renderTree(canvas);
    }
  }
}

/// The arena's walls along [points], in meters, drawn in [color].
class ArenaComponent(final List<Vector2> points, final Color color)
    extends StormBody {
  /// The least approach speed of a rock's hit that sounds, in meters a
  /// second, as in Revolute Pinball, so that rocks sliding along a wall
  /// don't sound. The game also plays each sound at most once a frame.
  static const soundingHit = 4.0;

  /// The flash of each wall, from the wall at [points] to the next point.
  late final List<FlashComponent> _flashes;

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
          userData: i,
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
    add(gameRef.drawing(path, color, width: width));
    // Each wall flashes on its own, as the ring's segments do: a flash of the
    // whole outline costs too much on the web. Round caps join the flashes
    // of neighboring walls as the outline's round joins do.
    addAll(
      _flashes = [
        for (var i = 0; i < points.length; i++)
          _wallFlash(points[i], points[(i + 1) % points.length], width),
      ],
    );
  }

  /// The flash of the wall from [start] to [end], with lines [width] wide.
  ///
  /// Its path starts at its origin, placed at [start]: a straight wall's
  /// bounds are 0 wide or high, so the drawing's anchor couldn't place a path
  /// that starts elsewhere along that axis.
  FlashComponent _wallFlash(Vector2 start, Vector2 end, double width) {
    final to = end - start;
    return gameRef.flashFor(
      Path()
        ..moveTo(0, 0)
        ..lineTo(to.x, to.y),
      color,
      width: width,
      cap: StrokeCap.round,
    )..position = start;
  }

  @override
  void glowFlash(Shape shape) {
    final i = shape.userData;
    if (i is int) {
      _flashes[i].flash();
    }
  }
}

/// A pop bumper at [center], which kicks the rocks that hit it away.
class BumperComponent(final Vector2 place, final Color color)
    extends StormBody {
  /// How fast a kick throws a rock away, in meters a second.
  static const kick = 9.0;

  late final FlashComponent _flash;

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
      gameRef.drawing(StormShapes.bumper, color),
      _flash = gameRef.flashFor(StormShapes.bumper, color),
    ]);
  }

  /// Flashes the bumper, after a hit.
  void flash() => _flash.flash();

  @override
  void glowFlash(Shape shape) => flash();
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

  late final FlashComponent _flash;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    addAll([
      gameRef.drawing(shape.path, color),
      _flash = gameRef.flashFor(shape.path, color),
    ]);
  }

  @override
  void glowFlash(Shape shape) => _flash.flash();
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
