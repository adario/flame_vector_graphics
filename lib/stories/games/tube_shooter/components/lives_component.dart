import 'dart:ui';

import 'package:flame/components.dart';

import 'package:flame_vector_graphics/commons/example_game.dart';
import 'package:flame_vector_graphics/commons/vector_font.dart';
import 'package:flame_vector_graphics/commons/vector_text_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/components/player_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/shapes.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube_host.dart';

/// The lives left, at the bottom right of the camera's viewport: one ship
/// for each life, as tall as the digits of the texts at the bottom when it
/// lies flat, turned as the ship in the tube is.
///
/// The ships stand right to left, so a new life shows at the left end. A ship
/// that [flash]es shows in [flashColor] for [flashTime]. A lost life's ship
/// fades out over [PlayerComponent.fadeTime], as the ship in the tube does.
class LivesComponent({
  /// The line that the ships stand on, as [VectorTextComponent.line].
  final int line = 1,
}) extends PositionComponent with HasGameRef<TubeHost> {
  this : super(priority: -1);

  /// How wide each ship is, in cap heights of the texts at the bottom: as
  /// wide as makes it as tall as a digit when it lies flat.
  static final shipWidth = 1 / Shapes.ship.getBounds().height;

  /// The gap between two ships, in cap heights.
  static const gap = 0.4;

  /// How long a ship shows in [flashColor] after [flash], in seconds.
  static const flashTime = 1.5;
  static const flashColor = Color(0xFFFF2020);

  /// The middle of the ship's shape, about which it turns.
  static final _middle = Shapes.ship.getBounds().center;

  final _ships = <_LifeShip>[];

  /// The lives that the ships showed in the last update.
  int _shown = 0;

  @override
  Future<void> onLoad() async {
    const cap = TubeHost.hudCap;
    final bounds = Shapes.ship.getBounds();
    for (var i = 0; i < TubeHost.maxLives; i++) {
      final drawing = gameRef.pathComponent(
        Shapes.ship,
        Paint()
          ..style = PaintingStyle.stroke
          // As wide as the glyphs' strokes.
          ..strokeWidth = VectorFont.stroke / (VectorFont.capHeight * shipWidth)
          ..color = TubeColors.ship,
        position: Vector2(-_middle.dx, -_middle.dy),
        anchor: Anchor(
          -bounds.left / bounds.width,
          -bounds.top / bounds.height,
        ),
        maxSize: 3 * shipWidth * cap,
      );
      final ship = _LifeShip(drawing)
        ..position.setValues(-(i + 0.5) * (shipWidth + gap) * cap, 0)
        ..scale.splat(shipWidth * cap);
      _ships.add(ship);
      add(ship);
    }
  }

  @override
  void onParentResize(Vector2 maxSize) {
    super.onParentResize(maxSize);
    const cap = TubeHost.hudCap;
    // The ships' middles at half the cap height above the line's baseline.
    position.setValues(
      maxSize.x - StoryGame.hudMargin + gap * cap / 2,
      maxSize.y -
          StoryGame.hudMargin -
          line * VectorTextComponent.lineSpacing * cap -
          cap / 2,
    );
  }

  /// Shows the ship of life [index], counted from 0, in [flashColor] for
  /// [flashTime].
  void flash(int index) {
    if (index >= 0 && index < _ships.length) {
      _ships[index].flash = flashTime;
    }
  }

  @override
  void update(double dt) {
    super.update(dt);
    final angle = PlayerComponent.headingOn(
      gameRef.view.tube,
      gameRef.shipStep,
    );
    final lives = gameRef.lives;
    for (final (i, ship) in _ships.indexed) {
      ship
        ..lasts = i < lives
        ..angle = angle;
      if (i >= lives && i < _shown) {
        // A life lost since the last update.
        ship.fade = PlayerComponent.fadeTime;
      }
    }
    _shown = lives;
  }
}

/// One ship of [LivesComponent], about its middle.
class _LifeShip(final PathComponent drawing)
    extends PositionComponent
    with HasVisibility {
  /// How long it still shows in [LivesComponent.flashColor].
  double flash = 0;

  /// Whether it shows in [LivesComponent.flashColor] now.
  bool _red = false;

  /// Whether its life lasts, so that it shows fully.
  bool lasts = false;

  /// How long it still fades out after its life was lost.
  double fade = 0;

  @override
  Future<void> onLoad() async => add(drawing);

  @override
  void update(double dt) {
    if (lasts) {
      fade = 0;
    } else if (fade > 0) {
      fade -= dt;
    }
    // Visibility and opacity follow the same fade, so that the frame where
    // the fade ends hides it instead of showing it fully.
    isVisible = lasts || fade > 0;
    final opacity = lasts
        ? 1.0
        : (fade / PlayerComponent.fadeTime).clamp(0.0, 1.0);
    if (drawing.opacity != opacity) {
      drawing.opacity = opacity;
    }
    if (flash > 0) {
      flash -= dt;
    }
    final red = flash > 0;
    if (red == _red) {
      return;
    }
    _red = red;
    if (red) {
      drawing.tint(LivesComponent.flashColor);
    } else {
      drawing.paint.colorFilter = null;
    }
  }
}
