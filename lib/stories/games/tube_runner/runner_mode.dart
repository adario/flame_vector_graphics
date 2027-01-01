import 'dart:collection';
import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/extensions.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/components/flight_stars_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/components/runner_climber_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/components/runner_edge_walker_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/components/runner_enemy_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/components/runner_explosion_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/components/runner_seeder_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/components/runner_shot_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/components/runner_sparks_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/components/runner_splitter_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/components/runner_zapper_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/components/ship_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/components/tube_placed.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/endless_tube.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/components/enemy_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/components/player_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/level.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/shapes.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/shooter_mode.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/sounds.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube_host.dart';
import 'package:flame_vector_rasterizer/flame_vector_rasterizer.dart';
import 'package:flutter/foundation.dart';

/// The game's states, as in Tube Shooter.
///
/// Outside a [RunnerRun], the ship flies down the tube in every state except
/// [over].
enum RunnerState() {
  /// READY shows until a tap or a key starts the game, or resumes it after
  /// the ship was lost.
  ready,

  /// The game is on: enemies come and can touch the ship.
  play,

  /// The ship was destroyed. Next, it comes back, or the game ends.
  dying,

  /// The game is over and stands still until a tap or Enter starts a new
  /// one.
  over,
}

/// A run down a stretch of tube between two rounds of another mode, which a
/// [RunnerMode] plays instead of a game of its own.
///
/// After [RunnerMode.beginRun] starts the run, the ship flies down [tube]
/// from [from], and only while the game is on. This way the run's play
/// covers the same stretch however many ships the player loses. No enemy
/// comes from past [playEnd], so all of them are gone by the time the ship
/// gets there.
///
/// The tube shows from [from] to its [exit] in [color], and the ship's lane
/// fades in to the ship's colour. The next round's tube, [next], shows in
/// [nextColor] when its rim is no farther ahead than the tube goes.
///
/// The enemies come in the order of [sequence]. The [playEnd] and [exit]
/// start infinite. When the sequence has nearly run out, the runner sets
/// them with [endAt], which takes the run's play end and returns its exit
/// and the next round's rim.
class RunnerRun({
  required final EndlessTube tube,
  required final double from,
  required var double playEnd,
  required var double exit,
  required final Color color,
  required var NextTube next,
  required final Color nextColor,
  required final List<EnemyKind> sequence,
  required final ({double exit, double rim}) Function(double playEnd) endAt,
});

/// What a [RunnerMode] resumes from when the game switches to another
/// renderer.
///
/// It holds:
/// - the state, and how long the game has been in it;
/// - the time in the tube, and how far the ship has flown;
/// - the seconds since the ship's last shot, and until the next enemy comes;
/// - how many enemies came, and the kind of the last one;
/// - the ship's lane, and how many enemies came while it stayed there;
/// - how many enemies the ship's shots destroyed;
/// - on a run, the enemies still to come, and where its play ends;
/// - the zappers' pulse clock;
/// - the ship, the spikes, the enemies, the ship's shots and the climbers'
///   shots.
typedef RunnerSnapshot = ({
  RunnerState state,
  double stateTime,
  double tubeTime,
  double flown,
  double sinceShot,
  double untilEnemy,
  int spawned,
  EnemyKind? lastKind,
  int? stayLane,
  int staySpawns,
  int kills,
  List<EnemyKind> queue,
  double playEnd,
  double pulseClock,
  ShipSnapshot ship,
  List<({int lane, double far, double near})> spikes,
  List<RunnerEnemySnapshot> enemies,
  List<RunnerShotSnapshot> shots,
  List<RunnerShotSnapshot> enemyShots,
  TubeCourse? course,
  double tubeStart,
  LapEnd? lapEnd,
});

/// Where a lap ends: the current tube's `exit`, and the `rim` of the next
/// `tube`, along the axis in tube units.
typedef LapEnd = ({double exit, double rim, Tube tube});

