import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame_vector_graphics/commons/example_game.dart';
import 'package:flame_vector_graphics/commons/renderer_knob.dart';
import 'package:flame_vector_graphics/commons/svg_renderers.dart';
import 'package:flame_vector_graphics/commons/vector_text_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/runner_mode.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/level.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube_host.dart';
import 'package:flame_vector_rasterizer/flame_vector_rasterizer.dart';
import 'package:flutter/foundation.dart';

/// What the game resumes from when it switches to another renderer: its
/// runner's snapshot, the score, the lives and the laps done.
typedef TubeRunnerSnapshot = ({
  RunnerSnapshot runner,
  int score,
  int lives,
  int laps,
});

/// A prototype of an endless runner, where running is flying: see
/// [description].
///
/// It borrows Tube Shooter's tube, ship, stars and view. Its [runner] flies
/// the ship and plays by the rules, and the game hands that mode the
/// player's input. Subclasses pick the component that draws a path: see
/// [pathComponent].
///
/// Given the snapshot of a game with another renderer, it resumes from
/// there: see [snapshot].
abstract class TubeRunnerExample({
  required super.status,
  super.random,
  Tube? tube,
  TubeRunnerSnapshot? from,
}) extends TubeHost {
  this {
    view.tube = tube ?? Tubes.hexagon;
    if (from != null) {
      score = from.score;
      lives = from.lives;
      _laps = from.laps;
    }
  }

  /// The run, and the rules it plays by.
  final runner = RunnerMode(from: from?.runner);

  /// What a game with another renderer resumes from.
  TubeRunnerSnapshot get snapshot =>
      (runner: runner.snapshot, score: score, lives: lives, laps: _laps);

  /// How long the ship must survive in a tube to go on to the next one, in
  /// seconds of play: each of [lapTimes] in turn, then the last one.
  static const firstLapTime = 45.0;
  static const lapTimes = [
    firstLapTime,
    60.0,
    75.0,
    90.0,
    110.0,
    130.0,
    150.0,
    180.0,
  ];

  /// How many laps the ship has done since the game began.
  int _laps = 0;

  /// How long the ship must survive in this tube, in seconds of play.
  double get lapTime => lapTimes[math.min(_laps, lapTimes.length - 1)];

  /// How much faster the ship flies at first for each lap done, in tube units
  /// a second, up to the top of [flightSpeedRange].
  static const lapSpeedUp = 0.05;

  /// The Flight speed knob's value, plus [lapSpeedUp] for each lap done, up
  /// to the knob's top.
  @override
  double get flightSpeed => math.min(
    super.flightSpeed + lapSpeedUp * math.max(_laps, 0),
    math.max(super.flightSpeed, flightSpeedRange.max),
  );

  /// Called with the next tube each time a lap ends, so that the Tube knob
  /// can show it.
  void Function(Tube tube)? onTube;

  /// Creates the game for [renderer], using Flame's `PathComponent` for
  /// Flame SVG.
  ///
  /// The ship flies down [tube], one of [tubes], or else the hexagon. Given
  /// [from], the game resumes from that snapshot.
  factory TubeRunnerExample.of(
    SvgRenderer renderer,
    ValueNotifier<String> status, {
    math.Random? random,
    Tube? tube,
    TubeRunnerSnapshot? from,
  }) => renderer == SvgRenderer.flameSvg
      ? FlameTubeRunnerExample(
          status: status,
          random: random,
          tube: tube,
          from: from,
        )
      : RasterizerTubeRunnerExample(
          status: status,
          renderer: renderer,
          random: random,
          tube: tube,
          from: from,
        );

  /// The tubes the ship can fly down: Tube Shooter's, in the order of its
  /// levels, with the morphing wave after the floor.
  static final tubes = [
    for (final level in levels) ...[
      level.tube,
      if (identical(level.tube, Tubes.floor)) Tubes.wave,
    ],
  ];

  static const description = '''
    A prototype of an endless runner in vector lines, where running is flying.
    The ship flies down an endless tube that bends as it goes, and that the
    game builds as the ship gets there. RasterizerPolygonsComponent draws the
    tube's quads, and RasterizerPathComponent the other paths, with the
    renderer that the Renderer knob picks; with Flame SVG, Flame's
    PathComponent draws them all.

    Move the ship round the tube with the arrow keys, A and D, by dragging
    left and right, or by a lane per scroll of the mouse wheel. On Android
    and iOS, a finger that circles round the tube's centre moves it instead.
    Fire down its lane with the space bar, or while dragging. The Tube knob
    picks one of Tube Shooter's tubes, and the ship switches to it without
    stopping, with the lap's time starting again. On an open tube, the ship
    stops at the ends. Where the tube bends, its nearer lanes hide what's
    beyond them, as a closed tube's walls do. Each tube shows in the colour of
    its Tube Shooter level, as on a run, and the ship's lane fades in to the
    ship's colour, as in Tube Shooter.

    READY shows until a tap or a key starts the game. The first enemy comes 2
    seconds later, and the next ones every 3 seconds. Each enemy that the ship's
    shots destroy makes the ship fly faster, by 3% of its first speed, until the
    ship is lost or the next tube comes, and up to the speed at which it flies
    the length of the tube ahead over an enemy's flash. The enemies then come
    more often, so that they stay as far apart along the tube. After each READY,
    the first two enemies are seeders. After them, each enemy's kind is picked
    at random among the five, never the same kind twice in a row, except for
    seeders. Each enemy comes on a lane picked at random. For 2 seconds, its
    lane flashes in the enemy's colour and fades back; in the ship's lane, the
    enemy's colour adds to the ship's. The lane, a seeder's spike and the enemy
    glow as they flash: the mesh renderer draws the glow with
    VectorRasterizerGlow, and the other renderers draw wider, see-through copies
    of them instead. The enemy starts just beyond where the bending tube hides
    its lane, so that it comes into sight as the flash ends, or at the farthest
    ring across the tube if the lane shows that far.

    Enemies climb their lanes toward the ship, and disappear when they pass
    it. A seeder lays a spike behind it, which disappears when all of it has
    passed the ship. A climber flips onto a neighbouring lane every 2 to 4
    seconds, and fires down its lane every 3 to 5 seconds, with at most 2
    climbers' shots in the tube. Its shots climb faster than it does. A
    zapper flips every 3 to 6 seconds. The zappers pulse together every 3
    seconds, for 0.6 of a second. Each flashes white for half a second
    before, and while they pulse, a bolt zigzags from each down its lane to
    the ship's ring, glowing as the flash does, or with wider, see-through
    copies. A splitter neither flips nor fires. When it gets within 4 units
    of the ship, it splits into two climbers, which flip onto the lanes on
    either side. An edge-walker climbs on the edges between lanes, and
    crosses a lane after 1 to 2.5 seconds on an edge. A shot can destroy it
    only while it crosses a lane. All these times are those of Tube
    Shooter's first level.

    Each tube is a lap, which lasts 45 seconds of play in the first tube, then
    15 seconds more in each next one up to 90, 20 more up to 150, and 30 more
    up to 3 minutes. As a Tube Shooter run
    ends, the tube eases out of its bends and ends where the ship gets as the
    lap's time runs out, and no enemy comes from past that end. Past a short
    gap, the next of Tube Shooter's tubes comes, in the order of its levels,
    straight at first. The ship glides onto it across the gap, and it takes
    over at its rim, where the Tube knob follows it and enemies come again as
    after READY. There, the ship flies at its first speed again, and that
    speed is 0.05 units a second faster for each lap done, up to 2 units a
    second, the top of the Flight speed knob. A new game starts again with a
    60-second lap, at the knob's speed.

    The ship's shots fly ahead of it as fast as Tube Shooter's, and go up to
    8 units ahead of the ship, or until the tube bends them out of sight,
    fading to half their opacity as they go.
    They hit only what shows. As in Tube Shooter, a shot destroys a seeder
    for 50 points and leaves its spike, cuts a spike back from its near end
    for 2 points, destroys a climber for 100, a zapper for 200 or an
    edge-walker for 250, splits a splitter for 150, and destroys a climber's
    shot. A hit on a spike or a climber's shot explodes, small, in its colour.
    An enemy, a spike or a climber's shot that reaches the ship's ring in the
    ship's lane destroys the ship and takes a life. So does an edge-walker
    on an edge of the ship's lane, or a bolt down that lane. The
    enemies, spikes and shots disappear, and READY shows again. When the
    lives run out, Game Over shows until a tap or Enter starts a new one,
    while the ship flies on. If the lap's end is set, it brakes to a stop 8
    units short of it. The bottom left shows the tube's name and LAP, the
    time left in the lap, and the bottom right the lives left and the score.
    The game plays Tube Shooter's sounds for the same events, and the Sound
    knob turns them on and off. A new renderer's game continues with the same
    ship, enemies, spikes, shots and lap, from where they were.

    The game makes the tube's quads again every frame. The mesh renderer fills
    each quad on its own, as a fan of triangles, rather than their union. The
    bar under the game shows the renderer, the frame times, the renderer's own
    numbers, the tube's quads and the paths made each second.
  ''';

  /// The tube the ship flies down, one of [tubes].
  Tube get tube => view.tube;

  /// Switches to another tube where the ship is, without stopping: see
  /// [RunnerMode.switchTube].
  set tube(Tube value) {
    final from = view.tube;
    if (value == from) {
      return;
    }
    view.tube = value;
    if (runner.isLoaded) {
      runner.switchTube(from);
    }
  }

  @override
  Future<void> onLoad() async {
    // Fits the view before the ship loads, as the ship sizes the import of
    // its shape for the view.
    await super.onLoad();
    world.add(runner);
    startStatus();
  }

  @override
  Iterable<String> get exampleStats => [
    '${runner.quads} quads',
    '$pathsPerSecond paths/s',
  ];

  @override
  bool get canMove => runner.canMove;

  @override
  bool get isWaiting => runner.isWaiting;

  @override
  bool get isReady => runner.isReady;

  @override
  bool get isOver => runner.isOver;

  @override
  void endWait() {
    if (runner.isOver) {
      // A lap that is still ending brings the new game's first tube.
      _laps = runner.isEndingLap ? -1 : 0;
    }
    runner.endWait();
  }

  @override
  void moveShipBy(double lanes) => runner.moveShipBy(lanes);

  @override
  int get shipStep => runner.shipStep;

  /// Flies the ship, and sets the lap's end with the next of the [tubes]
  /// where the ship will be when the lap's time is up, once that's no
  /// farther than [RunnerMode.lapLead]: see [RunnerMode.endLap].
  @override
  void advance(double dt) {
    _morph(dt);
    final from = tube;
    runner.advance(dt);
    if (tube != from) {
      _laps++;
      onTube?.call(tube);
    } else if (!runner.isEndingLap) {
      final ahead = (lapTime - runner.tubeTime) * runner.speed;
      if (ahead <= RunnerMode.lapLead) {
        runner.endLap(
          tubes[(tubes.indexOf(tube) + 1) % tubes.length],
          at: runner.flown + ahead,
        );
      }
    }
  }

  /// How long a morphing tube takes to [Tube.morph] from one keyframe to the
  /// next at the ship's [RunnerMode.flightSpeed], in seconds of the world's
  /// time, and the least it takes as the ship speeds up.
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
  /// [morphTime], shorter as the ship's speed grows past its flight speed,
  /// as [RunnerMode.enemyPeriod] is, down to [leastMorphTime].
  double get _keyTime {
    final speed = runner.speed;
    if (speed <= 0) {
      return morphTime;
    }
    return math.max(leastMorphTime, morphTime * runner.flightSpeed / speed);
  }

  /// Morphs a morphing tube over [dt] seconds of the world's time, on to
  /// its next keyframe every [_keyTime], starting from its first after
  /// [morphDelay]. A tube left behind goes back to its first keyframe.
  void _morph(double dt) {
    if (!identical(tube, _morphed)) {
      if (_morphed case final left? when left.morphs) {
        left.morph(0);
      }
      _morphed = tube;
      _morphWait = morphDelay;
      _morphKeys = 0;
    }
    if (!tube.morphs) {
      return;
    }
    final waited = math.min(dt, _morphWait);
    _morphWait -= waited;
    _morphKeys += (dt - waited) / _keyTime;
    tube.morph(_morphKeys);
    view.invalidate();
  }

  /// Shows how long the ship must still survive in this tube: once the
  /// lap's end is set, how long until it gets there at its speed.
  @override
  void afterUpdate(double dt) {
    final end = runner.lapEnd;
    final left = end == null
        ? lapTime - runner.tubeTime
        : (end.exit - runner.flown) / runner.speed;
    final seconds = math.max(0, left.ceil());
    roundText.text =
        'LAP ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }
}

/// The example with flame_vector_rasterizer: [RasterizerPathComponent]s draw
/// its paths, with the renderer that the Renderer knob picks.
class RasterizerTubeRunnerExample({
  required super.status,
  @override required final SvgRenderer renderer,
  super.random,
  super.tube,
  super.from,
}) extends TubeRunnerExample
    with
        HasVectorRasterizer,
        ExampleRasterizer,
        RasterizerPathComponents<ExampleWorld>,
        RasterizerTubeHost {
  this {
    VectorRasterizer.forceCanvas = forceCanvas;
  }
}

/// The example with Flame: Flame's [PathComponent]s draw its paths.
class FlameTubeRunnerExample({
  required super.status,
  super.random,
  super.tube,
  super.from,
}) extends TubeRunnerExample
    with FlamePathComponents<ExampleWorld>, FlameTubeHost;
