import 'dart:math' as math;

import 'package:flame/extensions.dart';
import 'package:flame/geometry.dart' show convexPieces;
import 'package:flame_vector_graphics/commons/forge2d.dart';

/// A rock's size class: its radius in meters, its score, the hits that it
/// takes off a ring segment, and what it splits into.
enum RockSize(final double radius, final int score, final int damage) {
  large(3.2, 20, 2),
  medium(1.8, 50, 1),
  small(1.0, 100, 1);

  /// The size it splits into, or null for the smallest.
  RockSize? get next => switch (this) {
    large => medium,
    medium => small,
    small => null,
  };
}

/// An outline that flies apart into its edges, as the lines of an
/// explosion in a vector game do: its [points], in meters about its origin,
/// clockwise on screen, and its path.
class Outline(final List<Vector2> points) {
  late final Path path = StormShapes._closed(points);

  /// Its edges, each made once.
  late final List<Edge> edges = [
    for (var i = 0; i < points.length; i++)
      Edge(points[i], points[(i + 1) % points.length]),
  ];
}

/// An edge of an [Outline] from [a] to [b], as a body of its own: its [path]
/// and its Box2D [box] are about its [middle].
class Edge(final Vector2 a, final Vector2 b) {
  /// The middle of the edge, in its outline's coordinates.
  late final Vector2 middle = (a + b)..scale(0.5);

  /// The edge as a line about [middle].
  ///
  /// A line exactly along an axis would have an empty bounds side, so such a
  /// line tilts by a hair.
  late final Path path = () {
    final half = (b - a)..scale(0.5);
    if (half.x.abs() < 1e-3) {
      half.x = 1e-3;
    }
    if (half.y.abs() < 1e-3) {
      half.y = 1e-3;
    }
    return Path()
      ..moveTo(-half.x, -half.y)
      ..lineTo(half.x, half.y);
  }();

  /// A thin box round the line, for Box2D.
  late final List<Vector2> box = () {
    final half = (b - a)..scale(0.5);
    final across = Vector2(-half.y, half.x)
      ..normalize()
      ..scale(0.08);
    return [half + across, -half + across, -half - across, half - across];
  }();
}

/// A rock outline, with its convex pieces for Box2D, in meters about its
/// center.
class RockShape(super.points, final List<List<Vector2>> pieces) extends Outline;

/// The game's vector shapes, in meters, made once so that every component of
/// a shape shares one path, and so one import.
abstract final class StormShapes() {
  /// The width of every line, in meters.
  static const stroke = 0.22;

  /// The width of the castle's lines, a little thinner: its ring's, its
  /// core's and the ship's, in meters.
  static const castleStroke = 0.16;

  /// How many outlines each rock size has.
  static const rockVariants = 6;

  /// The rock outlines of each size, [rockVariants] per size.
  ///
  /// They're random but the same on every run, from a fixed seed.
  static final rocks = {
    for (final size in RockSize.values)
      size: [
        for (var i = 0; i < rockVariants; i++)
          _rock(size.radius, math.Random(97 * size.index + i)),
      ],
  };

  /// Returns a jagged rock of about [radius] meters: 11 points round its
  /// center at random distances, with two dents.
  static RockShape _rock(double radius, math.Random random) {
    const count = 11;
    final dents = {random.nextInt(count), random.nextInt(count)};
    final points = [
      for (var i = 0; i < count; i++)
        Vector2(1, 0)
          ..rotate(
            (i + 0.5 * (random.nextDouble() - 0.5)) * 2 * math.pi / count,
          )
          ..scale(
            radius *
                (dents.contains(i)
                    ? 0.55 + 0.1 * random.nextDouble()
                    : 0.82 + 0.2 * random.nextDouble()),
          ),
    ];
    return RockShape(
      points,
      convexPieces(
        points,
        minDistance: 4 * linearSlop,
        minWidth: 2 * linearSlop,
      ).where((piece) => pieceSide(piece) >= minPieceSide).toList(),
    );
  }

  /// A shot: a thin bolt along x, its tip just ahead of the body's center.
  static final shot = _closed([
    Vector2(-1, 0),
    Vector2(0, -0.12),
    Vector2(0.25, 0),
    Vector2(0, 0.12),
  ]);

  /// The ship in the castle's middle, pointing along x.
  static final ship = Outline([
    Vector2(2.1, 0),
    Vector2(-1.3, 1.25),
    Vector2(-0.8, 0),
    Vector2(-1.3, -1.25),
  ]);

  /// The ship's flame, behind it, while it fires.
  static final flame = Path()
    ..moveTo(-0.85, -0.5)
    ..lineTo(-1.7, 0)
    ..lineTo(-0.85, 0.5);

  /// The radius of the castle's core, which the ship sits in.
  static const coreRadius = 2.3;

  static final core = Path()
    ..addOval(Rect.fromCircle(center: Offset.zero, radius: coreRadius));

  /// The castle's ring of shield segments.
  static const ringRadius = 7.0;
  static const ringWidth = 0.8;
  static const ringSegments = 16;

  /// One shield segment, as a quad from its inner to its outer arc, centered
  /// on the x axis.
  static final segment = Outline(_segmentPoints());

  static List<Vector2> _segmentPoints() {
    const half = math.pi / ringSegments;
    const inner = ringRadius - ringWidth / 2;
    const outer = ringRadius + ringWidth / 2;
    return [
      Vector2(inner * math.cos(-half), inner * math.sin(-half)),
      Vector2(outer * math.cos(-half), outer * math.sin(-half)),
      Vector2(outer * math.cos(half), outer * math.sin(half)),
      Vector2(inner * math.cos(half), inner * math.sin(half)),
    ];
  }

  /// A pop bumper: two rings.
  static const bumperRadius = 1.6;

  static final bumper = Path()
    ..addOval(Rect.fromCircle(center: Offset.zero, radius: bumperRadius))
    ..addOval(
      Rect.fromCircle(center: Offset.zero, radius: 0.55 * bumperRadius),
    );

  static Path _closed(List<Vector2> points) =>
      Path()..addPolygon([for (final p in points) p.toOffset()], true);
}