/// Tube Runner's rules, and the components that play by them.
///
/// The components sit under the mode in the world, except the stars, which
/// sit in the camera's backdrop.
///
/// The ship flies down an endless tube with the outline of the view's tube,
/// built as the ship gets there. In the world, the ring at the ship is
/// centred on the origin, where the camera looks. The game, a [TubeHost]
/// such as `TubeRunnerExample`, hands the mode the player's input, and holds
/// the score, the lives and the texts at the bottom.
///
/// Given a [run], the mode plays that run for another mode, which hands it
/// the input. It then has no stars of its own. When the game is over, the
/// other mode starts the next one.
///
/// Given [from], the mode resumes from that snapshot: see [snapshot]. The
/// explosions start again, and its random picks differ from those the old
/// mode would have made.
class RunnerMode({
  /// The run it plays between another mode's rounds, if any.
  final RunnerRun? run,

  /// The snapshot of a game with another renderer to resume from, if any.
  final RunnerSnapshot? from,
}) extends Component with HasGameRef<TubeHost> {
  this {
    if (from case final from?) {
      _goOnFrom(from);
    }
  }

  /// How fast the ship flies at first, in tube units a second: the game's
  /// [TubeHost.flightSpeed].
  double get flightSpeed => gameRef.flightSpeed;

  /// How much faster the ship flies for each enemy its shots destroyed, as a
  /// fraction of [flightSpeed], until the ship is lost, up to [topSpeed].
  static const speedUp = 0.03;

  /// The fastest the ship flies, in tube units a second: over an enemy's
  /// [RunnerEnemyComponent.flashTime], it flies no farther than the farthest
  /// ring across the tube, so it reaches each enemy after its flash ends.
  static const topSpeed =
      (EndlessTube.ahead - EndlessTube.ringSpacing) /
      RunnerEnemyComponent.flashTime;

  /// How many of the first enemies are seeders.
  static const firstSeeders = 2;

  /// The fewest lanes of a tube in which the enemies come in pairs: see
  /// [_updateEnemies].
  static const pairLanes = 16;

  /// When the first enemy comes, in seconds of the game.
  static const firstEnemy = 2.0;

  /// The kinds of enemy that come, except on a [run].
  static const enemyKinds = [
    EnemyKind.seeder,
    EnemyKind.climber,
    EnemyKind.zapper,
    EnemyKind.splitter,
    EnemyKind.edgeWalker,
  ];

  /// How far the glows reach as an enemy comes, in line widths: that of its
  /// lane and a seeder's spike, and that of the enemy itself. They match Tube
  /// Shooter's `tubeGlow` and `lineGlow`.
  static const laneGlowWidths = 2.0;
  static const shapeGlowWidths = 3.0;

  /// The alpha of the wider copies that stand in for the glow as an enemy
  /// comes, with the renderers that don't draw glows.
  static const haloAlpha = 0.3;

  final EndlessTube endlessTube =
      run?.tube ?? EndlessTube(course: _firstCourse);

  /// The course of the first tube: it bends from the start, until a lap
  /// ends.
  ///
  /// It starts far enough back that its bends match those with no course:
  /// 280 units is a whole number of periods of both [EndlessTube.bends].
  static const TubeCourse _firstCourse = (
    bendFrom: -280 - ShooterMode.runEase / 2,
    bendTo: double.infinity,
    ease: ShooterMode.runEase,
  );

  /// Where the current tube starts along the axis, in tube units, outside a
  /// [run].
  double _tubeStart = double.negativeInfinity;

  /// Where the current lap ends, once its time is up, outside a [run].
  LapEnd? _lapEnd;

  /// Whether the current lap's end is set: see [endLap].
  bool get isEndingLap => _lapEnd != null;

  /// Where the current lap ends, once [endLap] has set it.
  LapEnd? get lapEnd => _lapEnd;

  /// How far ahead of the ship a lap's end must be when [endLap] sets it, in
  /// tube units: far enough for the tube to ease out of its bends past the
  /// rings already made.
  static const lapLead =
      EndlessTube.ahead + 2 * EndlessTube.step + ShooterMode.runEase;

  /// Sets the lap's end, outside a [run], [at] along the axis, or farther if
  /// it's less than [lapLead] ahead.
  ///
  /// As a Tube Shooter run ends, the tube eases out of its bends and ends
  /// there, and no enemy comes from past that end. Past a gap just long
  /// enough to leave the tube's end behind the eye, [next] starts at its
  /// rim. The ship glides onto [next] across the gap, and [next] becomes the
  /// current tube at its rim.
  void endLap(Tube next, {required double at}) {
    const step = EndlessTube.step;
    const ease = ShooterMode.runEase;
    const spacing = EndlessTube.ringSpacing;
    final course = endlessTube.course!;
    final lastRing = ((_flown + EndlessTube.ahead) / step).ceil() * step;
    final exit = math.max(
      at,
      math.max(lastRing + ease, course.bendFrom + 2 * ease),
    );
    final rim =
        ((exit + Tube.eye + TubeView.near + step) / spacing).ceil() * spacing;
    endlessTube.course = (bendFrom: course.bendFrom, bendTo: exit, ease: ease);
    _lapEnd = (exit: exit, rim: rim, tube: next);
  }

  /// Returns [t], from 0 to 1, eased in and out, as Tube Shooter's ship
  /// glides onto the next round's rim.
  static double _eased(double t) => t * t * t * (t * (6 * t - 15) + 10);

  /// Makes the lap's next tube the current one, as the ship reaches its rim.
  ///
  /// The new tube goes straight on for as far as the tube shows ahead, as
  /// the next tube showed before, then eases into its bends. Enemies come
  /// again as when play begins, and the ship flies at [flightSpeed] again.
  void _beginTube(LapEnd end) {
    final from = view.tube;
    view.tube = end.tube;
    switchTube(from);
    ship.glideTube = null;
    _lapEnd = null;
    // Just short of the rim, so that the rim's ring still shows.
    _tubeStart = end.rim - 1e-6;
    endlessTube
      ..course = (
        bendFrom: end.rim + EndlessTube.ahead + EndlessTube.step,
        bendTo: double.infinity,
        ease: ShooterMode.runEase,
      )
      ..restart();
    _untilEnemy = firstEnemy;
    _spawned = 0;
    _lastKind = null;
    _stayLane = null;
    _staySpawns = 0;
    _kills = 0;
  }

  /// The game's view of the tube.
  TubeView get view => gameRef.view;

  /// The game's random numbers.
  math.Random get random => gameRef.random;

  /// The tube the ship flies down: the view's.
  Tube get tube => view.tube;

  /// Switches from the tube [from] to the view's new tube without stopping.
  ///
  /// The ship keeps its angle round the axis, on the new tube's nearest
  /// step. The enemies, spikes, shots and explosions go, and the time in the
  /// tube starts again.
  void switchTube(Tube from) {
    if (ship.isLoaded) {
      ship.switchFrom(from);
    }
    _clearEnemies();
    _clearBlasts();
    _clearSparks();
    _tubeTime = 0;
  }

  final tubeGroup = Component();
  late final ship = ShipComponent(from: from?.ship);
  final explosionGroup = Component(priority: 5);

  RunnerState get state => _state;
  var _state = RunnerState.ready;

  /// How long the game has been in its state, in seconds of the game.
  double _stateTime = 0;

  /// How long the game has been on in this tube, in seconds of the game:
  /// since the last change of tube or the last new game.
  double get tubeTime => _tubeTime;
  double _tubeTime = 0;

  /// Whether the player can move the ship.
  bool get canMove => _state == RunnerState.play;

  /// Whether the game waits for the player, at READY or Game Over.
  bool get isWaiting => isReady || isOver;

  /// Whether the game waits at READY.
  bool get isReady => _state == RunnerState.ready;

  /// Whether the game is over and the world stands still.
  bool get isOver => _state == RunnerState.over;

  /// How long since the ship last fired, in seconds of the game.
  double _sinceShot = PlayerComponent.firePeriod;

  late final stars = FlightStarsComponent(this);

  /// How far the ship has flown along the tube's axis, in tube units.
  double get flown => _flown;
  double _flown = run?.from ?? 0;

  /// The components that draw the tube, the ship's lane over it in the
  /// ship's colour as Tube Shooter does, the spikes, and on a run, the next
  /// round's tube.
  PositionComponent? _tube;
  PositionComponent? _lane;
  PositionComponent? _spikesDrawing;
  PositionComponent? _fadingSpikesDrawing;
  PositionComponent? _next;

  /// Where the section is along the axis, if any, and how far the ship had
  /// flown when it first showed: see [_moveSection].
  double? _sectionAt;
  double? _sectionShown;

  /// Where the section is along the axis, if any.
  @visibleForTesting
  double? get sectionAt => _sectionAt;

  /// How opaque the section's fill is, at most.
  static const sectionAlpha = 0.3;

  /// How far the ship flies while the section's fill fades in as it first
  /// shows, and fades out as it passes the ship, in tube units.
  static const sectionFade = EndlessTube.ringSpacing;

  /// How far behind the ship's ring the section is when it has faded out, in
  /// tube units: less than [Tube.eye] less [TubeView.near], past which a
  /// closed tube's section has nothing to fill.
  static const sectionPast = 0.6;

  /// The sparks where something went through the section, in
  /// [explosionGroup], and those of the bolts that still cross it: see
  /// [_sparkSection].
  final _sparks = <RunnerSparksComponent>[];
  final _boltSparks = <RunnerZapperComponent, RunnerSparksComponent>{};

  /// The sparks where something went through the section.
  @visibleForTesting
  List<RunnerSparksComponent> get sparks => UnmodifiableListView(_sparks);

  /// The random numbers for the sparks, kept apart from [random] as
  /// [_boltRandom] is.
  final _sparkRandom = math.Random(0);

  /// The component that fills the section, and the groups it goes in: in
  /// the camera's backdrop, under the world, for an open tube; or in the
  /// camera's viewport, over the world, for a closed one.
  ///
  /// This way, what is farther than the section shows behind it. In an open
  /// tube, the tube's nearer faces hide all that is behind the section, so
  /// only what's on the section or nearer shows, over it. In a closed tube,
  /// the section covers only what is farther, except for shapes that stick
  /// out from a nearer stretch of the tube.
  PositionComponent? _sectionFill;
  @visibleForTesting
  PositionComponent? get sectionFill => _sectionFill;
  final _underGroup = _AsInWorld(priority: 1);
  final _overGroup = _AsInWorld(priority: -1);

  /// The components that draw the flash as an enemy comes: its lane, a
  /// seeder's spike, and their halo when the renderer doesn't draw glows.
  PositionComponent? _flashLane;
  PositionComponent? _flashSpike;
  PositionComponent? _halo;

  /// The enemies climbing the tube, and the spikes the seeders laid.
  ///
  /// The enemies are in the order they came. Since they all climb at the same
  /// speed, that order is also nearest first.
  final _enemies = <RunnerEnemyComponent>[];
  final _spikes = <Spike>[];

  /// The enemies and climbers' shots that passed the ship and fade out as
  /// they leave (see [LeavesTube]), and the spikes that are wholly behind
  /// the ship and fade out until they're `goneBehind` its ring.
  final _leaving = <LeavesTube>[];
  final _fadingSpikes = <_FadingSpike>[];

  /// How long the enemies, the climbers' shots and the spikes take to fade
  /// out when the ship is lost, in seconds of the game: longer than
  /// [TubeHost.respawnTime], so that READY may end their fade early.
  static const lostFadeTime = 2.0;

  /// The seconds of the game in this mode, for the spikes' fades.
  double _clock = 0;

  /// How far a spike's line reaches from its middle, in tube units.
  static const _spikeReach = 0.03;

  /// How far a shape's glow reaches past its shape, at most, in tube units.
  static const _glowMargin = 0.1;

  /// The enemies climbing the tube, nearest first.
  Iterable<RunnerEnemyComponent> get enemies => _enemies;

  /// The seeders climbing the tube, nearest first.
  Iterable<RunnerSeederComponent> get seeders =>
      _enemies.whereType<RunnerSeederComponent>();

  /// The spikes the seeders laid, in the order they came.
  List<Spike> get spikes => UnmodifiableListView(_spikes);

  /// The ship's shots, the climbers' shots, and the explosions of the
  /// enemies the ship's shots destroyed, in [explosionGroup].
  final _shots = <RunnerShotComponent>[];
  final _enemyShots = <RunnerEnemyShotComponent>[];
  final _blasts = <PlacedExplosionComponent>[];

  /// All of these, and their marks, kept from one frame to the next for the
  /// tube to place them.
  final _placed = <TubePlaced>[];
  final _marks = <TubeMark>[];

  /// The explosions of the enemies the ship's shots destroyed that still
  /// show.
  ///
  /// The mode that plays a run keeps placing them after the run's play is
  /// over.
  Iterable<PlacedExplosionComponent> get blasts =>
      _blasts.where((blast) => !blast.isRemoving && !blast.isRemoved);

  /// Whether enemies come.
  ///
  /// Tests turn it off, and so does a mode for its run when that mode's own
  /// tests turn its enemies off.
  bool spawning = true;

  /// How long until the next enemy comes, in seconds of the game.
  double _untilEnemy = firstEnemy;

  /// How many enemies came since play began or resumed, a pair counting as
  /// one, and the kind of the last one.
  int _spawned = 0;
  EnemyKind? _lastKind;

  /// The ship's lane in the last frame of play, and how many enemies came
  /// since the ship moved into it, or since play began or resumed.
  ///
  /// Once [aimAfter] enemies came with the ship staying in its lane, the
  /// next ones come in that lane.
  int? _stayLane;
  int _staySpawns = 0;
  static const aimAfter = 2;

  /// On a run, the enemies still to come, in order.
  late final _queue = <EnemyKind>[...?run?.sequence];

  /// On a run, how many enemies are left to come when its end is set, a pair
  /// counting as one, and
  /// how far past the last one's ring the end goes.
  ///
  /// The margin covers the drift in the spacing of the spawns as the ship
  /// speeds up.
  static const endSpawns = 2;
  static const endMargin = 2.0;

  /// How many enemies the ship's shots destroyed since the game, the run or
  /// the tube began, or since the ship was last lost.
  int _kills = 0;

  /// How fast the ship flies now, in tube units a second.
  double get speed => math.min(flightSpeed * (1 + speedUp * _kills), topSpeed);

  /// How many stars fly by: [TubeHost.starCount], and [TubeHost.starsUp]'s
  /// step more for each enemy whose destruction made the ship faster, up to
  /// its max.
  ///
  /// Like [speed], it goes back to [TubeHost.starCount] when the ship is
  /// lost.
  int get starCount {
    final toTop = ((topSpeed / flightSpeed - 1) / speedUp).ceil();
    final speedUps = math.min(_kills, math.max(toTop, 0));
    final base = gameRef.starCount;
    final (:step, :max) = gameRef.starsUp;
    return math.max(base, math.min(base + step * speedUps, max));
  }

  /// How long after an enemy the next one comes, at the ship's [speed].
  ///
  /// It is shorter than [firstEnemyPeriod] by as much as the ship is faster
  /// than [flightSpeed], so the enemies stay the same distance apart along
  /// the tube.
  double get enemyPeriod => firstEnemyPeriod * flightSpeed / speed;
  static const firstEnemyPeriod = 3.0;

  /// The inputs of the last time the tube's paths were made: how far the
  /// ship had flown, the view's version, the ship's lane and its colour, the
  /// flashing enemy and its flash, the bolts and their opacity.
  double _tubeFlown = double.nan;
  int _tubeVersion = -1;
  int? _tubeLane;
  Color? _tubeLaneColor;
  RunnerEnemyComponent? _tubeFlasher;
  double _tubeFlash = 0;
  List<TubeBolt> _tubeBolts = const [];
  double _tubeBoltAlpha = 1;

  /// The zappers whose bolts ran when the ship was lost, and when that was
  /// on [_clock]: their bolts fade out over [TubeHost.boltFadeTime].
  List<RunnerZapperComponent> _fadingZappers = const [];
  double _boltsLostAt = 0;

  /// The components that draw the zappers' bolts, and their halo when the
  /// renderer doesn't draw glows.
  PositionComponent? _bolts;
  PositionComponent? _boltHalo;

  /// The random numbers for the bolts' zigzags.
  ///
  /// They are kept apart from [random] so that drawing doesn't change the
  /// game's random sequence, as in Tube Shooter.
  final _boltRandom = math.Random(0);

  /// How many seconds into the zappers' pulse period the game is, with the
  /// period of Tube Shooter's first level. The pulse comes at the period's
  /// end.
  double _pulseClock = 0;

  /// Whether the zappers are pulsing.
  bool get isPulsing => _pulseClock >= _level.pulsePeriod - _level.pulseTime;

  /// Whether the zappers' bolts destroy the ship: while they pulse, from
  /// [TubeHost.boltGrace] into the pulse.
  bool get isStriking =>
      isPulsing &&
      _pulseClock >= _level.pulsePeriod - _level.pulseTime + TubeHost.boltGrace;

  /// Whether the zappers flash white, just before a pulse.
  bool get isWarning {
    final pulse = _level.pulsePeriod - _level.pulseTime;
    return _pulseClock < pulse && _pulseClock >= pulse - _level.pulseWarning;
  }

  /// Tube Shooter's first level, which sets the enemies' pace.
  static final _level = levels.first;

  /// How many quads the tube's paths have.
  int _quads = 0;

  /// Returns the glow of a coming enemy in its [color], reaching [widths]
  /// line widths with [strength], or null when [strength] is 0.
  static VectorRasterizerGlow? flashGlow(
    double widths,
    double strength,
    Color color,
  ) => strength > 0
      ? VectorRasterizerGlow.widths(widths, strength: strength, color: color)
      : null;

  /// How many quads the tube's paths have.
  int get quads => _quads;

  /// What a game with another renderer resumes from.
  RunnerSnapshot get snapshot => (
    state: _state,
    stateTime: _stateTime,
    tubeTime: _tubeTime,
    flown: _flown,
    sinceShot: _sinceShot,
    untilEnemy: _untilEnemy,
    spawned: _spawned,
    lastKind: _lastKind,
    stayLane: _stayLane,
    staySpawns: _staySpawns,
    kills: _kills,
    queue: [..._queue],
    playEnd: run?.playEnd ?? double.infinity,
    pulseClock: _pulseClock,
    ship: ship.snapshot,
    spikes: [
      for (final spike in _spikes)
        (lane: spike.lane, far: spike.far, near: spike.near),
    ],
    enemies: [for (final enemy in _enemies) enemy.snapshot],
    shots: [for (final shot in _shots) shot.snapshot],
    enemyShots: [for (final shot in _enemyShots) shot.snapshot],
    course: endlessTube.course,
    tubeStart: _tubeStart,
    lapEnd: _lapEnd,
  );

  /// Resumes from the state, times, spikes, enemies and shots in [from], and
  /// makes the tube's rings again.
  void _goOnFrom(RunnerSnapshot from) {
    _state = from.state;
    _stateTime = from.stateTime;
    _tubeTime = from.tubeTime;
    _flown = from.flown;
    _sinceShot = from.sinceShot;
    _untilEnemy = from.untilEnemy;
    _spawned = from.spawned;
    _lastKind = from.lastKind;
    _stayLane = from.stayLane;
    _staySpawns = from.staySpawns;
    _kills = from.kills;
    _queue
      ..clear()
      ..addAll(from.queue);
    if (run != null) {
      _endRunAt(from.playEnd);
    } else {
      endlessTube.course = from.course;
      _tubeStart = from.tubeStart;
      _lapEnd = from.lapEnd;
    }
    _pulseClock = from.pulseClock;
    for (final (:lane, :far, :near) in from.spikes) {
      _spikes.add(Spike(lane, far)..near = near);
    }
    for (final enemy in from.enemies) {
      final RunnerEnemySnapshot(:kind, :spawnLane, :at, :own) = enemy;
      final component = switch (kind) {
        EnemyKind.seeder => RunnerSeederComponent(
          _spikes[(own! as ({int spike})).spike],
          from: enemy,
        ),
        EnemyKind.climber => RunnerClimberComponent(
          spawnLane,
          at,
          split: (own! as ({Object? split, double? untilFire})).split,
          from: enemy,
        ),
        EnemyKind.zapper => RunnerZapperComponent(spawnLane, at, from: enemy),
        EnemyKind.splitter => RunnerSplitterComponent(
          spawnLane,
          at,
          from: enemy,
        ),
        EnemyKind.edgeWalker => RunnerEdgeWalkerComponent(
          spawnLane,
          at,
          from: enemy,
        ),
      };
      _enemies.add(component);
      add(component);
    }
    for (final (:lane, :at, :previousAt) in from.shots) {
      final shot = RunnerShotComponent(lane, at)..previousAt = previousAt;
      _shots.add(shot);
      add(shot);
    }
    for (final (:lane, :at, :previousAt) in from.enemyShots) {
      final shot = RunnerEnemyShotComponent(lane, at)..previousAt = previousAt;
      _enemyShots.add(shot);
      add(shot);
    }
    // Each ring turns from the one before, so the rings are made again from
    // the first one, to come out as they were.
    endlessTube
      ..advanceTo(0)
      ..advanceTo(_flown);
  }

  @override
  void onLoad() {
    addAll([tubeGroup, ship, explosionGroup]);
    gameRef.camera.backdrop.add(_underGroup);
    gameRef.camera.viewport.add(_overGroup);
    if (from != null && isReady) {
      gameRef.camera.viewport.add(gameRef.readyText);
    }
    if (run != null) {
      // The ship stays hidden until the run begins.
      if (from == null) {
        ship.isVisible = false;
      }
      return;
    }
    endlessTube.advanceTo(_flown);
    // Under the world, as Tube Shooter's stars are.
    gameRef.camera.backdrop.add(stars);
    if (from == null) {
      _waitForPlayer();
    } else if (isOver) {
      gameRef.camera.viewport.add(gameRef.gameOverText);
    }
    _updateTube();
  }

  @override
  void onRemove() {
    _underGroup.removeFromParent();
    _overGroup.removeFromParent();
    super.onRemove();
  }

  /// Begins the [run] with the ship at [step], straight into play, and flies
  /// [dt] seconds into it.
  void beginRun(int step, double dt) {
    ship
      ..step = step
      ..isVisible = true;
    _beginPlay();
    advance(dt);
  }

  /// Flies the ship, then applies the game's rules. On a [run], the ship
  /// flies only while the game is on, or over: see [_overFlight].
  void advance(double dt) {
    if (_state == RunnerState.over) {
      _flown += _overFlight(dt);
    } else if (run == null || _state == RunnerState.play) {
      _flown += speed * dt;
    }
    _step(dt);
    if (_lapEnd case final end?) {
      if (_flown >= end.rim) {
        _beginTube(end);
      } else {
        ship
          ..glideTube = end.tube
          ..glide = _eased(
            ((_flown - end.exit) / (end.rim - end.exit)).clamp(0.0, 1.0),
          );
      }
    }
    endlessTube.advanceTo(_flown);
    _updateTube();
  }

  /// How far short of where the tube's play ends the ship stops at Game
  /// Over, in tube units: see [_overFlight].
  static const overStop = EndlessTube.ahead / 2;

  /// Returns how far the ship flies over [dt] seconds of Game Over.
  ///
  /// It flies at its [speed], except that it brakes evenly to a stop
  /// [overStop] short of where the [run]'s play or the lap ends, so that it
  /// never gets to the next tube. It starts braking [overStop] before that
  /// stop.
  double _overFlight(double dt) {
    final end = run?.playEnd ?? _lapEnd?.exit ?? double.infinity;
    final left = end - overStop - _flown;
    if (left <= 0) {
      return 0;
    }
    final pace = math.min(1.0, math.sqrt(left / overStop));
    return math.min(left, speed * pace * dt);
  }

  /// Shows the time in the tube, after the components have updated.
  void afterUpdate(double dt) {
    final seconds = _tubeTime.floor();
    gameRef.roundText.text =
        'TIME ${seconds ~/ 60}:${(seconds % 60).toString().padLeft(2, '0')}';
  }

  void _setState(RunnerState state) {
    _state = state;
    _stateTime = 0;
    gameRef.forgetWaitPointers();
  }

  /// Applies the game's rules over [dt] seconds of the world's time, after
  /// the ship flew.
  void _step(double dt) {
    _stateTime += dt;
    _clock += dt;
    if (_leaving.isNotEmpty || _fadingSpikes.isNotEmpty) {
      _leaving.removeWhere((shape) {
        final gone = shape.leave(dt, _flown);
        if (gone) {
          shape.removeFromParent();
        }
        return gone;
      });
      _fadingSpikes.removeWhere((fading) => _fadeOf(fading) <= 0);
      _tubeFlown = double.nan;
    }
    switch (_state) {
      case RunnerState.play:
        _tubeTime += dt;
        final wasPulsing = isPulsing;
        _pulseClock = (_pulseClock + dt) % _level.pulsePeriod;
        if (!wasPulsing &&
            isPulsing &&
            _enemies.any(
              (enemy) => enemy is RunnerZapperComponent && enemy.isZapping,
            )) {
          gameRef.play(Sound.zap);
        }
        _updateEnemies(dt);
        _updateShots(dt);
        _hit();
        _collide();
        _dropPassed();
      case RunnerState.dying:
        if (_stateTime >= TubeHost.respawnTime) {
          if (gameRef.lives == 0) {
            _gameOver();
          } else {
            ship.revive();
            _waitForPlayer();
          }
        }
      case RunnerState.ready || RunnerState.over:
        break;
    }
    _sparkSection();
  }

  /// Destroys the ship if an enemy, a spike or a climber's shot touches it.
  ///
  /// Any of them in the ship's lane touches it when it reaches the ship's
  /// ring, however the ship got into that lane. Those that passed the ring
  /// earlier are already gone, through [_dropPassed]. A zapper's bolt down
  /// the ship's lane destroys the ship too, once it has shown for
  /// [TubeHost.boltGrace].
  void _collide() {
    final lane = ship.lane;
    if (_spikes.any(
          (spike) =>
              spike.lane == lane && spike.near <= _flown && _flown <= spike.far,
        ) ||
        _enemies.any(
          (enemy) =>
              (enemy.at <= _flown && enemy.hits(lane)) ||
              (enemy is RunnerZapperComponent &&
                  enemy.isZapping &&
                  isStriking &&
                  enemy.lane == lane),
        ) ||
        _enemyShots.any((shot) => shot.lane == lane && shot.at <= _flown)) {
      _destroyShip();
    }
  }

  /// Makes the enemies and the climbers' shots that reached the ship's ring
  /// leave, and the spikes that are wholly behind it fade out.
  void _dropPassed() {
    final tube = view.tube;
    bool leaves(LeavesTube shape, double at, double speed) {
      if (at > _flown) {
        return false;
      }
      shape.startLeaving(
        speed,
        _goneBehind(
          EndlessTube.pointOf(shape.mark, tube),
          shape.reach * tube.laneWidth,
        ),
      );
      _leaving.add(shape);
      return true;
    }

    _enemies.removeWhere(
      (enemy) => leaves(enemy, enemy.at, RunnerEnemyComponent.climbSpeed),
    );
    _enemyShots.removeWhere(
      (shot) => leaves(shot, shot.at, RunnerEnemyShotComponent.speed),
    );
    _spikes.removeWhere((spike) {
      if (spike.far >= _flown) {
        return false;
      }
      _fadingSpikes.add((
        spike: spike,
        goneBehind: _goneBehind(tube.middles[spike.lane], _spikeReach),
        since: _clock,
        fadeTime: LeavesTube.leastFadeTime,
      ));
      return true;
    });
  }

  /// Returns how far behind the ship's ring a shape whose middle is at
  /// [point] of the tube's outline, and that reaches [reach] tube units from
  /// it, is wholly off the screen with its glow, or past [TubeView.near] if
  /// sooner.
  ///
  /// Behind the ship, the tube runs about straight toward the eye, which
  /// is [Tube.eye] behind the ship's ring on the axis. So the shape grows
  /// away from the axis's place in the world as it comes nearer.
  double _goneBehind(Offset point, double reach) {
    final visible = gameRef.camera.visibleWorldRect;
    final unit = view.rimScale;
    final glowing = reach + _glowMargin;
    // How many times as far from the axis as at the ship's ring it is when
    // it's gone.
    var grown = Tube.eye / TubeView.near;
    // Past an edge [edge] world units from the axis, with its nearest part
    // [inner] tube units from it, toward that edge.
    void past(double inner, double edge) {
      if (inner > 0) {
        grown = math.min(grown, math.max(1, edge / (unit * inner)));
      }
    }

    past(point.dx - glowing, visible.right);
    past(-point.dx - glowing, -visible.left);
    past(point.dy - glowing, visible.bottom);
    past(-point.dy - glowing, -visible.top);
    return math.max(0.05, Tube.eye * (1 - 1 / grown));
  }

  /// Returns the opacity of a [fading] spike, as [LeavesTube.fadeOf] does.
  double _fadeOf(_FadingSpike fading) => LeavesTube.fadeOf(
    _flown - fading.spike.far,
    fading.goneBehind,
    _clock - fading.since,
    fading.fadeTime,
  );

  /// Makes the enemies, the climbers' shots and the spikes fade out where
  /// they are, over [lostFadeTime], as the ship is lost. The ship's shots
  /// go at once.
  void _fadeAllOut() {
    for (final shot in _shots) {
      shot.removeFromParent();
    }
    _shots.clear();
    for (final enemy in _enemies) {
      enemy.startLeaving(
        RunnerEnemyComponent.climbSpeed,
        null,
        fadeTime: lostFadeTime,
      );
    }
    for (final shot in _enemyShots) {
      shot.startLeaving(
        RunnerEnemyShotComponent.speed,
        null,
        fadeTime: lostFadeTime,
      );
    }
    _leaving
      ..addAll(_enemies)
      ..addAll(_enemyShots);
    _enemies.clear();
    _enemyShots.clear();
    _fadingSpikes.addAll([
      for (final spike in _spikes)
        (spike: spike, goneBehind: null, since: _clock, fadeTime: lostFadeTime),
    ]);
    _spikes.clear();
    _tubeFlown = double.nan;
  }

  /// Removes the enemies, the climbers' shots and the spikes that still fade
  /// out.
  void _clearFading() {
    for (final shape in _leaving) {
      shape.removeFromParent();
    }
    _leaving.clear();
    _fadingSpikes.clear();
    _fadingZappers = const [];
    _tubeFlown = double.nan;
  }

  /// Fires a shot from [climber] down its lane toward the ship, unless the
  /// tube already holds the `maxEnemyShots` of Tube Shooter's first level.
  void fireFrom(RunnerClimberComponent climber) {
    if (_state != RunnerState.play ||
        _enemyShots.length >= levels.first.maxEnemyShots) {
      return;
    }
    final shot = RunnerEnemyShotComponent(climber.currentLane, climber.at);
    _enemyShots.add(shot);
    add(shot);
    _tubeFlown = double.nan;
    gameRef.play(Sound.enemyFire);
  }

  /// Flies the ship's shots over [dt] seconds of the game, and fires new
  /// ones.
  ///
  /// It drops the shots that are [RunnerShotComponent.range] ahead of the
  /// ship, and those the tube hid when it last placed them, so they can't
  /// hit what doesn't show. While the player fires, a shot goes down the
  /// ship's lane every `PlayerComponent.firePeriod`, with at most
  /// `PlayerComponent.maxShots` in the tube, as in Tube Shooter.
  void _updateShots(double dt) {
    for (final shot in _shots) {
      shot.fly(dt, speed);
      // It fades as it goes, down to [RunnerShotComponent.fadeTo] at its
      // range.
      if (shot.isLoaded) {
        shot.drawing.opacity =
            1 -
            (1 - RunnerShotComponent.fadeTo) *
                (shot.at - _flown) /
                RunnerShotComponent.range;
      }
    }
    _shots.removeWhere((shot) {
      final gone =
          !shot.isVisible || shot.at > _flown + RunnerShotComponent.range;
      if (gone) {
        shot.removeFromParent();
      }
      return gone;
    });
    _sinceShot += dt;
    if (gameRef.isFiring &&
        _sinceShot >= PlayerComponent.firePeriod &&
        _shots.length < PlayerComponent.maxShots) {
      _sinceShot = 0;
      final shot = RunnerShotComponent(ship.lane, _flown);
      _shots.add(shot);
      add(shot);
      // Places the shot this frame, even if nothing else moved.
      _tubeFlown = double.nan;
      gameRef.play(Sound.fire);
    }
  }

  /// Resolves the shots' hits, as in Tube Shooter.
  ///
  /// Each shot hits the nearest spike, enemy or climber's shot in its lane
  /// that it reached or passed since it last flew. Only the enemies and
  /// shots that showed where the tube last placed them count. A seeder sits
  /// at its spike's near end, so the spike stands for it.
  ///
  /// A shot that hits an enemy destroys it and scores; a destroyed seeder
  /// leaves its spike behind. A shot that hits a spike cuts it back by
  /// `ShooterMode.spikeHit` from its near end and scores. A shot that hits a
  /// climber's shot destroys it.
  void _hit() {
    for (final shot in [..._shots]) {
      Object? target;
      var nearest = double.infinity;
      void aim(Object at, double distance) {
        if (distance < nearest) {
          target = at;
          nearest = distance;
        }
      }

      for (final spike in _spikes) {
        if (spike.lane == shot.lane &&
            spike.near <= shot.at &&
            spike.far >= shot.previousAt) {
          aim(spike, spike.near);
        }
      }
      for (final enemy in _enemies) {
        if (enemy is! RunnerSeederComponent &&
            enemy.isVisible &&
            enemy.canBeShot &&
            enemy.currentLane == shot.lane &&
            _meet(shot, enemy.previousAt, enemy.at)) {
          aim(enemy, enemy.at);
        }
      }
      for (final enemyShot in _enemyShots) {
        if (enemyShot.lane == shot.lane &&
            enemyShot.isVisible &&
            _meet(shot, enemyShot.previousAt, enemyShot.at)) {
          aim(enemyShot, enemyShot.at);
        }
      }
      if (target == null) {
        continue;
      }
      _shots.remove(shot);
      shot.removeFromParent();
      switch (target) {
        case final Spike spike:
          _hitSpike(spike);
        case final RunnerEnemyComponent enemy:
          destroyEnemy(enemy);
        case final RunnerEnemyShotComponent enemyShot:
          _burst(enemyShot.mark, TubeColors.shot);
          gameRef.play(Sound.spike);
          _enemyShots.remove(enemyShot);
          enemyShot.removeFromParent();
      }
    }
  }

  /// Whether [shot] met something that climbed from [previousAt] to [at]
  /// when both last moved: it was ahead of the shot before, and now it
  /// isn't.
  static bool _meet(RunnerShotComponent shot, double previousAt, double at) =>
      shot.previousAt <= previousAt && shot.at >= at;

  /// Destroys the seeder at [spike]'s near end if it is still there.
  /// Otherwise cuts [spike] back and scores.
  void _hitSpike(Spike spike) {
    final seeder = seeders
        .where((seeder) => identical(seeder.spike, spike))
        .firstOrNull;
    if (seeder != null) {
      destroyEnemy(seeder);
      return;
    }
    _burst((
      lane: spike.lane,
      at: spike.near,
      flip: null,
      across: null,
    ), TubeColors.spikes);
    spike.near = math.min(spike.near + ShooterMode.spikeHit, spike.far);
    gameRef.score += ShooterMode.spikeScore;
    gameRef.play(Sound.spike);
    if (spike.near >= spike.far) {
      _spikes.remove(spike);
    }
  }

  /// Blows [enemy] up where it is along the tube and adds its score.
  ///
  /// As in Tube Shooter, a seeder's spike stays, and a splitter splits.
  @visibleForTesting
  void destroyEnemy(RunnerEnemyComponent enemy) {
    gameRef.score += enemy.kind.score;
    _kills++;
    gameRef.play(Sound.explosion);
    final blast = PlacedExplosionComponent(
      enemy.mark,
      rayColor: enemy.kind.color,
    );
    _blasts.add(blast);
    explosionGroup.add(blast);
    _tubeFlown = double.nan;
    if (enemy is RunnerSplitterComponent) {
      _split(enemy);
    } else {
      _enemies.remove(enemy);
      enemy.removeFromParent();
    }
  }

  /// Adds a small explosion in [color] at [mark], which stays there as the
  /// tube flies by, for a spike or a climber's shot that a shot hits.
  void _burst(TubeMark mark, Color color) {
    final blast = PlacedExplosionComponent(mark, color: color, small: true);
    _blasts.add(blast);
    explosionGroup.add(blast);
    _tubeFlown = double.nan;
  }

  /// The colour of the tube now, and of its section's fill.
  Color get _tubeColor => run?.color ?? _colorOf(view.tube);

  /// The colour of [tube]'s level in Tube Shooter, as on a run, or the
  /// tube's usual colour if no level has it.
  static Color _colorOf(Tube tube) {
    for (final level in levels) {
      if (level.tube == tube) {
        return level.color;
      }
    }
    return TubeColors.tube;
  }

  /// Removes the enemies' explosions.
  void _clearBlasts() {
    for (final blast in _blasts) {
      blast.removeFromParent();
    }
    _blasts.clear();
  }

  /// Sets the run's play end to [playEnd], along with its exit and the next
  /// round's rim.
  void _endRunAt(double playEnd) {
    final run = this.run!;
    final (:exit, :rim) = run.endAt(playEnd);
    run
      ..playEnd = playEnd
      ..exit = exit
      ..next = (tube: run.next.tube, rim: rim);
  }

  /// Blows the ship up, fades it out, and takes a life. The enemies, spikes
  /// and climbers' shots fade out (see [_fadeAllOut]), the ship's shots go,
  /// and the ship flies at [flightSpeed] again.
  void _destroyShip() {
    gameRef.lives--;
    gameRef.play(Sound.crash);
    explosionGroup.add(
      RunnerExplosionComponent(
        position: ship.position.clone(),
        angle: ship.angle,
        scale: ship.scale.clone(),
        color: TubeColors.ship,
      ),
    );
    ship.fadeOut();
    _kills = 0;
    // On a run, the enemies come again, unless the run's end already shows,
    // a split splitter as the splitter, if any of its climbers is left. As
    // when play resumes off a run, [firstSeeders] seeders come first.
    if (run case final run?
        when run.playEnd - (run.tube.course?.ease ?? 0) > _farRing) {
      final splits = <Object>{};
      _queue.insertAll(0, [
        for (var i = 0; i < firstSeeders; i++) EnemyKind.seeder,
        for (final enemy in _enemies)
          if (enemy case RunnerClimberComponent(:final split?)) ...[
            if (splits.add(split)) EnemyKind.splitter,
          ] else
            enemy.kind,
      ]);
      _endRunAt(double.infinity);
    }
    _fadingZappers = [
      for (final enemy in _enemies)
        if (enemy is RunnerZapperComponent && enemy.isZapping) enemy,
    ];
    _boltsLostAt = _clock;
    _fadeAllOut();
    _setState(RunnerState.dying);
  }

  /// Shows READY, until a tap or a key.
  void _waitForPlayer() {
    gameRef.camera.viewport.add(gameRef.readyText);
    _setState(RunnerState.ready);
  }

  /// Starts the game, or resumes it after the ship was lost.
  ///
  /// The first enemy comes [firstEnemy] seconds later, and the
  /// [firstSeeders] come first again. What still fades out goes.
  void _beginPlay() {
    gameRef.readyText.removeFromParent();
    _clearFading();
    _untilEnemy = firstEnemy;
    _spawned = 0;
    _lastKind = null;
    _stayLane = null;
    _staySpawns = 0;
    _setState(RunnerState.play);
  }

  /// Shows Game Over until a tap or Enter, while the tube and the stars fly
  /// on: see [_overFlight].
  void _gameOver() {
    _setState(RunnerState.over);
    ship.isVisible = false;
    gameRef.camera.viewport.add(gameRef.gameOverText);
  }

  /// Starts a new game in this mode, waiting at READY.
  ///
  /// The explosions go, the lives are full, and the time in the tube and the
  /// score start from 0.
  void _newGame() {
    explosionGroup.removeAll(explosionGroup.children.toList());
    _clearSparks();
    _blasts.clear();
    gameRef.lives = TubeHost.startLives;
    _tubeTime = 0;
    gameRef.score = 0;
    gameRef.gameOverText.removeFromParent();
    _clearFading();
    ship.revive();
    _waitForPlayer();
  }

  /// Ends a wait: starts a new game if the game is over, or else plays.
  void endWait() {
    if (_state == RunnerState.over) {
      _newGame();
    } else {
      _beginPlay();
    }
  }

  /// Makes the tube's paths again when something they show changed, and
  /// places the enemies, shots and explosions where they show.
  ///
  /// The paths change when the ship flies or changes lanes, an enemy's flash
  /// or a bolt changes, or the view changes.
  ///
  /// When the last enemy comes, the lane it came in flashes over the enemy's
  /// [RunnerEnemyComponent.flashTime]. The lane fades from the enemy's
  /// colour to its own. If it's the ship's lane, it fades instead from the
  /// ship's colour with the enemy's added. Its lines and a seeder's spike
  /// glow, and the glow fades out. With the renderers that don't draw glows,
  /// wider, see-through copies in the enemy's colour stand in for the glow.
  ///
  /// While the zappers pulse, their bolts zigzag down their lanes to the
  /// ship's ring. They glow in their colour, or have wider, see-through
  /// copies. When the ship is lost, the bolts that ran fade out over
  /// [TubeHost.boltFadeTime], with their zappers where they fade.
  ///
  /// One ring across the tube has a section, filled in the tube's colour at
  /// [sectionAlpha]: see [_moveSection]. A closed tube's is its
  /// cross-section there, over the world. An open tube's is the stretch of
  /// all its lanes up to there from the ring before, under the world. The
  /// fill fades in and out over [sectionFade], and is gone [sectionPast]
  /// behind the ship. It's outside the world, so it doesn't glow.
  void _updateTube() {
    // Once the section has faded out behind the ship, a new one comes.
    final findsSection = switch (_sectionAt) {
      final at? => at + sectionPast <= _flown,
      null => true,
    };
    if (findsSection) {
      _sectionAt = null;
    }
    // The ship knows its lane only after it loads. As in Tube Shooter, its
    // lane shows only during play.
    final lane = ship.isLoaded && canMove ? ship.lane : null;
    var flasher = _enemies.lastOrNull;
    final flash = flasher?.flash ?? 0;
    if (flash == 0) {
      flasher = null;
    }
    var bolts = <TubeBolt>[
      for (final enemy in _enemies)
        if (enemy is RunnerZapperComponent && enemy.isZapping)
          (lane: enemy.lane, far: enemy.at),
    ];
    var boltAlpha = 1.0;
    if (bolts.isEmpty && _fadingZappers.isNotEmpty) {
      boltAlpha = 1 - (_clock - _boltsLostAt) / TubeHost.boltFadeTime;
      if (boltAlpha > 0) {
        bolts = [
          for (final zapper in _fadingZappers)
            (lane: zapper.lane, far: zapper.at),
        ];
      } else {
        _fadingZappers = const [];
        boltAlpha = 1;
      }
    }
    final run = this.run;
    final tubeColor = _tubeColor;
    // In each tube, the ship's lane fades in as it does in Tube Shooter's
    // play.
    final laneColor = Color.lerp(
      tubeColor,
      TubeColors.ship,
      math.min(1.0, _tubeTime / ShooterMode.laneFadeTime),
    )!;
    if (_flown == _tubeFlown &&
        view.version == _tubeVersion &&
        lane == _tubeLane &&
        laneColor == _tubeLaneColor &&
        flasher == _tubeFlasher &&
        flash == _tubeFlash &&
        listEquals(bolts, _tubeBolts) &&
        boltAlpha == _tubeBoltAlpha) {
      return;
    }
    _tubeFlown = _flown;
    _tubeVersion = view.version;
    _tubeLane = lane;
    _tubeLaneColor = laneColor;
    _tubeFlasher = flasher;
    _tubeFlash = flash;
    _tubeBolts = bolts;
    _tubeBoltAlpha = boltAlpha;
    // The explosions and sparks remove themselves when they're done.
    _blasts.removeWhere((blast) => blast.isRemoving || blast.isRemoved);
    _sparks.removeWhere((sparks) => sparks.isRemoving || sparks.isRemoved);
    final placed = _placed
      ..clear()
      ..addAll(_enemies)
      ..addAll(_leaving)
      ..addAll(_shots)
      ..addAll(_enemyShots)
      ..addAll(_blasts)
      ..addAll(_sparks);
    final marks = _marks..clear();
    for (final shape in placed) {
      marks.add(shape is LeavesTube ? shape.shownMark : shape.mark);
    }
    final color = flasher?.kind.color ?? TubeColors.seeder;
    final quads = endlessTube.quadsAt(
      _flown,
      view,
      lane: lane,
      spikes: _spikes,
      fadingSpikes: [for (final fading in _fadingSpikes) fading.spike],
      marks: marks,
      flashLane: flasher?.spawnLane,
      flashSpike: flasher is RunnerSeederComponent ? flasher.spike : null,
      halo: gameRef.rendererGlows ? null : 2 * laneGlowWidths,
      bolts: bolts,
      random: _boltRandom,
      from: run?.from ?? _tubeStart,
      until: run?.exit ?? _lapEnd?.exit ?? double.infinity,
      next: switch ((run, _lapEnd)) {
        (final run?, _) when run.next.rim - _flown <= EndlessTube.ahead =>
          run.next,
        (null, final end?) when end.rim - _flown <= EndlessTube.ahead => (
          tube: end.tube,
          rim: end.rim,
        ),
        _ => null,
      },
      nextGoesOn: run == null,
      section: _sectionAt,
      findsHidden: findsSection,
    );
    if (findsSection) {
      _moveSection(quads.hidden);
    }
    _sectionFill?.removeFromParent();
    _sectionFill = null;
    if (_sectionAt case final at? when !quads.section.bounds.isEmpty) {
      final shown = _sectionShown ??= _flown;
      final alpha =
          sectionAlpha *
          math.min(1.0, (_flown - shown) / sectionFade) *
          math.min(1.0, (at + sectionPast - _flown) / sectionFade);
      if (alpha > 0) {
        gameRef.countPath();
        (tube.isOpen ? _underGroup : _overGroup).add(
          _sectionFill = gameRef.fillComponent(
            quads.section,
            tubeColor.withValues(alpha: tubeColor.a * alpha),
          ),
        );
      }
    }
    _quads =
        quads.tube.vertexCounts.length +
        quads.lane.vertexCounts.length +
        quads.next.vertexCounts.length +
        quads.spikes.vertexCounts.length +
        quads.fadingSpikes.vertexCounts.length +
        quads.flashLane.vertexCounts.length +
        quads.flashSpike.vertexCounts.length +
        quads.halo.vertexCounts.length +
        quads.bolts.vertexCounts.length +
        quads.boltHalo.vertexCounts.length;
    // The halo goes under the lines whose glow it stands in for and over
    // the others, as a glow would.
    _tube = _replaceQuads(_tube, quads.tube, tubeColor);
    _lane = _replaceQuads(_lane, quads.lane, laneColor);
    _next = _replaceQuads(
      _next,
      quads.next,
      run?.nextColor ?? _colorOf(_lapEnd?.tube ?? view.tube),
    );
    _spikesDrawing = _replaceQuads(
      _spikesDrawing,
      quads.spikes,
      TubeColors.spikes,
    );
    // One drawing holds them all, as bright as the newest.
    var fadingAlpha = 0.0;
    for (final fading in _fadingSpikes) {
      fadingAlpha = math.max(fadingAlpha, _fadeOf(fading));
    }
    _fadingSpikesDrawing = _replaceQuads(
      _fadingSpikesDrawing,
      quads.fadingSpikes,
      TubeColors.spikes.withValues(alpha: fadingAlpha.clamp(0.0, 1.0)),
    );
    _halo = _replaceQuads(
      _halo,
      quads.halo,
      color.withValues(alpha: haloAlpha * flash),
    );
    final glow = gameRef.rendererGlows
        ? flashGlow(laneGlowWidths, flash, color)
        : null;
    _flashLane = _replaceQuads(
      _flashLane,
      quads.flashLane,
      flasher?.spawnLane == lane
          ? _addLight(TubeColors.ship, color, flash)
          : Color.lerp(color, tubeColor, 1 - flash)!,
      glow: glow,
    );
    _flashSpike = _replaceQuads(
      _flashSpike,
      quads.flashSpike,
      TubeColors.spikes,
      glow: glow,
    );
    _boltHalo = _replaceQuads(
      _boltHalo,
      quads.boltHalo,
      TubeColors.bolts.withValues(alpha: haloAlpha * boltAlpha),
    );
    _bolts = _replaceQuads(
      _bolts,
      quads.bolts,
      TubeColors.bolts.withValues(alpha: boltAlpha),
      glow: gameRef.rendererGlows
          ? flashGlow(laneGlowWidths, boltAlpha, TubeColors.bolts)
          : null,
    );
    for (var i = 0; i < placed.length; i++) {
      placed[i].placeAt(quads.places[i]);
    }
  }

  /// Brings, climbs and splits the enemies over [dt] seconds of the game.
  ///
  /// The first enemy comes at [firstEnemy]. After that, the next one comes
  /// [enemyPeriod] after the last, with the period it had then. Each
  /// comes in the lane from [_spawnLane]. Its kind is picked at random
  /// among the [enemyKinds], or on a [run], it is the next in the run's
  /// sequence. On a run, none comes from past where its play ends.
  ///
  /// In a tube of [pairLanes] or more, after the [firstSeeders], the enemies
  /// come in pairs of the same kind, the second in the [_oppositeLane]. On a
  /// run, the second is the next in the sequence, if it's of the same kind.
  ///
  /// The enemies and the climbers' shots climb, and the splitters split when
  /// they get within [RunnerSplitterComponent.splitAhead] of the ship.
  void _updateEnemies(double dt) {
    if (ship.lane != _stayLane) {
      _stayLane = ship.lane;
      _staySpawns = 0;
    }
    _untilEnemy -= dt;
    if (_untilEnemy <= 0) {
      _untilEnemy += enemyPeriod;
      final run = this.run;
      if (run != null) {
        if (spawning && _farRing <= run.playEnd && _queue.isNotEmpty) {
          final pairs = _pairsAfter(_spawned);
          _spawned++;
          final kind = _queue.removeAt(0);
          final lane = _spawnLane();
          addEnemy(kind, lane);
          if (pairs && _queue.firstOrNull == kind) {
            addEnemy(_queue.removeAt(0), _oppositeLane(lane));
          }
        }
      } else if (spawning && _farRing <= (_lapEnd?.exit ?? double.infinity)) {
        // The first ones are seeders. After them, each enemy is of another
        // kind than the last one, except that seeders can follow seeders.
        final last = _lastKind;
        final picks = _spawned < firstSeeders
            ? const [EnemyKind.seeder]
            : [
                for (final kind in enemyKinds)
                  if (kind != last || kind == EnemyKind.seeder) kind,
              ];
        // Picking among a single kind would still take a number from
        // [random], and shift the random sequence for all that comes after.
        final kind =
            picks[picks.length == 1 ? 0 : random.nextInt(picks.length)];
        final pairs = _pairsAfter(_spawned);
        _spawned++;
        _lastKind = kind;
        final lane = _spawnLane();
        addEnemy(kind, lane);
        if (pairs) {
          addEnemy(kind, _oppositeLane(lane));
        }
      }
    }
    // Sets the run's end when the last enemies' rings are near enough to
    // tell. The end goes past those rings, and past where the run's bends
    // still show.
    if (run case final run? when run.playEnd == double.infinity) {
      final spawns = _queuedSpawns;
      if (spawns <= endSpawns) {
        final spacing = firstEnemyPeriod * flightSpeed;
        final ease = run.tube.course?.ease ?? 0;
        _endRunAt(_farRing + math.max(spacing * spawns + endMargin, ease));
      }
    }
    for (final enemy in _enemies) {
      enemy.climb(dt);
    }
    for (final shot in _enemyShots) {
      shot.climb(dt);
    }
    final near = _flown + RunnerSplitterComponent.splitAhead;
    _enemies
        .whereType<RunnerSplitterComponent>()
        .where((splitter) => splitter.at <= near)
        .toList()
        .forEach(_split);
  }

  /// Replaces [splitter] with two climbers where it is, as in Tube Shooter.
  ///
  /// The climbers flip from its lane onto the lanes on either side. At an
  /// open tube's end, a climber with no lane on its side stays in the
  /// splitter's lane. The climbers don't flash, as they didn't come down the
  /// tube.
  void _split(RunnerSplitterComponent splitter) {
    final index = _enemies.indexOf(splitter);
    _enemies.removeAt(index);
    splitter.removeFromParent();
    final climbers = <RunnerClimberComponent>[];
    final split = Object();
    for (final side in [-1, 1]) {
      final climber = RunnerClimberComponent(
        splitter.lane,
        splitter.at,
        flashes: false,
        split: split,
      );
      final to = tube.neighbour(splitter.lane, side);
      if (to != null) {
        climber.flip(to, tube);
      }
      climbers.add(climber);
    }
    // In the splitter's place, so the enemies stay nearest first.
    _enemies.insertAll(index, climbers);
    addAll(climbers);
    _tubeFlown = double.nan;
  }

  /// Whether the enemies come in pairs once [spawned] spawns came since play
  /// began or resumed: in a tube of [pairLanes] or more, after the
  /// [firstSeeders].
  bool _pairsAfter(int spawned) =>
      tube.laneCount >= pairLanes && spawned >= firstSeeders;

  /// How many spawns the run's queued enemies take to come: one for each
  /// enemy, or for each pair of the same kind where they come in pairs.
  int get _queuedSpawns {
    var spawns = 0;
    for (var i = 0; i < _queue.length; i++) {
      if (_pairsAfter(_spawned + spawns) &&
          i + 1 < _queue.length &&
          _queue[i + 1] == _queue[i]) {
        i++;
      }
      spawns++;
    }
    return spawns;
  }

  /// The lane across the tube from [lane], for the second enemy of a pair:
  /// half the lanes away, or on an open tube, the end lane farther from
  /// [lane].
  int _oppositeLane(int lane) {
    final count = tube.laneCount;
    if (!tube.isOpen) {
      return (lane + count ~/ 2) % count;
    }
    return lane < count / 2 ? count - 1 : 0;
  }

  /// The lane for the next enemy to come in: the ship's lane when the ship
  /// stayed in it while the last [aimAfter] enemies came, or else a random
  /// one.
  int _spawnLane() {
    // Takes a random lane even when it aims, so that the random sequence
    // for all that comes after stays as it was.
    final randomLane = random.nextInt(tube.laneCount);
    final aims = _staySpawns >= aimAfter;
    _staySpawns++;
    return aims ? ship.lane : randomLane;
  }

  /// Brings an enemy of [kind], one of [enemyKinds], in [lane].
  ///
  /// The enemy starts where it comes into sight as its flash ends. That is
  /// past the point where the tube will then hide the lane from the ship, at
  /// the ship's current speed, by as far as the enemy climbs over
  /// [RunnerEnemyComponent.flashTime]. If the farthest ring across the tube
  /// is nearer, the enemy starts there instead.
  @visibleForTesting
  void addEnemy(EnemyKind kind, int lane) {
    const flashTime = RunnerEnemyComponent.flashTime;
    final sight = endlessTube.sightAlong(
      lane,
      _flown + speed * flashTime,
      view,
      until: run?.exit ?? _lapEnd?.exit ?? double.infinity,
    );
    final far = math.min(
      _farRing,
      sight + RunnerEnemyComponent.climbSpeed * flashTime,
    );
    final RunnerEnemyComponent enemy;
    switch (kind) {
      case EnemyKind.seeder:
        final spike = Spike(lane, far);
        _spikes.add(spike);
        enemy = RunnerSeederComponent(spike);
      case EnemyKind.climber:
        enemy = RunnerClimberComponent(lane, far);
      case EnemyKind.zapper:
        enemy = RunnerZapperComponent(lane, far);
      case EnemyKind.splitter:
        enemy = RunnerSplitterComponent(lane, far);
      case EnemyKind.edgeWalker:
        enemy = RunnerEdgeWalkerComponent(lane, far);
    }
    _enemies.add(enemy);
    add(enemy);
  }

  /// The farthest ring across the tube, where the enemies come.
  double get _farRing {
    const spacing = EndlessTube.ringSpacing;
    return ((_flown + EndlessTube.ahead) / spacing).floor() * spacing;
  }

  /// Moves the section to the nearest ring across the tube whose section
  /// the tube hides wholly, at [hidden], if any, or else to the ring that
  /// comes after the farthest one, if that ring is in the current tube. It
  /// shows, and fades in, only once it comes into sight.
  void _moveSection(double? hidden) {
    final at = hidden ?? _farRing + EndlessTube.ringSpacing;
    final from = run?.from ?? _tubeStart;
    final until = run?.exit ?? _lapEnd?.exit ?? double.infinity;
    if (at > _flown && at > from && at < until) {
      _sectionAt = at;
      _sectionShown = null;
    }
  }

  /// Makes sparks fly from where something goes through the section, once it
  /// shows, in the colour of what does, or for the shots, which are white, in
  /// that of the section's fill.
  ///
  /// An enemy or a climber's shot makes a burst as it crosses the section's
  /// ring. So does a ship's shot, but in an open tube, it does as it crosses
  /// the ring before, where it enters the section. What a shot destroyed
  /// short of that makes none. A bolt makes a stream from the section's ring
  /// for as long as it reaches it.
  ///
  /// The sparks fly back against what made them: toward the ship from its
  /// shots, and away from it from all the others, which come toward it.
  ///
  /// It looks at how far each of them last moved, so it must be called once
  /// after each move.
  void _sparkSection() {
    final ring = _sectionAt;
    final at = _sectionShown != null && ring != null && ring > _flown
        ? ring
        : null;
    _boltSparks.removeWhere((zapper, sparks) {
      final goesOn =
          sparks.mark.at == at &&
          zapper.isZapping &&
          zapper.at >= sparks.mark.at &&
          _enemies.contains(zapper);
      if (!goesOn) {
        sparks.end();
      }
      return !goesOn;
    });
    if (at == null) {
      return;
    }
    for (final enemy in _enemies) {
      if (enemy.previousAt > at && enemy.at <= at) {
        _spark(enemy.mark, at, enemy.kind.color);
      }
      if (enemy is RunnerZapperComponent &&
          enemy.isZapping &&
          enemy.at >= at &&
          !_boltSparks.containsKey(enemy)) {
        _boltSparks[enemy] = _spark(
          enemy.mark,
          at,
          TubeColors.bolts,
          streams: true,
        );
      }
    }
    for (final shot in _enemyShots) {
      if (shot.previousAt > at && shot.at <= at) {
        _spark(shot.mark, at, _tubeColor, startColor: _tubeColor);
      }
    }
    final start = tube.isOpen ? at - EndlessTube.ringSpacing : at;
    for (final shot in _shots) {
      if (shot.previousAt < start && shot.at >= start) {
        _spark(
          shot.mark,
          start,
          _tubeColor,
          startColor: _tubeColor,
          towardShip: true,
        );
      }
    }
  }

  /// Adds sparks in [color] where [mark] is across the tube, but [at] along
  /// the axis, and returns them.
  RunnerSparksComponent _spark(
    TubeMark mark,
    double at,
    Color color, {
    Color startColor = const Color(0xFFFFFFFF),
    bool towardShip = false,
    bool streams = false,
  }) {
    final sparks = RunnerSparksComponent(
      (lane: mark.lane, at: at, flip: mark.flip, across: mark.across),
      color: color,
      startColor: startColor,
      towardShip: towardShip,
      streams: streams,
      random: _sparkRandom,
    );
    _sparks.add(sparks);
    explosionGroup.add(sparks);
    _tubeFlown = double.nan;
    return sparks;
  }

  /// Removes the sparks.
  void _clearSparks() {
    for (final sparks in _sparks) {
      sparks.removeFromParent();
    }
    _sparks.clear();
    _boltSparks.clear();
  }

  /// Removes all the enemies, spikes and shots.
  void _clearEnemies() {
    for (final shape in [..._enemies, ..._leaving, ..._shots, ..._enemyShots]) {
      shape.removeFromParent();
    }
    _enemies.clear();
    _leaving.clear();
    _spikes.clear();
    _fadingSpikes.clear();
    _shots.clear();
    _enemyShots.clear();
  }

  /// Returns [base] with [light] added to it at [amount] times its strength.
  ///
  /// The colours add up as lights do: channel by channel, up to full.
  static Color _addLight(Color base, Color light, double amount) => Color.from(
    alpha: base.a,
    red: math.min(1, base.r + amount * light.r),
    green: math.min(1, base.g + amount * light.g),
    blue: math.min(1, base.b + amount * light.b),
  );

  /// Removes [old], if any, and returns a new component that fills [quads]
  /// in [color] with [glow].
  ///
  /// The new component goes into [tubeGroup]. Returns null when [quads] is
  /// empty.
  PositionComponent? _replaceQuads(
    PositionComponent? old,
    VectorRasterizerPolygons quads,
    Color color, {
    VectorRasterizerGlow? glow,
  }) {
    old?.removeFromParent();
    if (quads.bounds.isEmpty) {
      return null;
    }
    gameRef.countPath();
    final component = gameRef.quadsComponent(quads, color, glow: glow);
    tubeGroup.add(component);
    return component;
  }

  /// Moves the ship [lanes] round the tube.
  void moveShipBy(double lanes) => ship.moveBy(lanes);

  /// The step round the tube that the ship is on.
  int get shipStep => ship.step;
}

