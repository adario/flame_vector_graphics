import 'dart:math' as math;
import 'dart:ui';

/// A level of Rock Storm: the arena's shape, its bumpers, and how the rocks
/// come.
///
/// The arena's points and the bumpers' places are in units of the arena's
/// half width and half height, from -1 to 1, so that the level stretches to
/// any screen.
class const StormLevel({
  /// The name the HUD shows.
  required final String name,

  /// The arena's outline, clockwise on screen.
  required final List<Offset> arena,

  /// Where the pop bumpers are.
  required final List<Offset> bumpers,

  /// The arena's line color.
  required final Color color,

  /// The arena's outline when the arena is square, if it isn't [arena].
  final List<Offset>? squareArena,

  /// How many large rocks the level's wave has, the first time round the
  /// levels. Each time after, it has 2 more.
  final int rocks = 4,

  /// How strongly the castle pulls the rocks, in meters a second squared.
  final double pull = 2.0,

  /// How fast the shield ring turns, in radians a second. Its sign is the
  /// direction.
  final double ringSpin = 0.5,
}) {
  /// The arena's outline, [squareArena] if the arena is [square].
  List<Offset> outline({required bool square}) =>
      square ? squareArena ?? arena : arena;
}

/// Returns the points of a regular polygon of [sides], starting at [start]
/// radians.
List<Offset> _polygon(int sides, {double start = 0}) => [
  for (var i = 0; i < sides; i++)
    Offset(
      math.cos(start + 2 * math.pi * i / sides),
      math.sin(start + 2 * math.pi * i / sides),
    ),
];

/// The half side of the regular octagon that fills a square arena, with its
/// straight sides along the arena's edges.
const _octagonSide = math.sqrt2 - 1;

/// The levels, in order. After the last, the waves start again at the first,
/// faster.
final levels = [
  const StormLevel(
    name: 'OCTAGON',
    arena: [
      Offset(-0.7, -1),
      Offset(0.7, -1),
      Offset(1, -0.6),
      Offset(1, 0.6),
      Offset(0.7, 1),
      Offset(-0.7, 1),
      Offset(-1, 0.6),
      Offset(-1, -0.6),
    ],
    // Regular: all its sides are the same length.
    squareArena: [
      Offset(-_octagonSide, -1),
      Offset(_octagonSide, -1),
      Offset(1, -_octagonSide),
      Offset(1, _octagonSide),
      Offset(_octagonSide, 1),
      Offset(-_octagonSide, 1),
      Offset(-1, _octagonSide),
      Offset(-1, -_octagonSide),
    ],
    bumpers: [
      Offset(-0.55, -0.55),
      Offset(0.55, -0.55),
      Offset(0.55, 0.55),
      Offset(-0.55, 0.55),
    ],
    color: Color(0xFF38BDF8),
  ),
  StormLevel(
    name: 'HEXAGON',
    // Stretched so that its flat top and bottom reach the arena's edges.
    arena: [
      for (final point in _polygon(6))
        point.scale(1, 1 / math.sin(math.pi / 3)),
    ],
    bumpers: const [
      Offset(-0.55, 0),
      Offset(0.55, 0),
      Offset(0, -0.75),
      Offset(0, 0.75),
    ],
    color: const Color(0xFFA78BFA),
    rocks: 5,
    pull: 2.4,
    ringSpin: -0.6,
  ),
  const StormLevel(
    name: 'CROSS',
    arena: [
      Offset(-0.4, -1),
      Offset(0.4, -1),
      Offset(0.4, -0.4),
      Offset(1, -0.4),
      Offset(1, 0.4),
      Offset(0.4, 0.4),
      Offset(0.4, 1),
      Offset(-0.4, 1),
      Offset(-0.4, 0.4),
      Offset(-1, 0.4),
      Offset(-1, -0.4),
      Offset(-0.4, -0.4),
    ],
    bumpers: [
      Offset(0, -0.72),
      Offset(0.72, 0),
      Offset(0, 0.72),
      Offset(-0.72, 0),
    ],
    color: Color(0xFF34D399),
    rocks: 5,
    pull: 2.8,
    ringSpin: 0.7,
  ),
  StormLevel(
    name: 'ROUND',
    arena: _polygon(20),
    bumpers: [
      for (final point in _polygon(6, start: math.pi / 6)) point * 0.6,
    ],
    color: const Color(0xFFFBBF24),
    rocks: 6,
    pull: 3.2,
    ringSpin: -0.8,
  ),
];
