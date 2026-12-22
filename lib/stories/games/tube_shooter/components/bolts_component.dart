import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/components/zapper_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/shapes.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/shooter_mode.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube_host.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube_shooter_example.dart';

/// Draws the zappers' bolts while they zap, each along its zapper's lane from
/// the zapper to the rim.
///
/// All the bolts share one path. On every frame of a pulse, this rebuilds the
/// path as a new component in the game's tube group. It skips the rebuild
/// while the world is paused and the view hasn't changed.
///
/// When the ship is lost, [fadeOut] keeps the bolts that ran, fading out
/// over [TubeHost.boltFadeTime].
class BoltsComponent()
    extends Component
    with HasGameRef<TubeHost>, InShooterMode {
  this : super(priority: 10);

  /// The random source for the bolts' zigzags.
  ///
  /// It's separate from [TubeShooterExample.random] so that drawing doesn't
  /// change the game's random sequence.
  final _random = math.Random(0);

  PathComponent? _bolts;
  int _version = -1;

  /// The bolts that ran when the ship was lost, and how long they still
  /// fade, in seconds.
  List<({int lane, double depth})> _fading = const [];
  double _fadeLeft = 0;

  /// Keeps the bolts that run now, to fade them out as the ship is lost,
  /// before their zappers go.
  void fadeOut() {
    _fading = _zapping();
    _fadeLeft = _fading.isEmpty ? 0 : TubeHost.boltFadeTime;
  }

  List<({int lane, double depth})> _zapping() => [
    for (final enemy in shooter.enemies)
      if (enemy is ZapperComponent && enemy.isZapping)
        (lane: enemy.lane, depth: enemy.depth),
  ];

  @override
  void update(double dt) {
    super.update(dt);
    final game = gameRef;
    final view = game.view;
    var bolts = _zapping();
    var alpha = 1.0;
    if (bolts.isNotEmpty) {
      _fading = const [];
      _fadeLeft = 0;
    } else if (_fadeLeft > 0) {
      _fadeLeft = math.max(0, _fadeLeft - dt);
      bolts = _fading;
      alpha = _fadeLeft / TubeHost.boltFadeTime;
    }
    if (bolts.isEmpty || alpha == 0) {
      _fading = const [];
      _bolts = shooter.replacePath(_bolts, null, TubeColors.bolts);
      return;
    }
    if (dt == 0 && view.version == _version && _bolts != null) {
      return;
    }
    _version = view.version;
    _bolts = shooter.replacePath(
      _bolts,
      view.boltsPath(bolts, _random),
      TubeColors.bolts.withValues(alpha: alpha),
      priority: 3,
    );
  }
}