/// A component under a [RunnerMode], which plays by its rules.
mixin InRunnerMode on Component {
  /// The mode that this component is under, or was under when it called
  /// [findRunner].
  RunnerMode get runner => _runner ??= findParent<RunnerMode>()!;
  RunnerMode? _runner;

  /// Finds the mode that this component is under.
  ///
  /// This way [runner] still returns that mode after the component has left
  /// it, as when the component finishes loading after it was removed.
  void findRunner() => _runner ??= findParent<RunnerMode>();
}

/// A group in the camera's backdrop or viewport, under or over the world,
/// whose children draw through the viewfinder's transform as if they were in
/// the world.
///
/// Being outside the world keeps them out of its post process, such as
/// `TubeGlow`. In the backdrop, a [priority] of 1 puts it over the stars. In
/// the viewport, one of -1 puts it under the texts.
class _AsInWorld({required super.priority})
    extends Component
    with HasGameRef<TubeHost> {
  @override
  void renderTree(Canvas canvas) {
    canvas
      ..save()
      ..transform2D(gameRef.camera.viewfinder.transform);
    super.renderTree(canvas);
    canvas.restore();
  }
}

/// A spike that fades out, as [LeavesTube.fadeOf] says: since `since` on the
/// mode's clock, gone `goneBehind` the ship's ring if that counts, or after
/// `fadeTime`.
typedef _FadingSpike = ({
  Spike spike,
  double? goneBehind,
  double since,
  double fadeTime,
});
