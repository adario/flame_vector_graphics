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

/// A shape that, once it passes the ship, [leave]s: it glides on down its
/// lane, toward the eye, and fades out until it's wholly off the screen, in
/// at least [leastFadeTime].
mixin LeavesTube on TubePlaced {
  /// The least time a fade out takes, in seconds of the game.
  static const leastFadeTime = 0.25;

  /// How far its shape reaches from its middle, at most, in lane widths.
  double get reach;

  /// Shows its shape at [opacity].
  void fade(double opacity);

  /// While it leaves: where it shows, how fast it glides, in tube units a
  /// second, and how far behind the ship's ring it's gone.
  TubeMark? _leavingMark;
  double _leaveSpeed = 0;
  double _goneBehind = 0;
  double _leftFor = 0;

  /// Whether it leaves.
  bool get isLeaving => _leavingMark != null;

  /// Where the game places it: at its [mark], or where it glides while it
  /// leaves.
  TubeMark get shownMark => _leavingMark ?? mark;

  /// Starts leaving from where it is, gliding at [speed], to be gone
  /// [goneBehind] the ship's ring.
  void startLeaving(double speed, double goneBehind) {
    _leavingMark = mark;
    _leaveSpeed = speed;
    _goneBehind = goneBehind;
    _leftFor = 0;
  }

  /// Glides on over [dt] seconds, and fades out from the ship's ring, at
  /// [flown], to where it's gone, or over [leastFadeTime] if that's longer.
  /// Returns whether it's gone.
  bool leave(double dt, double flown) {
    final (:lane, :at, :flip, :across) = _leavingMark!;
    final glided = at - _leaveSpeed * dt;
    _leavingMark = (lane: lane, at: glided, flip: flip, across: across);
    _leftFor += dt;
    final opacity = fadeOf(flown - glided, _goneBehind, _leftFor);
    if (isLoaded) {
      fade(opacity.clamp(0.0, 1.0));
    }
    return opacity <= 0;
  }

  /// Returns the opacity of a shape fading out, [behind] the ship's ring,
  /// that's gone [goneBehind] it, after [time] seconds of fading: as the
  /// distance says, or as [leastFadeTime] does if that's more.
  static double fadeOf(double behind, double goneBehind, double time) =>
      math.max(1 - behind / goneBehind, 1 - time / leastFadeTime);
}
