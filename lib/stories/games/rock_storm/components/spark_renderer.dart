import 'dart:math' as math;
import 'dart:typed_data';
import 'dart:ui';

import 'package:flame/particles.dart';

/// Draws each particle as a streak along its velocity, [width] wide and as
/// long as its size, in its color, all in one `drawVertices` call.
///
/// The streaks are vector quads, so they stay sharp at any zoom, as the
/// game's lines do.
class SparkRenderer({final double width = 0.12}) extends ParticleRenderer {
  final _paint = Paint()..blendMode = BlendMode.plus;
  Float32List _positions = Float32List(0);
  Int32List _colors = Int32List(0);

  @override
  void render(Canvas canvas, ParticleBuffer particles) {
    final count = particles.length;
    if (count == 0) {
      return;
    }
    // Two triangles, of 3 points of 2 coordinates, per streak.
    if (_positions.length < count * 12) {
      _positions = Float32List(particles.capacity * 12);
      _colors = Int32List(particles.capacity * 6);
    }
    final half = width / 2;
    for (var i = 0; i < count; i++) {
      final angle = particles.rotation[i];
      final length = particles.size[i];
      final cos = math.cos(angle);
      final sin = math.sin(angle);
      final x = particles.posX[i];
      final y = particles.posY[i];
      // The streak runs from the particle back along its velocity.
      final tailX = x - cos * length;
      final tailY = y - sin * length;
      final nx = -sin * half;
      final ny = cos * half;
      final p = i * 12;
      _positions
        ..[p] = x + nx
        ..[p + 1] = y + ny
        ..[p + 2] = x - nx
        ..[p + 3] = y - ny
        ..[p + 4] = tailX + nx
        ..[p + 5] = tailY + ny
        ..[p + 6] = x - nx
        ..[p + 7] = y - ny
        ..[p + 8] = tailX - nx
        ..[p + 9] = tailY - ny
        ..[p + 10] = tailX + nx
        ..[p + 11] = tailY + ny;
      final color = particles.color[i];
      _colors.fillRange(i * 6, i * 6 + 6, color);
    }
    canvas.drawVertices(
      Vertices.raw(
        VertexMode.triangles,
        Float32List.sublistView(_positions, 0, count * 12),
        colors: Int32List.sublistView(_colors, 0, count * 6),
      ),
      BlendMode.dst,
      _paint,
    );
  }
}
