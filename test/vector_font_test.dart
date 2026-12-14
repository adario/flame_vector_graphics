// Checks the vector font's glyphs against the rules in its documentation.
import 'dart:math' as math;

import 'package:flame_vector_graphics/commons/vector_font.dart';
import 'package:flutter_test/flutter_test.dart';

/// Returns [polyline]'s points.
List<Offset> _points(String polyline) => [
  for (final point in polyline.split(' '))
    switch (point.split(',').map(double.parse).toList()) {
      [final x, final y] => Offset(x, y),
      _ => throw ArgumentError.value(point, 'point'),
    },
];

/// Returns the angle in degrees at [point] between its lines to [previous]
/// and to [next].
double _joinAngle(Offset previous, Offset point, Offset next) {
  final a = previous - point;
  final b = next - point;
  final cos = (a.dx * b.dx + a.dy * b.dy) / (a.distance * b.distance);
  return math.acos(cos.clamp(-1.0, 1.0)) * 180 / math.pi;
}

void main() {
  test('each glyph stays within the grid, and no join is sharper than '
      '60°', () {
    for (final MapEntry(key: char, value: polylines)
        in VectorFont.polylines.entries) {
      for (final polyline in polylines) {
        final points = _points(polyline);
        for (final point in points) {
          expect(
            point.dx >= 0 &&
                point.dx <= VectorFont.width &&
                point.dy >= 0 &&
                point.dy <= VectorFont.capHeight,
            isTrue,
            reason: '$char: $point is off the grid',
          );
        }
        for (var i = 1; i < points.length - 1; i++) {
          expect(
            _joinAngle(points[i - 1], points[i], points[i + 1]),
            greaterThanOrEqualTo(60 - 1e-9),
            reason: '$char: the join at ${points[i]} is sharper than 60°',
          );
        }
      }
    }
  });

  test('the settings panel finds a glyph for each of its signs', () {
    for (final char in ['(', ')', '<', '>', '∞']) {
      expect(VectorFont.glyph(char), isNotNull, reason: char);
    }
    expect(VectorFont.widthOf('∞'), VectorFont.width);
  });
}
