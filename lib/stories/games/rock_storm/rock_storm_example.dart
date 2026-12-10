import 'dart:math' as math;
import 'dart:ui';

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/particles.dart';
import 'package:flame_forge2d/flame_forge2d.dart' hide World;
import 'package:flame_vector_graphics/commons/example_game.dart';
import 'package:flame_vector_graphics/commons/forge2d.dart';
import 'package:flame_vector_graphics/commons/game_sounds.dart';
import 'package:flame_vector_graphics/commons/svg_renderers.dart';
import 'package:flame_vector_graphics/commons/vector_font.dart';
import 'package:flame_vector_graphics/commons/vector_text_component.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/components/castle_component.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/components/spark_renderer.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/components/storm_bodies.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/storm_level.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/storm_shapes.dart';
import 'package:flame_vector_rasterizer/flame_vector_rasterizer.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show KeyEventResult;

part 'rock_storm_snapshot.dart';

/// The game's sounds.
enum StormSound(
  final String file, {
  final int size = 3,

  /// The shortest time between two starts, if any: the short sounds that a
  /// pile of rocks starts in every frame would buzz.
  final Duration? gap,
}) {
  fire('fire', size: 7),
  explosion('explosion', size: 6),
  crash('crash'),
  bump('bump', gap: Duration(milliseconds: 60)),
  spike('spike', gap: Duration(milliseconds: 60)),
  wave('zoom');

  String get path => 'assets/audio/$file.wav';
}

/// Where a game is: waiting at READY, playing, or over.
enum StormState() {
  ready,
  playing,
  over,
}

