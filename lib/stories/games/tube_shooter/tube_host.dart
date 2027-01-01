import 'dart:async';
import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame_gamepads/flame_gamepads.dart';
import 'package:flame_vector_graphics/commons/example_game.dart';
import 'package:flame_vector_graphics/commons/game_music.dart';
import 'package:flame_vector_graphics/commons/game_sounds.dart';
import 'package:flame_vector_graphics/commons/svg_renderers.dart';
import 'package:flame_vector_graphics/commons/vector_text_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/components/lives_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/components/player_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/shapes.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/sounds.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube_glow.dart';
import 'package:flame_vector_rasterizer/flame_vector_rasterizer.dart';
import 'package:flutter/foundation.dart'
    show TargetPlatform, defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult, MediaQuery;
import 'package:gamepads/gamepads.dart'
    show GamepadAxis, GamepadButton, Gamepads, NormalizedGamepadEvent;

/// The game base that Tube Shooter and Tube Runner share.
///
/// It holds:
/// - the view of the tube, the score and the lives;
/// - the texts at the bottom, READY and Game Over;
/// - the player's keys, drags, taps, scrolls and gamepads;
/// - the glow and the sounds;
/// - the components that draw shapes and quads.
///
/// Each frame, [update] fits the view, applies the game's rules with
/// [advance], updates the components, then calls [afterUpdate] and shows
/// the tube's name, the lives and the score. Subclasses say when the game
/// waits for the player, and what ends the wait (see [isWaiting]).
abstract class TubeHost({required super.status, math.Random? random})
    extends ExampleGame
    with
        DragCallbacks,
        ScrollCallbacks,
        KeyboardEvents,
        GamepadCallbacks,
        PathComponents<ExampleWorld> {
  /// The seconds from the ship's destruction to its return.
  static const respawnTime = 1.5;

  /// How long the zappers' bolts show at the start of a pulse before they
  /// destroy the ship, in seconds of the pulse's clock, so that the player
  /// sees what destroyed it.
  static const boltGrace = 0.2;

  /// How long the zappers' bolts take to fade out when the ship is lost, in
  /// seconds.
  static const boltFadeTime = 0.5;

  static const startLives = 3;

  /// The cap height, in logical pixels, of the texts at the bottom.
  static const hudCap = 12.0;

  /// The cap height, in logical pixels, of the texts at the middle, such as
  /// READY and Game Over.
  static const bannerCap = VectorTextComponent.maxCapHeight;

  /// How far a drag goes to move the ship one lane, in logical pixels.
  static const dragPerLane = 40.0;

  /// How close to the centre of the tube's near end a finger that [circles]
  /// stops steering, as a fraction of the near end's size.
  ///
  /// That close to the centre, small moves swing the finger's angle round it
  /// too much.
  static const circleHole = 0.3;

  /// How fast the gap between a finger that [circles] and the ship closes,
  /// as a fraction of the angle that the finger sweeps, or of the distance
  /// that it moves across a tube that [Tube.runsAcross].
  ///
  /// Until the ship is under the finger, it moves at between half and one
  /// and a half times the finger's speed.
  static const circleCatchUp = 0.5;

  /// Whether a finger moves the ship by circling round the centre of the
  /// tube's near end instead of dragging sideways, as on Android and iOS.
  ///
  /// On a tube that [Tube.runsAcross], such as the Floor, the ship follows
  /// the finger across instead.
  static bool get circles => switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS => true,
    _ => false,
  };

  /// The longest a drag can last and still count as a tap, in seconds.
  static const tapTime = 0.25;

  /// The farthest a drag can move and still count as a tap, in logical
  /// pixels.
  static const tapSlop = 10.0;

  /// The most seconds between the two taps of a double tap.
  static const doubleTapTime = 0.35;

  /// How far a gamepad's left stick tilts before it aims the ship, from 0 to
  /// 1: less is the stick at rest, whose angle wanders.
  static const stickDeadZone = 0.25;

  /// How fast a gamepad's left stick moves the ship to where it points, at
  /// most, in lanes a second: as fast as a held key at its top speed.
  static const stickSpeed = 10.0;

  /// How far a gamepad's button or trigger goes down to count as pressed,
  /// from 0 to 1.
  static const padPress = 0.5;

  /// The glow of the shapes' lines: 3 times as wide as the lines, and
  /// thinner with depth as the lines are.
  static const lineGlow = VectorRasterizerGlow.widths(3);

  /// The glow of the lines of the tube, its lane, the spikes and the bolts:
  /// twice as wide as the lines, and thinner with depth as the lines are.
  static const tubeGlow = VectorRasterizerGlow.widths(2);

  final math.Random random = random ?? math.Random();

  final view = TubeView();

  int score = 0;
  int lives = startLives;

  /// The most lives that [lifeScore] awards up to.
  static const maxLives = 5;

  /// The points between two extra lives.
  int get lifeScore;

  /// How many times the score had reached [lifeScore] when [_awardLives]
  /// last looked, or null before it first looks, as after a renderer switch.
  int? _lifeScores;

  /// The tube's name, at the bottom left, above [roundText].
  final tubeText = VectorTextComponent(capHeight: hudCap, line: 1, left: true);

  /// The round, or the time, at the bottom left.
  final roundText = VectorTextComponent(capHeight: hudCap, line: 0, left: true);

  /// The lives left and the score, at the bottom right.
  final livesShips = LivesComponent();
  final scoreText = VectorTextComponent(capHeight: hudCap, line: 0);

  /// READY, in the camera's viewport while the game waits for the player.
  final readyText = VectorTextComponent(text: 'READY', capHeight: bannerCap);

  /// Game Over, in the camera's viewport while the game is over.
  final gameOverText = VectorTextComponent(
    text: 'GAME OVER',
    capHeight: bannerCap,
  );

  /// Whether the player can move the ship.
  bool get canMove;

  /// Whether drags, circles and scrolls move the ship: when it [canMove] and
  /// the world moves, as held keys move it only then.
  bool get _inputMoves => canMove && world.timeScale > 0;

  /// Whether the game waits for the player at READY or Game Over, so that a
  /// tap ends the wait instead of firing.
  bool get isWaiting;

  /// Whether the game waits at READY, where any key except a modifier ends
  /// the wait.
  bool get isReady;

  /// Whether the game is over.
  ///
  /// Enter then ends the wait.
  bool get isOver;

  /// Whether the world stands still at Game Over, whatever [speed] is.
  bool get standsStill => false;

  /// Ends a wait: starts a new game if the game is over, or else starts
  /// play.
  void endWait();

  /// Moves the ship [lanes] round the tube, which may be a fraction of a
  /// lane.
  void moveShipBy(double lanes);

  /// The step round the tube that the ship is on, with
  /// [PlayerComponent.stepsPerLane] steps to a lane.
  int get shipStep;

  /// Called when [isFiring] may have changed.
  void onFiringChanged() {}

  /// Called on a double tap, while the game isn't waiting.
  void onDoubleTap() {}

  /// Called on Enter, while the game isn't over.
  void onEnter() {}

  /// Applies the game's rules over [dt] seconds of the world's time, before
  /// the world's components update.
  void advance(double dt) {}

  /// How many times as fast as at first a morphing tube morphs: see
  /// [morphTime].
  double get morphPace => 1;

  /// Whether a morphing tube stays at its first keyframe for now, and then
  /// for [morphDelay] more.
  bool get holdsMorph => false;

  /// How long a morphing tube takes to [Tube.morph] from one keyframe to the
  /// next at a [morphPace] of 1, in seconds of the world's time, and the
  /// least it takes as the pace grows.
  static const morphTime = 2.0;
  static const leastMorphTime = 1.0;

  /// How long a morphing tube stays at its first keyframe before it starts
  /// to morph, in seconds of the world's time.
  static const morphDelay = 2.0;

  /// The tube that [_morph] last saw, how long it still stays at its first
  /// keyframe, and how far it has morphed, in keyframes.
  Tube? _morphed;
  double _morphWait = 0;
  double _morphKeys = 0;

  /// Returns how long a morphing tube takes from one keyframe to the next:
  /// [morphTime], shorter as [morphPace] grows, down to [leastMorphTime].
  double get _keyTime {
    final pace = morphPace;
    if (pace <= 0) {
      return morphTime;
    }
    return math.max(leastMorphTime, morphTime / pace);
  }

  /// Morphs the view's tube, if it morphs, over [dt] seconds of the world's
  /// time, on to its next keyframe every [_keyTime], starting from its first
  /// after [morphDelay], or after [morphDelay] once it no longer
  /// [holdsMorph]. A tube left behind goes back to its first keyframe.
  void _morph(double dt) {
    final tube = view.tube;
    if (!identical(tube, _morphed)) {
      if (_morphed case final left? when left.morphs) {
        left.morph(0);
      }
      _morphed = tube;
      _morphWait = morphDelay;
      _morphKeys = 0;
    }
    if (holdsMorph) {
      _morphWait = morphDelay;
    }
    if (!tube.morphs || dt == 0) {
      return;
    }
    final waited = math.min(dt, _morphWait);
    _morphWait -= waited;
    _morphKeys += (dt - waited) / _keyTime;
    tube.morph(_morphKeys);
    view.invalidate();
  }

  /// Does what updates would do in a moving world, for a change of the lines'
  /// glow while the world is paused and doesn't update.
  void updateStillLines() {}

  /// Called after the components have updated, [dt] seconds after the last
  /// frame.
  void afterUpdate(double dt) {}

  /// The Speed knob's value. It sets the world's time scale, except while the
  /// world [standsStill].
  @override
  double get speed => _speed;
  double _speed = 1;

  @override
  set speed(double value) {
    _speed = value;
    if (!standsStill) {
      world.timeScale = value;
    }
  }

  /// The Flight speed knob's value: how fast Tube Runner's ship flies at
  /// first, in tube units a second.
  double flightSpeed = defaultFlightSpeed;
  static const defaultFlightSpeed = 1.5;

  /// The Stars knob's value: how many stars there are, around Tube Shooter's
  /// tube and on Tube Runner's flight.
  int starCount = defaultStarCount;
  static const defaultStarCount = 500;

  /// How many paths the game made in the last second, as the status bar
  /// shows: see [countPath].
  int get pathsPerSecond => _pathsPerSecond;
  int _pathsPerSecond = 0;
  int _paths = 0;
  double _pathsTime = 0;

  /// Counts a path that the game made, for [pathsPerSecond].
  void countPath() => _paths++;

  @override
  Iterable<String> get exampleStats => ['$_pathsPerSecond paths/s'];

  /// The game's own time, for timing taps. The Speed knob doesn't scale it.
  double _clock = 0;

  /// Each drag's start time and distance moved, to tell taps from drags.
  final _drags = <int, ({double start, double distance})>{};

  /// For each circling finger (see [circles]), its last angle round the
  /// centre of the tube's near end, unwound as it goes round, and the gap
  /// angle from the finger to the ship, which closes as the finger sweeps.
  ///
  /// A finger that hasn't steered yet has no entry.
  final _circlings = <int, ({double angle, double gap})>{};

  /// For each finger that [circles] across a tube that [Tube.runsAcross],
  /// its last x, in tube units, and the gap from the finger to the ship
  /// across, which closes as the finger moves.
  ///
  /// A finger that hasn't steered yet has no entry.
  final _slides = <int, ({double x, double gap})>{};

  /// The angle of each of the ship's steps round the centre of
  /// [_anglesTube]'s near end, where a finger points to move the ship to that
  /// step.
  ///
  /// On an open tube, the angles are unwound from the first step. [_nearEnd]
  /// is the near end's size: the distance of its farthest corner. Both are
  /// fitted again each time on a tube that [Tube.morphs].
  List<double> _stepAngles = const [];
  double _nearEnd = 0;
  Tube? _anglesTube;

  /// When the last tap was, for double taps.
  double _lastTap = double.negativeInfinity;

  /// The pointers that went down while the game was waiting at READY or Game
  /// Over.
  ///
  /// Each ends the wait when it goes up, as a tap. Pointers that were already
  /// down don't.
  final _waitPointers = <int>{};

  /// The pointers that went down while the game wasn't waiting. The ship
  /// fires while any of them is down, or while one of [_fireKeys] is held.
  final _firePointers = <int>{};

  /// The keys that move the ship, fire and end the game's waits, identified
  /// by their places on the keyboard, whatever its layout.
  static final _leftKeys = {
    PhysicalKeyboardKey.arrowLeft,
    PhysicalKeyboardKey.keyA,
  };
  static final _rightKeys = {
    PhysicalKeyboardKey.arrowRight,
    PhysicalKeyboardKey.keyD,
  };

  /// Space, and Up, Down, W and S, so that one hand on either side of the
  /// keyboard both moves the ship and fires.
  static final _fireKeys = {
    PhysicalKeyboardKey.space,
    PhysicalKeyboardKey.arrowUp,
    PhysicalKeyboardKey.arrowDown,
    PhysicalKeyboardKey.keyW,
    PhysicalKeyboardKey.keyS,
  };
  static final _enterKeys = {
    PhysicalKeyboardKey.enter,
    PhysicalKeyboardKey.numpadEnter,
  };

  /// The keys that don't end a wait for the player on their own.
  static final _modifierKeys = {
    PhysicalKeyboardKey.shiftLeft,
    PhysicalKeyboardKey.shiftRight,
    PhysicalKeyboardKey.controlLeft,
    PhysicalKeyboardKey.controlRight,
    PhysicalKeyboardKey.altLeft,
    PhysicalKeyboardKey.altRight,
    PhysicalKeyboardKey.metaLeft,
    PhysicalKeyboardKey.metaRight,
    PhysicalKeyboardKey.capsLock,
    PhysicalKeyboardKey.fn,
  };

  /// The held keys that went down while the game had the focus.
  final _heldKeys = <PhysicalKeyboardKey>{};

  /// The gamepad buttons that fire while held.
  static const _padFireButtons = {GamepadButton.a, GamepadButton.rightTrigger};

  /// The gamepad buttons that move the ship or fire while held.
  static const _padHoldButtons = {
    GamepadButton.dpadLeft,
    GamepadButton.dpadRight,
    ..._padFireButtons,
  };

  /// The gamepad buttons that are down, from all the gamepads together, so
  /// that only a button's press acts, and not the events that repeat it.
  ///
  /// A trigger is a button whether the gamepad reports it as a button or as
  /// an axis.
  final _padDown = <GamepadButton>{};

  /// The buttons of [_padDown] that move the ship or fire, of
  /// [_padHoldButtons], held from a press while the game wasn't paused or
  /// waiting at READY.
  final _padHeld = <GamepadButton>{};

  /// Where the left stick of the gamepads points, each axis from -1 to 1, y
  /// up: see [_aim].
  ({double x, double y}) _stick = (x: 0, y: 0);

  StreamSubscription<void>? _padDisconnections;

  /// Which way the held keys and the d-pad move the ship: 1 to the right
  /// along the bottom, -1 to the left, or 0.
  int get keyDirection =>
      (_heldKeys.any(_rightKeys.contains) ||
              _padHeld.contains(GamepadButton.dpadRight)
          ? 1
          : 0) -
      (_heldKeys.any(_leftKeys.contains) ||
              _padHeld.contains(GamepadButton.dpadLeft)
          ? 1
          : 0);

  /// Whether the player fires: while a drag is down, a fire key is held, or
  /// a gamepad's A button or right trigger is held.
  bool get isFiring =>
      _firePointers.isNotEmpty ||
      _heldKeys.any(_fireKeys.contains) ||
      _padHeld.any(_padFireButtons.contains);

  /// Forgets the pointers that went down while the game waited, when the
  /// game changes state, so that they don't end the next wait.
  void forgetWaitPointers() => _waitPointers.clear();

  /// Forgets the last tap, so that it doesn't count toward a double tap.
  void forgetTaps() => _lastTap = double.negativeInfinity;

  /// Whether the renderer draws the lines' glow with them, as the mesh
  /// renderer does. Otherwise, [TubeGlow] draws the Glow knob's glow.
  bool get rendererGlows => false;

  /// How many stars Tube Runner adds for each enemy whose destruction made
  /// the ship faster, and the most stars it adds them up to: none by default,
  /// as with the Canvas and Flame renderers, which draw them more slowly.
  ({int step, int max}) get starsUp => (step: 0, max: 0);

  /// The Glow knob's value: whether the lines glow.
  ///
  /// If [rendererGlows], the lines glow with [lineGlow] and [tubeGlow], so a
  /// change imports them again. The tube's paths are imported again as for a
  /// change of the view, and the shapes when they keep their stroke. While
  /// the world is paused and nothing updates, this happens at once (see
  /// [updateStillLines]). Otherwise, a [TubeGlow] is the camera's post
  /// process while the knob is on.
  bool get glow => _glow;
  bool _glow = false;

  set glow(bool value) {
    if (value != _glow) {
      _glow = value;
      if (rendererGlows) {
        view.invalidate();
        if (isLoaded && world.timeScale == 0) {
          updateStillLines();
        }
      } else if (isLoaded) {
        _updateGlow();
      }
    }
  }

  /// Makes a [TubeGlow] the camera's post process if [glow] is on, or
  /// removes it.
  void _updateGlow() {
    camera.postProcess = _glow ? TubeGlow(this) : null;
  }

  /// The shapes' glow, if the Glow knob is on and the renderer draws it.
  VectorRasterizerGlow? get shapeGlow =>
      _glow && rendererGlows ? lineGlow : null;

  /// The glow of the tube's lines, if the Glow knob is on and the renderer
  /// draws it.
  VectorRasterizerGlow? get linesGlow =>
      _glow && rendererGlows ? tubeGlow : null;

  /// The Sound knob's value: whether the game plays its sounds.
  ///
  /// It's off by default, so that tests stay silent. The sounds load the
  /// first time it's turned on, and stay loaded when it's off.
  bool get sound => _sound;
  bool _sound = false;

  set sound(bool value) {
    _sound = value;
    if (value && isLoaded) {
      _loadSounds();
    }
  }

  /// The sounds, after [sound] has been on.
  GameSounds? _sounds;

  /// Loads the sounds, unless they're loaded or loading.
  Future<void> _loadSounds() async {
    if (_sounds == null) {
      await (_sounds = GameSounds(
        [for (final sound in Sound.values) sound.path],
        sizes: {for (final sound in Sound.values) sound.path: sound.size},
      )).load();
    }
  }

  /// The background music's asset path.
  static const musicPath = 'assets/audio/tube.mp3';

  /// The background music, which the story owns, so that it plays on across
  /// renderers: the game sets its level to [musicLevel] every frame.
  GameMusic? music;

  /// How loud the [music] plays, from 0 (paused) to 1: full by default.
  double get musicLevel => 1;

  /// Plays [sound], if the Sound knob is on and the sounds are loaded.
  void play(Sound sound) {
    if (_sound) {
      _sounds?.play(sound.path);
    }
  }

  /// The most that the shapes grow, in multiples of the widest lane, so that
  /// their imports are fine enough.
  double get shapeGrowth => 1;

  /// Creates a component that draws [shape], one of `Shapes`, stroked in
  /// [color] about its origin, [widths] times as wide as the view's shapes.
  ///
  /// All the components of a shape share one import of it until the view
  /// changes. Fading and tinting a component don't import it again.
  PathComponent shapeComponent(Path shape, Color color, {double widths = 1}) {
    final bounds = shape.getBounds();
    return pathComponent(
      shape,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = widths * view.shapeStroke
        ..color = color,
      anchor: Anchor(-bounds.left / bounds.width, -bounds.top / bounds.height),
      maxSize:
          shapeGrowth * Tubes.widestLane * view.rimScale / view.devicePixel,
      glow: shapeGlow,
    );
  }

  /// Creates a component that draws `Shapes.dot`, filled in [color], about
  /// its middle.
  ///
  /// All the dots of a colour share one import, whatever their sizes.
  PathComponent dotComponent(Color color) => pathComponent(
    Shapes.dot,
    Paint()..color = color,
    anchor: Anchor.center,
    maxSize: TubeView.rimPixels,
  );

  /// Gives [drawing], made by [shapeComponent], [glow], if the renderer
  /// draws glows. If the glow changed, this imports the shape again.
  void glowShape(PathComponent drawing, VectorRasterizerGlow? glow) {}

  /// Gives [drawing], made by [shapeComponent], the view's stroke width
  /// times [widths]. If the width changed, this imports the shape again.
  void keepStroke(PathComponent drawing, {double widths = 1}) {
    final width = widths * view.shapeStroke;
    if (drawing.paint.strokeWidth != width) {
      drawing.paint.strokeWidth = width;
    }
  }

  /// Creates a component that fills [quads] in [color] where they are in the
  /// world, at [priority], with [glow] if [rendererGlows].
  ///
  /// By default, the component draws a path of the quads. Its contours stay
  /// open, because the fill closes them anyway. Flame's `PathComponent` would
  /// compute a polygon for each closed contour, such as those of
  /// [VectorRasterizerPolygons.path], and the game doesn't use those polygons.
  PositionComponent quadsComponent(
    VectorRasterizerPolygons quads,
    Color color, {
    int? priority,
    VectorRasterizerGlow? glow,
  }) {
    final path = Path();
    final points = quads.vertices;
    for (var i = 0; i < points.length; i += 8) {
      path.addPolygon([
        for (var k = i; k < i + 8; k += 2) Offset(points[k], points[k + 1]),
      ], false);
    }
    return pathComponent(
      path,
      Paint()..color = color,
      position: Vector2(quads.bounds.left, quads.bounds.top),
      maxSize: maxSizeOf(quads),
      priority: priority,
      glow: glow,
    );
  }

  /// Creates a component that fills the union of [polygons] in [color]
  /// where they are in the world, with no glow.
  ///
  /// By default, the component draws a path of the polygons, with open
  /// contours as [quadsComponent] does.
  PositionComponent fillComponent(
    VectorRasterizerPolygons polygons,
    Color color,
  ) {
    final path = Path();
    final points = polygons.vertices;
    var offset = 0;
    for (final count in polygons.vertexCounts) {
      path.addPolygon([
        for (var k = offset; k < offset + 2 * count; k += 2)
          Offset(points[k], points[k + 1]),
      ], false);
      offset += 2 * count;
    }
    return pathComponent(
      path,
      Paint()..color = color,
      position: Vector2(polygons.bounds.left, polygons.bounds.top),
      maxSize: maxSizeOf(polygons),
    );
  }

  /// Returns the most device pixels that [quads]' longer side spans.
  double maxSizeOf(VectorRasterizerPolygons quads) =>
      math.max(quads.bounds.width, quads.bounds.height) / view.devicePixel;

  @override
  Future<void> onLoad() async {
    // Fit the view before the components that size their imports for it
    // load.
    fitView();
    // In the camera's viewport, like StoryGame's FPS counter: above the world
    // and unzoomed.
    camera.viewport.addAll([tubeText, roundText, livesShips, scoreText]);
    if (_glow && !rendererGlows) {
      _updateGlow();
    }
    // Load the sounds before the game starts, so that its first sounds play.
    if (_sound) {
      await _loadSounds();
    }
  }

  @override
  void onMount() {
    super.onMount();
    _padDisconnections = Gamepads.onDisconnected.listen(
      (_) => onGamepadDisconnected(),
    );
  }

  @override
  void onRemove() {
    _padDisconnections?.cancel();
    _padDisconnections = null;
    _sounds?.dispose();
    super.onRemove();
  }

  @override
  void update(double dt) {
    _sounds?.nextFrame();
    _clock += dt;
    _pathsTime += dt;
    if (_pathsTime >= 1) {
      _pathsTime -= 1;
      _pathsPerSecond = _paths;
      _paths = 0;
    }
    // A key released after a knob took the focus is no longer held. Flutter
    // copies the pressed keys into a new set, so only when keys are held.
    if (_heldKeys.isNotEmpty) {
      final held = _heldKeys.length;
      _heldKeys.retainWhere(
        HardwareKeyboard.instance.physicalKeysPressed.contains,
      );
      if (_heldKeys.length != held) {
        onFiringChanged();
      }
    }
    fitView();
    _morph(dt * world.timeScale);
    advance(dt * world.timeScale);
    _aim(dt * world.timeScale);
    music?.level = musicLevel;
    super.update(dt);
    afterUpdate(dt);
    _awardLives();
    tubeText.text = view.tube.name.toUpperCase();
    scoreText.text = 'SCORE $score';
  }

  /// Gives a life, up to [maxLives], each time the score reaches another
  /// [lifeScore], with [Sound.extraLife], and flashes its ship.
  ///
  /// A score that drops, as in a new game, awards nothing, and neither does
  /// the first look, so that a game that resumes from a snapshot doesn't
  /// award its score's lives again.
  void _awardLives() {
    final reached = score ~/ lifeScore;
    final last = _lifeScores;
    _lifeScores = reached;
    if (last == null || reached <= last) {
      return;
    }
    var awarded = false;
    for (var i = last; i < reached && lives < maxLives; i++) {
      lives++;
      livesShips.flash(lives - 1);
      awarded = true;
    }
    if (awarded) {
      play(Sound.extraLife);
    }
  }

  /// Fits the ring at the ship in 90% of the game's shorter side, with its
  /// lines' widths in device pixels, whatever the zoom.
  void fitView() {
    if (size.x <= 0 || size.y <= 0) {
      return;
    }
    final ratio = pixelRatio;
    view.fit(
      0.9 * math.min(size.x, size.y),
      1 / (ratio * camera.viewfinder.zoom),
    );
    // The glow follows the ratio too, as when the window moves to another
    // screen.
    if (camera.postProcess case final TubeGlow glow) {
      glow.pixelRatio = TubeGlow.pixelRatioFor(ratio);
    }
  }

  /// The pixel ratio that the renderer uses, from the game's MediaQuery,
  /// which Widgetbook's device frames set.
  ///
  /// It reads the MediaQuery without depending on it.
  double get pixelRatio =>
      buildContext
          ?.getInheritedWidgetOfExactType<MediaQuery>()
          ?.data
          .devicePixelRatio ??
      PlatformDispatcher.instance.implicitView?.devicePixelRatio ??
      1;

  /// Starts firing, unless the game waits at READY or Game Over.
  ///
  /// While the game waits, the pointer only ends the wait when it goes up,
  /// as a tap, because taps start drags too.
  @override
  void onDragStart(DragStartEvent event) {
    if (isWaiting) {
      _waitPointers.add(event.pointerId);
    } else {
      _firePointers.add(event.pointerId);
      onFiringChanged();
    }
    _drags[event.pointerId] = (start: _clock, distance: 0);
    if (circles) {
      _steer(event.pointerId, event.canvasPosition);
    }
    super.onDragStart(event);
  }

  /// Moves the ship a lane for every [dragPerLane] logical pixels left or
  /// right, whatever the zoom.
  ///
  /// Where a finger [circles], it moves the ship round the tube with the
  /// finger instead.
  @override
  void onDragUpdate(DragUpdateEvent event) {
    final delta = event.canvasDelta;
    if (circles) {
      // Where the finger is now.
      _steer(event.pointerId, event.canvasEndPosition);
    } else if (_inputMoves) {
      moveShipBy(delta.x / dragPerLane);
    }
    final drag = _drags[event.pointerId];
    if (drag != null) {
      _drags[event.pointerId] = (
        start: drag.start,
        distance: drag.distance + delta.length,
      );
    }
    super.onDragUpdate(event);
  }

  /// Moves the ship with finger [pointer], at [position] in the canvas:
  /// across a tube that [Tube.runsAcross], round any other.
  void _steer(int pointer, Vector2 position) {
    if (view.tube.runsAcross) {
      _slide(pointer, position);
    } else {
      _circle(pointer, position);
    }
  }

  /// Moves the ship toward the step under finger [pointer], at [position] in
  /// the canvas, across a tube that [Tube.runsAcross].
  ///
  /// As round the other tubes, the ship starts from where it is, and the gap
  /// closes by [circleCatchUp] of each distance that the finger moves across,
  /// so that the ship doesn't jump. The ship stops at the ends while the
  /// finger can slip past them, and the finger moves the ship back as soon as
  /// it turns back.
  void _slide(int pointer, Vector2 position) {
    final tube = view.tube;
    final x = camera.globalToLocal(position).x / view.rimScale;
    final steps = _stepsOn(tube);
    double xOf(int step) => _pointOn(tube, step).dx;
    final slide = _slides[pointer];
    if (slide == null || !_inputMoves) {
      _slides[pointer] = (x: x, gap: xOf(shipStep.clamp(0, steps - 1)) - x);
      return;
    }
    var gap =
        slide.gap.sign *
        math.max(0.0, slide.gap.abs() - circleCatchUp * (x - slide.x).abs());
    var target = x + gap;
    final stop = target.clamp(xOf(0), xOf(steps - 1));
    gap += stop - target;
    target = stop;
    _slides[pointer] = (x: x, gap: gap);
    final by = _nearestAcross(tube, target) - shipStep;
    if (by != 0) {
      moveShipBy(by / PlayerComponent.stepsPerLane);
    }
  }

  /// Returns the step across [tube] nearest to [x], in tube units.
  static int _nearestAcross(Tube tube, double x) {
    var nearest = 0;
    var least = double.infinity;
    for (var step = 0; step < _stepsOn(tube); step++) {
      final off = (_pointOn(tube, step).dx - x).abs();
      if (off < least) {
        nearest = step;
        least = off;
      }
    }
    return nearest;
  }

  /// Moves the ship toward the step at the angle of finger [pointer], at
  /// [position] in the canvas, round the centre of the tube's near end.
  ///
  /// The ship starts from where it is, and the gap closes by [circleCatchUp]
  /// of each angle that the finger sweeps, so that the ship doesn't jump. On
  /// an open tube, the ship stops at the ends while the finger can slip past
  /// them, and the finger moves the ship back as soon as it turns back.
  void _circle(int pointer, Vector2 position) {
    final at = camera.globalToLocal(position);
    final tube = view.tube;
    _fitAngles(tube, again: tube.morphs);
    if (at.length < circleHole * _nearEnd * view.rimScale) {
      _circlings.remove(pointer);
      return;
    }
    final raw = math.atan2(at.y, at.x);
    final circling = _circlings[pointer];
    if (circling == null || !_inputMoves) {
      final ship = _stepAngles[shipStep % _stepAngles.length];
      final angle = ship + _turnOf(raw - ship);
      _circlings[pointer] = (angle: angle, gap: ship - angle);
      return;
    }
    final turn = _turnOf(raw - circling.angle);
    final angle = circling.angle + turn;
    var gap =
        circling.gap.sign *
        math.max(0.0, circling.gap.abs() - circleCatchUp * turn.abs());
    var target = angle + gap;
    if (tube.isOpen) {
      final first = _stepAngles.first;
      final last = _stepAngles.last;
      final stop = math.max(
        math.min(first, last),
        math.min(math.max(first, last), target),
      );
      gap += stop - target;
      target = stop;
    }
    _circlings[pointer] = (angle: angle, gap: gap);
    final by = _stepsTo(tube, _nearestAt(target, unwound: tube.isOpen));
    if (by != 0) {
      moveShipBy(by / PlayerComponent.stepsPerLane);
    }
  }

  /// Fits [_stepAngles] and [_nearEnd] to [tube], unless they're [tube]'s
  /// already, or [again].
  ///
  /// A tube that [Tube.morphs] moves its points without becoming another
  /// tube, so what was fitted to it before may be out of date.
  void _fitAngles(Tube tube, {bool again = false}) {
    if (identical(tube, _anglesTube) && !again) {
      return;
    }
    _anglesTube = tube;
    _stepAngles = [
      for (var step = 0; step < _stepsOn(tube); step++)
        _pointOn(tube, step).direction,
    ];
    if (tube.isOpen) {
      for (var step = 1; step < _stepAngles.length; step++) {
        _stepAngles[step] =
            _stepAngles[step - 1] +
            _turnOf(_stepAngles[step] - _stepAngles[step - 1]);
      }
    }
    _nearEnd = tube.points.map((point) => point.distance).reduce(math.max);
  }

  /// Returns the step of [_stepAngles] nearest to [angle]: by the unwound
  /// angles if [unwound], or else the short way round.
  int _nearestAt(double angle, {required bool unwound}) {
    var nearest = 0;
    var least = double.infinity;
    for (var step = 0; step < _stepAngles.length; step++) {
      final off = unwound
          ? (_stepAngles[step] - angle).abs()
          : _turnOf(_stepAngles[step] - angle).abs();
      if (off < least) {
        nearest = step;
        least = off;
      }
    }
    return nearest;
  }

  /// Returns how many steps [step] is from the ship's, round [tube]: the
  /// short way round a closed tube.
  int _stepsTo(Tube tube, int step) {
    final by = step - shipStep;
    if (tube.isOpen) {
      return by;
    }
    final steps = _stepsOn(tube);
    return (by + steps ~/ 2) % steps - steps ~/ 2;
  }

  /// Moves the ship toward where the gamepads' left stick points, at up to
  /// [stickSpeed], over [dt] seconds of the world's time, once the stick
  /// tilts past [stickDeadZone].
  ///
  /// Round the tube, the ship goes the short way to the step in the stick's
  /// direction from the centre of the tube's near end; on an open tube, a
  /// stick pointing into the opening aims at the nearer end. Across a tube
  /// that [Tube.runsAcross], the ship goes to the step as far across as the
  /// stick tilts left or right. A stick at rest leaves the ship where it is.
  void _aim(double dt) {
    final (:x, :y) = _stick;
    if (dt <= 0 ||
        !_inputMoves ||
        x * x + y * y < stickDeadZone * stickDeadZone) {
      return;
    }
    final tube = view.tube;
    final int target;
    if (tube.runsAcross) {
      final first = _pointOn(tube, 0).dx;
      final last = _pointOn(tube, _stepsOn(tube) - 1).dx;
      final left = math.min(first, last);
      final right = math.max(first, last);
      final across = (x.clamp(-1.0, 1.0) + 1) / 2;
      target = _nearestAcross(tube, left + across * (right - left));
    } else {
      _fitAngles(tube, again: tube.morphs);
      // The stick's y is up, the world's down.
      target = _nearestAt(math.atan2(-y, x), unwound: false);
    }
    final by = _stepsTo(tube, target);
    if (by != 0) {
      final most = stickSpeed * dt;
      moveShipBy((by / PlayerComponent.stepsPerLane).clamp(-most, most));
    }
  }

  /// Returns [angle] as a turn between minus and plus pi.
  static double _turnOf(double angle) =>
      (angle + math.pi) % (2 * math.pi) - math.pi;

  static int _stepsOn(Tube tube) =>
      PlayerComponent.stepsPerLane * tube.laneCount;

  /// Returns where the ship is at [step] round [tube], in tube units.
  static Offset _pointOn(Tube tube, int step) {
    const stepsPerLane = PlayerComponent.stepsPerLane;
    final lane = step ~/ stepsPerLane;
    return Offset.lerp(
      tube.points[lane],
      tube.points[tube.pointAfter(lane)],
      (step % stepsPerLane + 0.5) / stepsPerLane,
    )!;
  }

  @override
  void onDragEnd(DragEndEvent event) {
    _circlings.remove(event.pointerId);
    _slides.remove(event.pointerId);
    _firePointers.remove(event.pointerId);
    onFiringChanged();
    final drag = _drags.remove(event.pointerId);
    if (_waitPointers.remove(event.pointerId)) {
      endWait();
    } else if (drag != null &&
        _clock - drag.start <= tapTime &&
        drag.distance <= tapSlop) {
      _tap();
    }
    super.onDragEnd(event);
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    _circlings.remove(event.pointerId);
    _slides.remove(event.pointerId);
    _firePointers.remove(event.pointerId);
    onFiringChanged();
    _drags.remove(event.pointerId);
    _waitPointers.remove(event.pointerId);
    super.onDragCancel(event);
  }

  /// Moves the ship one lane for each scroll, whatever its size: clockwise
  /// for a scroll down, and as a drag would for a sideways scroll.
  ///
  /// Scrolling in circles on a Steam Deck trackpad set to Steam Input's
  /// Scroll Wheel mode turns the ship round the tube.
  @override
  void onScroll(ScrollEvent event) {
    final delta = event.raw.scrollDelta;
    if (_inputMoves) {
      if (delta.dy != 0) {
        moveShipBy(-delta.dy.sign);
      } else if (delta.dx != 0) {
        moveShipBy(delta.dx.sign);
      }
    }
    super.onScroll(event);
  }

  /// Handles a tap: the second tap of a double tap calls [onDoubleTap].
  void _tap() {
    if (_clock - _lastTap <= doubleTapTime) {
      _lastTap = double.negativeInfinity;
      onDoubleTap();
    } else {
      _lastTap = _clock;
    }
  }

  /// Handles a key.
  ///
  /// At READY, any key except a modifier ends the wait, and does nothing
  /// else. Enter ends the wait when the game is over, and otherwise calls
  /// [onEnter]. The keys that move the ship or fire count as held while
  /// they're down, from a press after READY. This ignores all other keys.
  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    final key = event.physicalKey;
    if (isReady && event is KeyDownEvent && !_modifierKeys.contains(key)) {
      endWait();
      return KeyEventResult.handled;
    }
    if (_enterKeys.contains(key)) {
      if (event is KeyDownEvent) {
        if (isOver) {
          endWait();
        } else {
          onEnter();
        }
      }
      return KeyEventResult.handled;
    }
    if (!_fireKeys.contains(key) &&
        !_leftKeys.contains(key) &&
        !_rightKeys.contains(key)) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) {
      _heldKeys.add(key);
    } else if (event is KeyUpEvent) {
      _heldKeys.remove(key);
    }
    onFiringChanged();
    return KeyEventResult.handled;
  }

  /// Handles a gamepad's [event].
  ///
  /// The left stick aims the ship (see [_aim]). While held, the d-pad moves
  /// it as the arrow keys do, and A and the right trigger fire. X calls
  /// [onEnter], as Enter does, while the game isn't over, and Start ends the
  /// wait at Game Over. At READY, any button or trigger ends the wait, and
  /// does nothing else, except Back, which a standalone game keeps for its
  /// settings panel. While the game is paused, as under the settings
  /// panel, presses do nothing, and their buttons don't count as held after.
  @override
  void onGamepadEvent(NormalizedGamepadEvent event) {
    super.onGamepadEvent(event);
    final value = event.value;
    switch (event.axis) {
      case GamepadAxis.leftStickX:
        _stick = (x: value, y: _stick.y);
      case GamepadAxis.leftStickY:
        _stick = (x: _stick.x, y: value);
      case GamepadAxis.leftTrigger:
        _padButton(GamepadButton.leftTrigger, value);
      case GamepadAxis.rightTrigger:
        _padButton(GamepadButton.rightTrigger, value);
      case GamepadAxis.rightStickX || GamepadAxis.rightStickY:
        break;
      case null:
        if (event.button case final button?) {
          _padButton(button, value);
        }
    }
  }

  /// Handles gamepad [button] at [value]: a press when it goes past
  /// [padPress], and a release when it comes back.
  void _padButton(GamepadButton button, double value) {
    if (value < padPress) {
      _padDown.remove(button);
      if (_padHeld.remove(button)) {
        onFiringChanged();
      }
      return;
    }
    if (!_padDown.add(button) || isPaused) {
      return;
    }
    if (isReady) {
      if (button != GamepadButton.back) {
        endWait();
      }
    } else if (_padHoldButtons.contains(button)) {
      _padHeld.add(button);
      onFiringChanged();
    } else if (button == GamepadButton.x && !isOver) {
      onEnter();
    } else if (button == GamepadButton.start && isOver) {
      endWait();
    }
  }

  /// Forgets the gamepads' buttons and stick when a gamepad disconnects, as
  /// their releases won't come.
  ///
  /// With more than one gamepad, the others' buttons that are still held
  /// count again once they're pressed again.
  void onGamepadDisconnected() {
    _padDown.clear();
    _padHeld.clear();
    _stick = (x: 0, y: 0);
    onFiringChanged();
  }
}

