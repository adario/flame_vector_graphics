import 'dart:math' as math;

import 'package:flame/components.dart';

import 'package:flame_vector_graphics/stories/games/tube_runner/endless_tube.dart';

/// A shape down the middle of a lane of the tube, at its [mark], which the
/// game places with [placeAt] where the tube says it shows.
mixin TubePlaced on PositionComponent, HasVisibility {
  /// Where it is along the tube.
  TubeMark get mark;

  /// Shows it at [place], or hides it if null.
  void placeAt(ShapePlace? place) {
    isVisible = place != null;
    if (place == null) {
      return;
    }
    position.setValues(place.position.dx, place.position.dy);
    angle = place.angle;
    scale.splat(place.scale);
  }
}

/// A shape that [leave]s: it glides on down its lane, toward the eye, and
/// fades out.
///
/// Once it passes the ship, it fades out until it's wholly off the screen,
/// in at least [leastFadeTime]. When the ship is lost, it fades out over a
/// set time instead, wherever it is.
mixin LeavesTube on TubePlaced {
  /// The least time a fade out takes, in seconds of the game.
  static const leastFadeTime = 0.25;

  /// How far its shape reaches from its middle, at most, in lane widths.
  double get reach;

  /// Shows its shape at [opacity].
  void fade(double opacity);

  /// While it leaves: where it shows, how fast it glides, in tube units a
  /// second, how far behind the ship's ring it's gone, if that counts, how
  /// long it least takes to fade out, and how long it has faded.
  TubeMark? _leavingMark;
  double _leaveSpeed = 0;
  double? _goneBehind;
  double _fadeTime = leastFadeTime;
  double _leftFor = 0;

  /// Whether it leaves.
  bool get isLeaving => _leavingMark != null;

  /// Where the game places it: at its [mark], or where it glides while it
  /// leaves.
  TubeMark get shownMark => _leavingMark ?? mark;

  /// Starts leaving from where it is, gliding at [speed], to be gone
  /// [goneBehind] the ship's ring, or else after [fadeTime].
  void startLeaving(
    double speed,
    double? goneBehind, {
    double fadeTime = leastFadeTime,
  }) {
    _leavingMark = mark;
    _leaveSpeed = speed;
    _goneBehind = goneBehind;
    _fadeTime = fadeTime;
    _leftFor = 0;
  }

  /// Glides on over [dt] seconds, and fades out as [fadeOf] says, with the
  /// ship's ring at [flown]. Returns whether it's gone.
  bool leave(double dt, double flown) {
    final (:lane, :at, :flip, :across) = _leavingMark!;
    final glided = at - _leaveSpeed * dt;
    _leavingMark = (lane: lane, at: glided, flip: flip, across: across);
    _leftFor += dt;
    final opacity = fadeOf(flown - glided, _goneBehind, _leftFor, _fadeTime);
    if (isLoaded) {
      fade(opacity.clamp(0.0, 1.0));
    }
    return opacity <= 0;
  }

  /// Returns the opacity of a shape fading out, [behind] the ship's ring,
  /// after [time] seconds of fading: as the distance to [goneBehind] says,
  /// or as [fadeTime] does if that's more. Without [goneBehind], only
  /// [fadeTime] counts.
  static double fadeOf(
    double behind,
    double? goneBehind,
    double time,
    double fadeTime,
  ) {
    final timed = 1 - time / fadeTime;
    return goneBehind == null
        ? timed
        : math.max(1 - behind / goneBehind, timed);
  }
}
