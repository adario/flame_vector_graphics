import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/components/dot_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/components/star_field_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/shapes.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube.dart';

/// A star whose white dot can be tinted in warp colours, from
/// [TubeColors.starFar] to [TubeColors.starNear] as it comes closer.
///
/// The colours come in [bands], over the distances where the stars brighten,
/// from [StarFieldComponent.far] to [StarFieldComponent.bright]. It tints the
/// dot only when its band changes, so that it rarely makes a new filter.
mixin WarpStar on Component {
  /// How many warp colours there are.
  static const bands = 8;

  /// The warp colours, from the farthest band to the nearest.
  static final colors = [
    for (var band = 0; band < bands; band++)
      Color.lerp(TubeColors.starFar, TubeColors.starNear, band / (bands - 1))!,
  ];

  /// Returns the band of a star [distance] from the eye.
  static int bandAt(double distance) {
    const far = StarFieldComponent.far;
    const bright = StarFieldComponent.bright;
    final closeness = ((far - distance) / (far - bright)).clamp(0.0, 1.0);
    return (closeness * (bands - 1)).round();
  }

  /// The component that draws the dot.
  PathComponent get drawing;

  /// The band that the dot is tinted for, or -1 while it's white.
  int _band = -1;

  /// Tints the dot in the warp colour for [distance] from the eye, or makes
  /// it white again unless [warp].
  void warpTo(double distance, {bool warp = true}) {
    final band = warp ? bandAt(distance) : -1;
    if (band == _band) {
      return;
    }
    _band = band;
    if (band < 0) {
      drawing.paint.colorFilter = null;
    } else {
      drawing.tint(colors[band]);
    }
  }
}

/// A star: a white dot that streaks as it moves, in warp colours on a run
/// (see [WarpStar]).
///
/// It lies [point] away from the axis through the viewport's centre, and
/// [eyeDistance] from the eye along that axis, both in tube units. That axis
/// is the tube's, except for an open tube: the camera centres the open tube's
/// drawing instead.
class StarComponent(Offset point, double eyeDistance)
    extends DotComponent
    with WarpStar {
  this : super(TubeColors.star);

  /// How many times as wide as the tube's lines a star is, at the same
  /// distance.
  static const widthScale = 2.0;

  /// How many logical pixels longer a star is while [isSlow], so that drifting
  /// stars show as short streaks.
  static const slowLength = 1.0;

  Offset point = point;
  double eyeDistance = eyeDistance;

  /// Its distance from the eye the frame before, at least [eyeDistance].
  double cameFrom = eyeDistance;

  /// How bright it is, as its opacity, from 0 (unseen) to 1.
  double brightness = 0;

  /// Whether the star field moves slowly, which keeps the streaks short.
  bool isSlow = false;

  /// Whether it's in warp colours, as on a run.
  bool isWarp = false;

  /// Places it as a streak from where it was the frame before to where it is.
  ///
  /// It's [widthScale] times as wide as the tube's lines at its distance, and
  /// at most [widthScale] times [TubeView.rimPixels]. While [isSlow], its
  /// streak is at most as long as its width, plus [slowLength]. Its opacity is
  /// its [brightness], and its tint is its warp colour while [isWarp]. Setting
  /// them doesn't import its path again.
  @override
  void place() {
    final view = gameRef.view;
    final scale = view.scaleOf(eyeDistance);
    final before = view.scaleOf(cameFrom);
    // The streak's middle, between where it was and where it is, as the
    // scale it draws the point at.
    final middle = (scale + before) / 2;
    final width =
        widthScale *
        math.min(
          TubeView.rimPixels * view.devicePixel,
          view.lineWidthOf(eyeDistance),
        );
    final streak = point.distance * (scale - before);
    // Round the viewport's centre, where the camera looks.
    final centre = gameRef.camera.viewfinder.position;
    position.setValues(
      centre.x + point.dx * middle,
      centre.y + point.dy * middle,
    );
    angle = point.direction;
    // A logical pixel is a world unit at the camera's zoom of 1.
    final slow = slowLength / gameRef.camera.viewfinder.zoom;
    this.scale.setValues(
      width + (isSlow ? math.min(streak, width) + slow : streak),
      width,
    );
    drawing.opacity = brightness;
    warpTo(eyeDistance, warp: isWarp);
  }
}