abstract class RockStormExample({
  required super.status,
  math.Random? random,

  /// Which of the levels the first wave plays.
  final int firstLevel = 0,
  RockStormSnapshot? from,
}) extends Forge2DExampleGame
    with
        KeyboardEvents,
        DragCallbacks,
        MouseMoveCallbacks,
        PathComponents<Forge2DExampleWorld> {
  this : super(world: RockStormWorld());

  /// Creates the game for [renderer], using Flame's `PathComponent` for Flame
  /// SVG.
  ///
  /// Given [from], the game continues from it, with its first level.
  factory RockStormExample.of(
    SvgRenderer renderer,
    ValueNotifier<String> status, {
    math.Random? random,
    int firstLevel = 0,
    RockStormSnapshot? from,
  }) => renderer == SvgRenderer.flameSvg
      ? FlameRockStormExample(
          status: status,
          random: random,
          firstLevel: from?.firstLevel ?? firstLevel,
          from: from,
        )
      : RasterizerRockStormExample(
          status: status,
          renderer: renderer,
          random: random,
          firstLevel: from?.firstLevel ?? firstLevel,
          from: from,
        );

  static const description = '''
    A rock storm in vector lines, with Forge2D physics. A ship sits in the
    core of a castle, inside a turning ring of shield segments, as in
    Cinematronics' Star Castle (1980). The castle pulls the rocks of
    Atari's Asteroids (1979) toward it, and they orbit, bounce off each
    other, the arena's walls and its pinball bumpers, and wear the ring
    down, the big ones faster. A rock that reaches the core costs a life,
    and there are no extra lives.

    The ship aims at the mouse, and fires while a button or a finger is
    down. On a phone, a finger turns it as much as it goes round the
    castle. Left and Right, or A and D, turn it, and the space bar fires.
    Shots bounce off the walls and the bumpers twice, and each bounce
    multiplies the score of the rock they hit. A shot splits a rock in two
    smaller ones, until the smallest shatter. Only the rocks that the
    shots destroy score. When a wave's rocks are gone, the ring comes back
    whole and the next wave comes, from the next arena. After the last
    arena, the waves start again, faster and with more rocks. The Level
    knob shows the wave's arena, and starts a new game at the arena it
    picks. After Game Over, a new game starts at the wave reached.

    Everything in the game, text included, is a Flutter Path, drawn with
    the renderer that the Renderer knob picks, and with Flame's own
    PathComponent for Flame. The mesh renderer draws the lines' glow with
    them. The sparks are Flame particles, drawn as vector streaks.
  ''';

  final math.Random random = random ?? math.Random();

  /// The snapshot that the game continues from, if any.
  final RockStormSnapshot? _from = from;

  /// The lines' glow by default: 2.5 times as wide as the lines, at 0.75 of
  /// their alpha.
  static const defaultGlow = VectorRasterizerGlow.widths(2.5, strength: 0.75);

  /// The glow of the lines, where the renderer draws it, or null for none.
  ///
  /// Setting it also changes the glow of the lines already drawn.
  VectorRasterizerGlow? get lineGlow => _lineGlow;
  VectorRasterizerGlow? _lineGlow = defaultGlow;

  set lineGlow(VectorRasterizerGlow? value) {
    if (value == _lineGlow) {
      return;
    }
    _lineGlow = value;
    for (final component
        in descendants().whereType<RasterizerPathComponent>()) {
      if (_glowing[component] ?? false) {
        component.glow = value;
      }
    }
  }

  /// Marks the drawings whose lines glow with [lineGlow].
  static final _glowing = Expando<bool>();

  /// Whether the renderer draws the lines' glow, as the mesh renderer does.
  bool get rendererGlows => false;

  /// The Sound knob's value. The sounds load the first time it's turned on.
  bool get sound => _sound;
  bool _sound = false;

  set sound(bool value) {
    _sound = value;
    if (value && _sounds == null) {
      (_sounds = GameSounds(
        [for (final sound in StormSound.values) sound.path],
        sizes: {for (final sound in StormSound.values) sound.path: sound.size},
        gaps: {
          for (final sound in StormSound.values) sound.path: ?sound.gap,
        },
      )).load();
    }
  }

  GameSounds? _sounds;

  void play(StormSound sound) {
    if (_sound) {
      _sounds?.play(sound.path);
    }
  }

  /// Creates a component of the game's renderer that strokes [path], in
  /// meters about its origin, in [color], with the lines' glow if [glow] and
  /// the renderer draws it.
  ///
  /// The component's origin is the path's origin, so it turns about it. All
  /// the components of one path share its import.
  PathComponent drawing(
    Path path,
    Color color, {
    double width = StormShapes.stroke,
    bool glow = true,
  }) {
    final glows = glow && rendererGlows;
    final component = _drawingOf(
      path,
      _stroke(color, width),
      glow: glows ? lineGlow : null,
    );
    if (glows) {
      _glowing[component] = true;
    }
    return component;
  }

  /// How long a rock's collision flash lasts, in seconds, as Tube Runner's
  /// enemy flash does.
  static const flashTime = 2.0;

  /// How many times as wide as the lines a collision flash's glow is.
  static const _flashWidths = 4.0;

  /// The glow of a collision's flash.
  static const _flashGlow = VectorRasterizerGlow.widths(_flashWidths);

  /// Creates the flash of a drawing of [path] with lines [width] wide, in
  /// [color], with [cap] at the ends of open paths.
  ///
  /// The flash draws the line again over the drawing, with a glow: a halo
  /// round it, and a core that turns its middle nearly white. It's in [color]
  /// rather than tinted, as a tint would color the core too. Where the
  /// renderer doesn't draw glows, bands of lines stand in for the halo and
  /// the core, shaded as the mesh renderer shades them.
  FlashComponent flashFor(
    Path path,
    Color color, {
    double width = StormShapes.stroke,
    StrokeCap cap = StrokeCap.butt,
  }) {
    if (rendererGlows) {
      return FlashComponent(color, [
        FlashLine(
          _drawingOf(path, _stroke(color, width, cap: cap), glow: _flashGlow),
        ),
      ]);
    }
    return FlashComponent(color, [
      for (final band in _haloBands)
        FlashLine(
          _drawingOf(path, _stroke(color, 2 * band.radius * width, cap: cap)),
          halo: band.alpha,
        ),
      for (final band in _coreBands)
        FlashLine(
          _drawingOf(path, _stroke(color, 2 * band.radius * width, cap: cap)),
          hot: band.hot,
        ),
    ]);
  }

  /// The bands of lines that stand in for a flash's halo, from the widest:
  /// each band's half width in line widths, and the halo's alpha in the
  /// band's outer half step.
  static final _haloBands = [
    for (var radius = _flashWidths; radius > 0.5; radius -= 0.5)
      (radius: radius, alpha: _haloAlphaAt(radius - 0.25)),
  ];

  /// The bands of lines that stand in for a flash's core, from the widest:
  /// each band's half width in line widths, and how far its color moves
  /// toward white in the band's outer half step.
  static final _coreBands = [
    for (var radius = 0.5; radius > 0; radius -= 0.125)
      (radius: radius, hot: _smoothstep(0, 0.85, 1.125 - 2 * radius)),
  ];

  /// The mesh renderer's halo alpha at [distance] line widths from the
  /// line's middle, as `ra_mesh_glow.frag` shades it.
  static double _haloAlphaAt(double distance) {
    final glow = (_flashWidths - distance) / (_flashWidths - 0.5);
    final alpha = 0.6 * glow * glow;
    return alpha + (1 - alpha) * _smoothstep(0.8, 1, glow);
  }

  static double _smoothstep(double from, double to, double x) {
    final t = ((x - from) / (to - from)).clamp(0.0, 1.0);
    return t * t * (3 - 2 * t);
  }

  static Paint _stroke(
    Color color,
    double width, {
    StrokeCap cap = StrokeCap.butt,
  }) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..strokeJoin = StrokeJoin.round
    ..strokeCap = cap
    ..color = color;

  /// Creates a component of the game's renderer that draws [path] with
  /// [paint], about the path's origin.
  PathComponent _drawingOf(
    Path path,
    Paint paint, {
    VectorRasterizerGlow? glow,
  }) {
    final bounds = path.getBounds();
    return pathComponent(
      path,
      paint,
      anchor: Anchor(
        bounds.width == 0 ? 0 : -bounds.left / bounds.width,
        bounds.height == 0 ? 0 : -bounds.top / bounds.height,
      ),
      // At a device pixel ratio of up to 3, zoomed in by up to 1.5.
      maxSize: 4.5 * metersToPixels * math.max(bounds.width, bounds.height),
      glow: glow,
    );
  }

  @override
  void onRemove() {
    _sounds?.dispose();
    super.onRemove();
  }

  // Layout.

  /// The HUD's cap height, and the height of its band at the bottom, over the
  /// arena's lower edge, in logical pixels.
  static const hudCap = 12.0;
  static const hudBand =
      2 * StoryGame.hudMargin + (1 + VectorTextComponent.lineSpacing) * hudCap;

  /// The gap round the arena, in logical pixels.
  static const _gap = 8.0;

  /// The arena's shorter side, in meters: [arenaShort] on a large screen,
  /// and down to [minArenaShort] on a small one, so that the bodies stay at
  /// least [_minZoom] pixels a meter.
  static const arenaShort = 60.0;
  static const minArenaShort = 40.0;
  static const _minZoom = 9.0;

  /// The arena's largest width-to-height ratio, and height-to-width ratio.
  static const _maxAspect = 1.9;

  /// Half the arena's width and height, in meters.
  final halfArena = Vector2.all(arenaShort / 2);

  /// Whether a game of [width] by [height] is in landscape, where [square]
  /// applies.
  static bool landscape(double width, double height) => width >= height;

  /// Whether an arena in a [landscape] game is only as wide as it is high,
  /// in the game's middle.
  bool get square => _square;
  bool _square = false;

  set square(bool value) {
    if (value != _square) {
      _square = value;
      if (isLoaded) {
        _fit(size);
        if (_arenaHalf != halfArena || _arenaOutline != _outline) {
          _buildArena();
        }
      }
    }
  }

  /// Whether the arena is square: [square] in [landscape].
  bool get _squareArena => _square && landscape(size.x, size.y);

  /// The level's arena outline, for a [_squareArena] or not.
  List<Offset> get _outline => level.outline(square: _squareArena);

  /// Fits the arena in the whole game, under the HUD's band, at the zoom
  /// that fits it above the band.
  void _fit(Vector2 size) {
    final width = math.max(1.0, size.x - 2 * _gap);
    final above = math.max(1.0, size.y - hudBand - 2 * _gap);
    final short = math.min(width, above);
    metersToPixels =
        short / (short / _minZoom).clamp(minArenaShort, arenaShort);
    final x = width / 2 / metersToPixels;
    final y = math.max(1.0, size.y - 2 * _gap) / 2 / metersToPixels;
    halfArena.setValues(
      math.min(x, (_squareArena ? 1 : _maxAspect) * y),
      math.min(y, _maxAspect * x),
    );
    // The arena's middle is the world's origin, in the middle of the game.
    camera.viewfinder.position = Vector2.zero();
  }

  // Game state.

  StormState state = StormState.ready;
  int score = 0;
  int lives = startLives;
  static const startLives = 3;

  /// The wave being played, from 1, or 0 at READY.
  int wave = 0;

  /// How many levels the wave is past the first one, through all the loops
  /// round them: the first wave plays [firstLevel].
  int get _levelCount => firstLevel + math.max(0, wave - 1);

  /// The index in [levels] of the wave's level.
  int get levelIndex => _levelCount % levels.length;

  StormLevel get level => levels[levelIndex];

  /// Called with [levelIndex] each time a wave starts, so that a Level knob
  /// can show it.
  void Function(int levelIndex)? onLevel;

  /// How many times the waves went round all the levels.
  int get _loop => _levelCount ~/ levels.length;

  /// How much faster each loop round the levels is.
  double get _pace => 1 + 0.15 * _loop;

  /// The castle's pull on the rocks, in meters a second squared.
  double get pull => level.pull * _pace;

  final rocks = <RockComponent>{};
  final shards = <ShardComponent>[];
  final shots = <ShotComponent>[];

  /// The most shards at once: the oldest go first.
  static const maxShards = 600;

  /// The most shots at once.
  static const maxShots = 12;

  ArenaComponent? _arena;
  var _bumpers = <BumperComponent>[];
  StormLevel? _arenaLevel;
  List<Offset>? _arenaOutline;
  final _arenaHalf = Vector2.zero();
  late final RingComponent ring;
  late final CoreComponent core;

  /// The sparks, over the bodies.
  final _sparks = Component(priority: 10);

  // HUD.

  final _levelText = VectorTextComponent(
    capHeight: hudCap,
    line: 1,
    left: true,
  );
  final _waveText = VectorTextComponent(capHeight: hudCap, line: 0, left: true);
  final _livesText = VectorTextComponent(capHeight: hudCap, line: 1);
  final _scoreText = VectorTextComponent(capHeight: hudCap, line: 0);
  final _banner = VectorTextComponent(
    text: 'READY',
    capHeight: VectorTextComponent.maxCapHeight,
  );
  final _hint = VectorTextComponent(
    text: 'TAP OR PRESS A KEY',
    capHeight: hudCap,
    below: VectorTextComponent.maxCapHeight,
  );

  /// How long the banner shows, in seconds, or infinity until the player
  /// acts.
  double _bannerTime = double.infinity;

  @override
  Future<void> onLoad() async {
    await super.onLoad();
    if (isRemoved) {
      return;
    }
    _fit(size);
    // Before the ring and the arena, which are the wave's level's.
    if (_from case final from?) {
      _goOnFrom(from);
    }
    world.addAll([
      ring = RingComponent(level.ringSpin, from: _from?.ring),
      core = CoreComponent(),
      _sparks,
    ]);
    _buildArena();
    if (_from case final from?) {
      _addBodiesFrom(from);
    }
    camera.viewport.addAll([
      _levelText,
      _waveText,
      _livesText,
      _scoreText,
      if (_from == null || _from.banner != null) _banner,
      if (state != StormState.playing) _hint,
    ]);
    startStatus();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _fit(size);
    final cap = math.min(VectorTextComponent.maxCapHeight, size.y / 8);
    _banner.scale.setAll(cap / VectorFont.capHeight);
    if (isLoaded && (_arenaHalf != halfArena || _arenaOutline != _outline)) {
      _buildArena();
    }
  }

  /// Builds the arena and its bumpers for [level] at [halfArena], and moves
  /// the bodies in proportion if the arena's size changed.
  void _buildArena() {
    if (_arenaHalf.x > 0 && _arenaHalf != halfArena) {
      final sx = halfArena.x / _arenaHalf.x;
      final sy = halfArena.y / _arenaHalf.y;
      for (final body in <StormBody>[...rocks, ...shards, ...shots]) {
        if (body.isLoaded) {
          final p = body.body.position;
          body.body.setTransform(
            Vector2(p.x * sx, p.y * sy),
            body.body.rotation,
          );
        }
      }
    }
    _arenaHalf.setFrom(halfArena);
    final level = this.level;
    final outline = _outline;
    _arenaLevel = level;
    _arenaOutline = outline;
    _arena?.removeFromParent();
    for (final bumper in _bumpers) {
      bumper.removeFromParent();
    }
    Vector2 place(Offset unit) =>
        Vector2(unit.dx * halfArena.x, unit.dy * halfArena.y);
    world.add(
      _arena = ArenaComponent([
        for (final point in outline) place(point),
      ], level.color)..priority = -1,
    );
    world.addAll(
      _bumpers = [
        for (final point in level.bumpers)
          BumperComponent(place(point), const Color(0xFFF472B6)),
      ],
    );
  }

  /// Starts the first wave from READY, or a new game after Game Over, which
  /// starts at the wave that the last game reached, at that wave's pace, as
  /// Tube Shooter does.
  void _start() {
    if (state == StormState.playing ||
        !isLoaded ||
        !ring.isLoaded ||
        !core.isLoaded) {
      return;
    }
    if (state == StormState.over) {
      for (final body in <StormBody>[...rocks, ...shots]) {
        body
          ..dead = true
          ..removeFromParent();
      }
      rocks.clear();
      shots.clear();
      score = 0;
      lives = startLives;
      // The next wave is the one that the last game reached.
      wave--;
      _shield = 0;
      _waveDelay = null;
      core
        ..shipShown = true
        ..coreOpacity = 1;
    }
    state = StormState.playing;
    _hint.removeFromParent();
    _nextWave();
  }

  /// Seconds left until the next wave, after a wave is cleared.
  double? _waveDelay;

  /// Starts the next wave: the next level's arena if it changed, without the
  /// shots still flying, the ring whole again, and the wave's rocks.
  void _nextWave() {
    wave++;
    if (level != _arenaLevel) {
      for (final shot in shots) {
        shot
          ..dead = true
          ..removeFromParent();
      }
      shots.clear();
      _buildArena();
    }
    ring
      ..restore()
      ..spinSpeed = level.ringSpin * _pace;
    _spawnRocks(level.rocks + 2 * _loop);
    _showBanner('WAVE $wave', 2);
    play(StormSound.wave);
    onLevel?.call(levelIndex);
  }

  void _showBanner(String text, double time) {
    _banner.text = text;
    _bannerTime = time;
    if (_banner.parent == null) {
      camera.viewport.add(_banner);
    }
  }

  /// Spawns [count] large rocks round the arena, orbiting the castle.
  void _spawnRocks(int count) {
    final orbit = random.nextBool() ? 1.0 : -1.0;
    for (var i = 0; i < count; i++) {
      final angle =
          2 * math.pi * (i + 0.3 * (random.nextDouble() - 0.5)) / count;
      final direction = Vector2(math.cos(angle), math.sin(angle));
      final distance = math.max(
        StormShapes.ringRadius + 2 * RockSize.large.radius,
        0.75 * _edgeDistance(direction) - RockSize.large.radius,
      );
      final speed = math.sqrt(pull * distance) * 0.8 * _pace;
      addRock(
        RockSize.large,
        direction * distance,
        (Vector2(-direction.y, direction.x)..scale(orbit * speed)) -
            direction * 1.0,
      );
    }
  }

  /// The distance from the arena's middle to its walls along [direction].
  double _edgeDistance(Vector2 direction) {
    final points = [
      for (final p in _outline) Vector2(p.dx * halfArena.x, p.dy * halfArena.y),
    ];
    var least = double.infinity;
    for (var i = 0; i < points.length; i++) {
      final a = points[i];
      final edge = points[(i + 1) % points.length] - a;
      final cross = direction.cross(edge);
      if (cross.abs() < 1e-9) {
        continue;
      }
      // Where the ray from the origin meets the edge's line.
      final t = a.cross(edge) / cross;
      final u = a.cross(direction) / cross;
      if (t > 0 && u >= 0 && u <= 1) {
        least = math.min(least, t);
      }
    }
    return least.isFinite ? least : arenaShort / 2;
  }

  void addRock(RockSize size, Vector2 start, Vector2 velocity) {
    final rock = RockComponent(
      size: size,
      variant: random.nextInt(StormShapes.rockVariants),
      start: start,
      velocity: velocity,
      spin: 2 * (random.nextDouble() - 0.5),
    );
    rocks.add(rock);
    world.add(rock);
  }

  void _addScore(int points) {
    if (state != StormState.playing) {
      return;
    }
    score += points;
  }

  /// How fast the two halves of a split rock fly apart, in meters a second.
  static const _splitSpeed = 4.0;

  /// Destroys [rock], splitting it in two smaller rocks if [split], unless
  /// it's the smallest. [push] is the velocity of the shot that hit it, if
  /// any, which scores it times [multiplier].
  void destroyRock(
    RockComponent rock, {
    Vector2? push,
    int multiplier = 1,
    bool split = true,
  }) {
    if (rock.dead || !rock.isLoaded) {
      return;
    }
    rock.dead = true;
    rocks.remove(rock);
    final at = rock.body.position.clone();
    final velocity = rock.body.linearVelocity.clone();
    if (push != null) {
      _addScore(rock.size.score * multiplier);
    }
    if (rock.size.next case final next? when split) {
      final along = push == null || push.isZero()
          ? (Vector2(1, 0)..rotate(2 * math.pi * random.nextDouble()))
          : push.normalized();
      final across = Vector2(-along.y, along.x);
      for (final side in const [-1.0, 1.0]) {
        addRock(
          next,
          at + across * (side * 0.9 * next.radius),
          velocity + across * (side * _splitSpeed) + along * 1.5,
        );
      }
    }
    shatter(
      rock.shape,
      at: at,
      angle: rock.body.angle,
      velocity: velocity,
      spin: rock.body.angularVelocity,
      color: rock.color,
    );
    sparks(at, rock.color, count: 50 - 12 * rock.size.index);
    rock.removeFromParent();
    play(StormSound.explosion);
  }

  /// Breaks [outline], at [at] and [angle], moving at [velocity] and turning
  /// at [spin], into its edges, which fly apart at about [speed] meters a
  /// second.
  void shatter(
    Outline outline, {
    required Vector2 at,
    required double angle,
    required Color color,
    Vector2? velocity,
    double spin = 0,
    double speed = 7,
  }) {
    for (final edge in outline.edges) {
      final offset = edge.middle.clone()..rotate(angle);
      final away = offset.isZero()
          ? (Vector2(1, 0)..rotate(2 * math.pi * random.nextDouble()))
          : offset.normalized();
      final shard = ShardComponent(
        edge: edge,
        start: at + offset,
        startAngle: angle,
        velocity:
            (velocity ?? Vector2.zero()) +
            Vector2(-spin * offset.y, spin * offset.x) +
            away * (speed * (0.5 + random.nextDouble())),
        spin: spin + 8 * (random.nextDouble() - 0.5),
        color: color,
        life: 2 + 1.5 * random.nextDouble(),
      );
      shards.add(shard);
      world.add(shard);
    }
    while (shards.length > maxShards) {
      shards.removeAt(0).removeFromParent();
    }
  }

  /// The emitters of each color, made once.
  final _emitters = <String, ParticleEmitter>{};
  static final _shrink = ParticleCurve(1, 0.2);

  /// Bursts [count] sparks out of [at], white turning to [color].
  void sparks(Vector2 at, Color color, {int count = 30, double speed = 26}) {
    final emitter = _emitters['${color.toARGB32()} $count'] ??= ParticleEmitter(
      maxParticles: count,
      bursts: [EmitterBurst(0, count)],
      lifespan: (0.25, 0.75),
      speed: (0.3 * speed, speed),
      drag: 2.5,
      size: (0.8, 2.2),
      rotateToVelocity: true,
      scaleOverLife: _shrink,
      colorOverLife: ColorRamp([
        const Color(0xFFFFFFFF),
        color,
        color.withValues(alpha: 0),
      ]),
    );
    _sparks.add(
      ParticleEmitterComponent(
        position: at,
        emitter: emitter,
        renderer: SparkRenderer(),
        random: random,
      ),
    );
  }

  /// Seconds left of the core's blinking after a hit, while rocks can't
  /// cost another life.
  double _shield = 0;
  static const _shieldTime = 1.5;

  /// How hard a hit on the core throws the rocks away, in meters a second at
  /// the core, and less farther out.
  static const _shockSpeed = 30.0;

  /// A rock reached the core: it costs a life, unless the core blinks, and
  /// throws every rock away.
  void hitCore(RockComponent rock) {
    if (state != StormState.playing || rock.dead) {
      return;
    }
    // Its halves would hit the core at once.
    destroyRock(rock, split: false);
    if (_shield > 0) {
      return;
    }
    lives--;
    _shield = _shieldTime;
    play(StormSound.crash);
    shatter(
      StormShapes.ship,
      at: Vector2.zero(),
      angle: _shipAngle,
      color: CoreComponent.color,
      speed: 10,
    );
    core.shipShown = false;
    sparks(Vector2.zero(), CoreComponent.flameColor, count: 80, speed: 40);
    for (final other in rocks) {
      if (!other.isLoaded) {
        continue;
      }
      final away = other.body.position.clone();
      final distance = math.max(1.0, away.length);
      away.scale(
        other.body.mass *
            _shockSpeed *
            StormShapes.ringRadius /
            distance /
            math.max(distance, StormShapes.ringRadius),
      );
      other.body.applyLinearImpulse(away);
    }
    if (lives <= 0) {
      state = StormState.over;
      core
        ..shipShown = false
        ..firing = false;
      _showBanner('GAME OVER', double.infinity);
      _hint.text = 'TAP OR PRESS A KEY';
      camera.viewport.add(_hint);
    }
  }

  /// A rock hit a bumper: the bumper kicks it away.
  void bump(RockComponent rock, BumperComponent bumper) {
    if (!rock.isLoaded) {
      return;
    }
    final away = rock.body.position - bumper.place;
    if (away.isZero()) {
      return;
    }
    away
      ..normalize()
      ..scale(rock.body.mass * BumperComponent.kick);
    rock.body.applyLinearImpulse(away);
    bumper.flash();
    play(StormSound.bump);
  }

  // Aiming and firing.

  double _shipAngle = -math.pi / 2;
  double? _aimAngle;

  /// How fast the ship turns to its aim, and with the keys, in radians a
  /// second.
  static const _aimTurn = 14.0;
  static const _keyTurn = 8.0;

  /// Whether a finger turns the ship as much as it sweeps round the castle,
  /// as on Android and iOS, instead of aiming the ship at it.
  ///
  /// The ship keeps its angle to the finger, so that it doesn't jump when
  /// the finger goes down, and a sweep all round turns it back to where it
  /// was. It follows where the finger is, not the way that it goes, so that
  /// it doesn't jump when the finger turns back either.
  static bool get turnsBySweep => switch (defaultTargetPlatform) {
    TargetPlatform.android || TargetPlatform.iOS => true,
    _ => false,
  };

  /// How close to the castle a finger that [turnsBySweep] stops turning the
  /// ship, in logical pixels.
  ///
  /// That close, small moves swing the finger's angle round the castle too
  /// much.
  static const sweepHole = 40.0;

  /// The angle of each finger round the castle when it last moved outside
  /// [sweepHole].
  final _sweeps = <int, double>{};

  /// The seconds between shots.
  static const _firePeriod = 0.15;
  double _fireWait = 0;

  void _aimAt(Vector2 canvasPosition) {
    final at = camera.globalToLocal(canvasPosition);
    if (at.length2 > 0.01) {
      _aimAngle = math.atan2(at.y, at.x);
    }
  }

  /// Turns the ship right away as much as finger [pointer], now at
  /// [canvasPosition], swept round the castle since it last moved.
  void _turnBySweep(int pointer, Vector2 canvasPosition) {
    final at = canvasPosition - camera.localToGlobal(Vector2.zero());
    if (at.length < sweepHole) {
      _sweeps.remove(pointer);
      return;
    }
    final angle = math.atan2(at.y, at.x);
    if (_sweeps[pointer] case final last?) {
      _aimAngle = null;
      _shipAngle += (angle - last + math.pi) % (2 * math.pi) - math.pi;
    }
    _sweeps[pointer] = angle;
  }

  bool get isFiring =>
      _firePointers.isNotEmpty || _heldKeys.contains(PhysicalKeyboardKey.space);

  void _turnShip(double dt) {
    final keys = _keyDirection;
    if (keys != 0) {
      _aimAngle = null;
      _shipAngle += keys * _keyTurn * dt;
    } else if (_aimAngle case final aim?) {
      final turn = (aim - _shipAngle + math.pi) % (2 * math.pi) - math.pi;
      final step = _aimTurn * dt;
      _shipAngle += turn.abs() <= step ? turn : turn.sign * step;
    }
    core.ship.angle = _shipAngle;
  }

  void _fire(double dt) {
    _fireWait -= dt;
    final firing =
        state == StormState.playing && isFiring && _shield < _shieldTime / 2;
    core.firing = firing;
    if (!firing || _fireWait > 0) {
      return;
    }
    if (shots.length >= maxShots) {
      return;
    }
    _fireWait = _firePeriod;
    final direction = Vector2(math.cos(_shipAngle), math.sin(_shipAngle));
    final shot = ShotComponent(
      direction * 2.4,
      direction * ShotComponent.speed,
    );
    shots.add(shot);
    world.add(shot);
    play(StormSound.fire);
  }

  @override
  void update(double dt) {
    _sounds?.nextFrame();
    final worldDt = dt * world.timeScale;
    if (isLoaded) {
      // Box2D adds up the forces until its next step, and a world that stands
      // still takes none, so pulling then would fling the rocks on resuming.
      if (worldDt > 0) {
        _pull();
      }
      _turnShip(worldDt);
      _fire(worldDt);
      _updateWave(worldDt);
    }
    super.update(dt);
    // Every frame, so that no list keeps a body that Box2D destroyed.
    shards.removeWhere((shard) => shard.over || shard.isRemoved);
    shots.removeWhere((shot) => shot.dead || shot.isRemoved);
    _levelText.text = level.name;
    _waveText.text = 'WAVE ${math.max(1, wave)}';
    _livesText.text = 'LIVES $lives';
    _scoreText.text = 'SCORE $score';
  }

  /// Pulls every rock toward the castle.
  ///
  /// A rock that got out of the arena, as a fast one can through a corner,
  /// is destroyed, or the wave could never end.
  void _pull() {
    final pull = this.pull;
    final reach = halfArena + Vector2.all(2 * RockSize.large.radius);
    List<RockComponent>? escaped;
    for (final rock in rocks) {
      if (!rock.isLoaded) {
        continue;
      }
      final body = rock.body;
      final position = body.position;
      if (position.x.abs() > reach.x || position.y.abs() > reach.y) {
        (escaped ??= []).add(rock);
        continue;
      }
      final toward = -position;
      final distance = toward.length;
      if (distance > 0.5) {
        body.applyForce(toward..scale(pull * body.mass / distance));
      }
    }
    for (final rock in escaped ?? const <RockComponent>[]) {
      destroyRock(rock, split: false);
    }
  }

  void _updateWave(double dt) {
    if (_bannerTime.isFinite) {
      _bannerTime -= dt;
      if (_bannerTime <= 0) {
        _bannerTime = double.infinity;
        _banner.removeFromParent();
      }
    }
    if (_shield > 0) {
      _shield -= dt;
      core.coreOpacity = _shield > 0 && (_shield * 8).floor().isOdd ? 0.2 : 1;
      // The ship comes back halfway through, unless the game is over.
      if (_shield < _shieldTime / 2 && state == StormState.playing) {
        core.shipShown = true;
      }
    }
    if (state != StormState.playing) {
      return;
    }
    if (rocks.isEmpty) {
      final delay = (_waveDelay ?? 1.5) - dt;
      if (delay <= 0) {
        _waveDelay = null;
        _nextWave();
      } else {
        _waveDelay = delay;
      }
    }
  }

  @override
  Iterable<String> get exampleStats => [
    '${rocks.length} rocks',
    '${shards.length} shards',
    '${world.bodies.length} bodies',
  ];

  // Input.

  /// The keys held down, by their places on the keyboard.
  final _heldKeys = <PhysicalKeyboardKey>{};

  static final _leftKeys = {
    PhysicalKeyboardKey.arrowLeft,
    PhysicalKeyboardKey.keyA,
  };
  static final _rightKeys = {
    PhysicalKeyboardKey.arrowRight,
    PhysicalKeyboardKey.keyD,
  };

  /// The modifier keys, which don't start a game.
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

  int get _keyDirection =>
      (_heldKeys.any(_rightKeys.contains) ? 1 : 0) -
      (_heldKeys.any(_leftKeys.contains) ? 1 : 0);

  /// The pointers that went down while the game waited, which start it when
  /// they go up.
  final _waitPointers = <int>{};

  /// The pointers that fire while they're down.
  final _firePointers = <int>{};

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    final key = event.physicalKey;
    if (state != StormState.playing &&
        event is KeyDownEvent &&
        !_modifierKeys.contains(key)) {
      _start();
      return KeyEventResult.handled;
    }
    if (key != PhysicalKeyboardKey.space &&
        !_leftKeys.contains(key) &&
        !_rightKeys.contains(key)) {
      return KeyEventResult.ignored;
    }
    if (event is KeyDownEvent) {
      _heldKeys.add(key);
    } else if (event is KeyUpEvent) {
      _heldKeys.remove(key);
    }
    return KeyEventResult.handled;
  }

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    if (turnsBySweep) {
      _turnBySweep(event.pointerId, event.canvasPosition);
    }
    if (state == StormState.playing) {
      _firePointers.add(event.pointerId);
      if (!turnsBySweep) {
        _aimAt(event.canvasPosition);
      }
    } else {
      _waitPointers.add(event.pointerId);
    }
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    super.onDragUpdate(event);
    // Where the finger is now: Flame's end position adds the move a second
    // time.
    if (turnsBySweep) {
      _turnBySweep(event.pointerId, event.canvasStartPosition);
    } else {
      _aimAt(event.canvasStartPosition);
    }
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    _sweeps.remove(event.pointerId);
    _firePointers.remove(event.pointerId);
    if (_waitPointers.remove(event.pointerId)) {
      _start();
    }
  }

  @override
  void onDragCancel(DragCancelEvent event) {
    super.onDragCancel(event);
    _sweeps.remove(event.pointerId);
    _firePointers.remove(event.pointerId);
    _waitPointers.remove(event.pointerId);
  }

  @override
  void onMouseMove(MouseMoveEvent event) {
    super.onMouseMove(event);
    _aimAt(event.canvasPosition);
  }
}