/// A [TubeHost] whose paths and quads flame_vector_rasterizer draws, with the
/// renderer that the Renderer knob picks.
mixin RasterizerTubeHost on TubeHost, ExampleRasterizer<ExampleWorld> {
  /// Whether the Renderer knob picked the mesh renderer, which draws the
  /// lines' glow with them.
  @override
  bool get rendererGlows => renderer == SvgRenderer.rasterizer;

  /// More stars as the ship speeds up, only with the mesh and atlas
  /// renderers, which draw them faster.
  @override
  ({int step, int max}) get starsUp => switch (renderer) {
    SvgRenderer.rasterizer ||
    SvgRenderer.rasterizerAtlas => (step: 25, max: 1000),
    _ => super.starsUp,
  };

  @override
  void glowShape(PathComponent drawing, VectorRasterizerGlow? glow) {
    (drawing as RasterizerPathComponent).glow = glow;
  }

  /// Fills the polygons' union, so that no seam shows where they meet.
  @override
  PositionComponent fillComponent(
    VectorRasterizerPolygons polygons,
    Color color,
  ) => RasterizerPolygonsComponent(
    polygons: polygons,
    paint: Paint()..color = color,
    position: Vector2(polygons.bounds.left, polygons.bounds.top),
    maxSize: maxSizeOf(polygons),
  );

  /// Fills the quads separately, which the mesh renderer imports much faster
  /// than their union. Where glows overlap, they add up.
  @override
  PositionComponent quadsComponent(
    VectorRasterizerPolygons quads,
    Color color, {
    int? priority,
    VectorRasterizerGlow? glow,
  }) => RasterizerPolygonsComponent(
    polygons: quads,
    paint: Paint()..color = color,
    position: Vector2(quads.bounds.left, quads.bounds.top),
    maxSize: maxSizeOf(quads),
    priority: priority,
    glow: glow,
    separate: true,
  );
}

/// A [TubeHost] whose paths Flame's `PathComponent`s draw, with no glow.
mixin FlameTubeHost on TubeHost {
  @override
  String get rendererText => 'Flame';

  /// None: Flame's PathComponents keep no numbers to show.
  @override
  Iterable<String> get rendererStats => const [];
}
