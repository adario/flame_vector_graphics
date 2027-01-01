import 'dart:math' as math;
import 'dart:ui' show Color;

import 'package:flame/components.dart';
import 'package:flame/particles.dart';
import 'package:flame_vector_graphics/commons/spark_renderer.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/components/tube_placed.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/endless_tube.dart';

/// Sparks that fly in a fan from [mark], [startColor] turning to [color], as
/// Rock Storm's do. The mark stays there as the tube flies by.
///
/// They fly along the lane: toward the ship if [towardShip], or else away
/// from it. They're see-through from the start, as [opacity] says, so that
/// they don't hide the shots.
///
/// They come in one burst of [burstCount], or if it [streams], [streamRate]
/// a second until [end]. It removes itself once the last one is gone.
///
/// Its sizes and speeds are in lane widths, so the sparks grow as the mark
/// comes nearer. The game places it with [placeAt] where the tube says it
/// shows.
class RunnerSparksComponent(
  @override final TubeMark mark, {
  required final Color color,
  required final bool towardShip,
  final Color startColor = const Color(0xFFFFFFFF),
  final bool streams = false,

  /// The random numbers they fly by.
  final math.Random? random,
}) extends PositionComponent with HasVisibility, TubePlaced {
  /// How many sparks a burst has.
  static const burstCount = 12;

  /// How many sparks a stream has a second.
  static const streamRate = 30.0;

  /// How long the sparks last, in seconds of the game.
  static const lifespan = (0.25, 0.75);

  /// How fast they start, in lane widths a second.
  static const speed = (0.8, 3.0);

  /// How long and how wide their streaks are, in lane widths.
  static const streakLength = (0.08, 0.2);
  static const streakWidth = 0.025;

  /// How opaque they start.
  static const opacity = 0.4;

  /// How wide their fan is, in radians.
  static const fan = math.pi / 2;

  /// The emitters of each look, made once.
  static final _emitters =
      <
        ({Color start, Color color, bool towardShip, bool streams}),
        ParticleEmitter
      >{};
  static final _shrink = ParticleCurve(1, 0.2);

  static ParticleEmitter _emitterOf(
    Color start,
    Color color, {
    required bool towardShip,
    required bool streams,
  }) =>
      _emitters[(
        start: start,
        color: color,
        towardShip: towardShip,
        streams: streams,
      )] ??= ParticleEmitter(
        maxParticles: streams ? (streamRate * lifespan.$2).ceil() : burstCount,
        rate: streams ? streamRate : 0,
        bursts: [if (!streams) const EmitterBurst(0, burstCount)],
        lifespan: lifespan,
        speed: speed,
        // As in the game's shapes, y grows deeper down the tube.
        direction: towardShip ? -math.pi / 2 : math.pi / 2,
        spread: fan,
        drag: 2.5,
        size: streakLength,
        rotateToVelocity: true,
        scaleOverLife: _shrink,
        colorOverLife: ColorRamp([
          start.withValues(alpha: opacity),
          color.withValues(alpha: opacity),
          color.withValues(alpha: 0),
        ]),
      );

  late final _sparks = ParticleEmitterComponent(
    emitter: _emitterOf(
      startColor,
      color,
      towardShip: towardShip,
      streams: streams,
    ),
    renderer: SparkRenderer(width: streakWidth),
    removeOnFinish: false,
    random: random,
  );

  /// Whether no more sparks come, in a stream.
  bool _ended = false;

  /// Ends the stream. The sparks that are out fly on.
  void end() {
    _ended = true;
    _sparks.stop();
  }

  @override
  void onLoad() => add(_sparks);

  @override
  void update(double dt) {
    super.update(dt);
    if (_sparks.isFinished || (_ended && _sparks.particleCount == 0)) {
      removeFromParent();
    }
  }
}