/// Rock Storm's world, with no gravity: the castle pulls the rocks instead.
///
/// After each physics step, it hands the contacts to the game.
class RockStormWorld()
    extends Forge2DExampleWorld
    with HasGameRef<RockStormExample> {
  this {
    gravity = Vector2.zero();
  }

  @override
  void update(double dt) {
    super.update(dt);
    final events = physicsWorld.contactEvents;
    for (final event in events.begin) {
      _begin(event.shapeA, event.shapeB);
    }
    for (final hit in events.hit) {
      _hit(hit.shapeA, hit.shapeB, hit.approachSpeed);
    }
  }

  static StormBody? _of(Shape shape) =>
      shape.isValid ? shape.body.userData as StormBody? : null;

  void _begin(Shape shapeA, Shape shapeB) {
    final a = _of(shapeA);
    final b = _of(shapeB);
    if (a == null || b == null) {
      return;
    }
    _flash(a, shapeA, b, shapeB);
    if (!_contact(a, b)) {
      _contact(b, a);
    }
  }

  /// Flashes a rock and what it hit, except for the shots that destroy it
  /// and the shards of destroyed things.
  void _flash(StormBody a, Shape shapeA, StormBody b, Shape shapeB) {
    if ((a is! RockComponent && b is! RockComponent) ||
        a is ShotComponent ||
        b is ShotComponent ||
        a is ShardComponent ||
        b is ShardComponent) {
      return;
    }
    a.glowFlash(shapeA);
    b.glowFlash(shapeB);
  }

  /// Handles a contact that begins between [first] and [second], and returns
  /// whether it was one that the game handles in this order.
  bool _contact(StormBody first, StormBody second) {
    switch (first) {
      case final ShotComponent shot when second is RockComponent:
        if (!shot.dead && !second.dead) {
          shot.dead = true;
          final push = shot.body.linearVelocity.clone();
          shot.removeFromParent();
          gameRef.destroyRock(
            second,
            push: push,
            multiplier: 1 << shot.bounces,
          );
        }
        return true;
      case final ShotComponent shot
          when second is ArenaComponent || second is BumperComponent:
        if (second is BumperComponent) {
          second.flash();
        }
        if (!shot.dead && ++shot.bounces > ShotComponent.maxBounces) {
          shot.dead = true;
          shot.removeFromParent();
        }
        return true;
      case final RockComponent rock when second is BumperComponent:
        gameRef.bump(rock, second);
        return true;
      case final RockComponent rock when second is CoreComponent:
        gameRef.hitCore(rock);
        return true;
    }
    return false;
  }

  void _hit(Shape shapeA, Shape shapeB, double speed) {
    final a = _of(shapeA);
    final b = _of(shapeB);
    if (a is RingComponent && b is RockComponent) {
      _ringHit(a, shapeA, b, speed);
    } else if (b is RingComponent && a is RockComponent) {
      _ringHit(b, shapeB, a, speed);
    } else if ((a is ArenaComponent && b is RockComponent ||
            b is ArenaComponent && a is RockComponent) &&
        speed >= ArenaComponent.soundingHit) {
      gameRef.play(StormSound.bump);
    }
  }

  /// [rock] hit the [ring]'s segment [shape] at [speed]. A fast hit kicks the
  /// rock back out, as a pinball's slingshot does.
  void _ringHit(
    RingComponent ring,
    Shape shape,
    RockComponent rock,
    double speed,
  ) {
    if (speed >= RingComponent.kickHit && rock.isLoaded && !rock.dead) {
      final out = rock.body.position.normalized()
        ..scale(rock.body.mass * RingComponent.kick);
      rock.body.applyLinearImpulse(out);
    }
    final angle = ring.angleOf(shape);
    switch (ring.hit(shape, speed, rock.size.damage)) {
      case RingHit.none:
        break;
      case RingHit.damaged:
        gameRef.play(StormSound.spike);
      case RingHit.destroyed:
        final place = Vector2(StormShapes.ringRadius, 0)..rotate(angle);
        gameRef
          ..shatter(
            StormShapes.segment,
            at: Vector2.zero(),
            angle: angle,
            color: RingComponent.colors.first,
            spin: ring.body.angularVelocity,
            speed: 4,
          )
          ..sparks(place, RingComponent.colors.first, count: 24)
          ..play(StormSound.bump);
    }
  }
}

class RasterizerRockStormExample({
  required super.status,
  @override required final SvgRenderer renderer,
  super.random,
  super.firstLevel,
  super.from,
}) extends RockStormExample
    with
        HasVectorRasterizer,
        ExampleRasterizer,
        RasterizerPathComponents<Forge2DExampleWorld> {
  this {
    VectorRasterizer.forceCanvas = forceCanvas;
  }

  @override
  bool get rendererGlows => renderer == SvgRenderer.rasterizer;
}

class FlameRockStormExample({
  required super.status,
  super.random,
  super.firstLevel,
  super.from,
}) extends RockStormExample with FlamePathComponents<Forge2DExampleWorld> {
  @override
  String get rendererText => 'Flame';

  /// None: Flame's PathComponents keep no numbers to show.
  @override
  Iterable<String> get rendererStats => const [];
}
