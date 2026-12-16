import 'package:flame_vector_graphics/commons/commons.dart';
import 'package:flame_vector_graphics/commons/example_use_case.dart';
import 'package:flame_vector_graphics/commons/game_music.dart';
import 'package:flame_vector_graphics/commons/game_story.dart';
import 'package:flame_vector_graphics/commons/material.dart';
import 'package:flame_vector_graphics/commons/renderer_knob.dart';
import 'package:flame_vector_graphics/commons/svg_renderers.dart';
import 'package:flame_vector_graphics/stories/games/revolute_pinball/revolute_pinball_example.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/rock_storm_example.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/storm_level.dart'
    as storm;
import 'package:flame_vector_graphics/stories/games/svg_shooter/svg_shooter_example.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/tube_runner_example.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/level.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/shooter_mode.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube_host.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube_shooter_example.dart';
import 'package:flame_vector_rasterizer/flame_vector_rasterizer.dart'
    show VectorRasterizerGlow;
import 'package:widgetbook/widgetbook.dart';

WidgetbookComponent gamesStories() {
  return WidgetbookComponent(
    name: 'Games',
    useCases: [
      ExampleUseCase(
        name: 'Svg Shooter',
        builder: (context) {
          final renderer = rendererKnob(context);
          return SvgShooterStory(
            renderer: renderer,
            zoom: zoomKnob(context),
            speed: speedKnob(context),
            cache: cacheKnobs(context, shown: renderer == SvgRenderer.flameSvg),
          );
        },
        codeLink: baseLink('games/svg_shooter'),
        info: SvgShooterExample.description,
      ),
      ExampleUseCase(
        name: 'Tube Shooter',
        builder: (context) {
          // With Flame SVG, Flame's own components draw its paths.
          final renderer = rendererKnob(context, svgs: false);
          final firstLevel = context.knobs.object.dropdown(
            label: _levelLabel,
            options: [for (var i = 0; i < levels.length; i++) i],
            initialOption: 0,
            labelBuilder: _levelName,
          );
          final glow = context.knobs.boolean(label: 'Glow');
          final sound = context.knobs.boolean(
            label: 'Sound',
            initialValue: true,
          );
          return TubeShooterStory(
            renderer: renderer,
            firstLevel: firstLevel,
            onLevel: (level) {
              if (context.mounted) {
                WidgetbookState.of(context).updateQueryField(
                  group: 'knobs',
                  field: _levelLabel,
                  value: _levelName(level),
                );
              }
            },
            // Off: the game uses the default stars.
            // stars: starsKnob(context),
            glow: glow,
            sound: sound,
            music: _musicKnob(context, shown: sound),
            zoom: zoomKnob(context),
            speed: speedKnob(context),
            // Off: the game uses the default flight speed.
            // flightSpeed: flightSpeedKnob(context),
          );
        },
        codeLink: baseLink('games/tube_shooter'),
        info: TubeShooterExample.description,
      ),
      ExampleUseCase(
        name: 'Tube Runner',
        builder: (context) {
          // With Flame SVG, Flame's own components draw its paths.
          final renderer = rendererKnob(context, svgs: false);
          final tube = context.knobs.object.dropdown(
            label: 'Tube',
            options: TubeRunnerExample.tubes,
            initialOption: Tubes.hexagon,
            labelBuilder: (tube) => tube.name,
          );
          final sound = context.knobs.boolean(
            label: 'Sound',
            initialValue: true,
          );
          return TubeRunnerStory(
            renderer: renderer,
            tube: tube,
            onTube: (tube) {
              if (context.mounted) {
                WidgetbookState.of(context).updateQueryField(
                  group: 'knobs',
                  field: 'Tube',
                  value: tube.name,
                );
              }
            },
            // Off: the game uses the default stars.
            // stars: starsKnob(context),
            sound: sound,
            music: _musicKnob(context, shown: sound),
            flightSpeed: flightSpeedKnob(context),
            zoom: zoomKnob(context),
            speed: speedKnob(context),
          );
        },
        codeLink: baseLink('games/tube_runner'),
        info: TubeRunnerExample.description,
      ),
      ExampleUseCase(
        name: 'Revolute Pinball',
        builder: (context) {
          final renderer = rendererKnob(context);
          return RevolutePinballStory(
            renderer: renderer,
            pieces: context.knobs.boolean(label: 'Pieces'),
            drops: context.knobs.object.dropdown(
              label: 'Drops',
              options: PinballDrops.values,
              initialOption: PinballDrops.mixed,
              labelBuilder: (drops) => drops.label,
            ),
            sound: context.knobs.boolean(label: 'Sound', initialValue: true),
            zoom: zoomKnob(context),
            speed: speedKnob(context),
            cache: cacheKnobs(context, shown: renderer == SvgRenderer.flameSvg),
          );
        },
        codeLink: baseLink('games/revolute_pinball'),
        info: RevolutePinballExample.description,
      ),
      ExampleUseCase(
        name: 'Rock Storm',
        builder: (context) {
          // With Flame SVG, Flame's own components draw its paths.
          final renderer = rendererKnob(context, svgs: false);
          // Only the mesh renderer draws the glow.
          final glows = renderer == SvgRenderer.rasterizer;
          return RockStormStory(
            renderer: renderer,
            firstLevel: context.knobs.object.dropdown(
              label: _levelLabel,
              options: [for (var i = 0; i < storm.levels.length; i++) i],
              initialOption: 0,
              labelBuilder: _stormLevelName,
            ),
            onLevel: (level) {
              if (context.mounted) {
                WidgetbookState.of(context).updateQueryField(
                  group: 'knobs',
                  field: _levelLabel,
                  value: _stormLevelName(level),
                );
              }
            },
            zoom: zoomKnob(context),
            speed: speedKnob(context),
            glow: glows && context.knobs.boolean(label: 'Glow'),
            // Off: the game uses the default glow width and strength.
            // glowWidth: glows
            //     ? sliderKnob(
            //         context,
            //         label: 'Glow width',
            //         initialValue: 2.5,
            //         min: 0,
            //         max: 8,
            //       )
            //     : 2.5,
            // glowStrength: glows
            //     ? sliderKnob(
            //         context,
            //         label: 'Glow strength',
            //         initialValue: 0.75,
            //         min: 0,
            //         max: 1,
            //       )
            //     : 0.75,
          );
        },
        codeLink: baseLink('games/rock_storm'),
        info: RockStormExample.description,
      ),
    ],
  );
}

/// The Svg Shooter game for [renderer], above a status bar.
///
/// A new renderer or flame_svg [cache] creates a new game that continues with
/// the same score, spaceship, enemies and missiles, where they were. A new
/// [zoom] or [speed] changes the running game.
class const SvgShooterStory({
  required final SvgRenderer renderer,

  /// The camera's zoom.
  final double zoom = 1,

  /// The game's speed, from 0 (standing still) to 2.
  final double speed = 1,

  /// flame_svg's cache settings, for Flame SVG.
  final SvgCache cache = defaultSvgCache,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GameStory<SvgShooterExample, SvgShooterSnapshot>(
      renderer: renderer,
      cache: cache,
      create: (status, from) =>
          SvgShooterExample.of(renderer, status, cache: cache, from: from),
      snapshot: (game) => game.snapshot,
      zoom: zoom,
      speed: speed,
    );
  }
}

/// The Level knob's label, which also names its field in the URL.
const _levelLabel = 'Level';

/// Returns the Music knob, which shows only while [shown] is true: the
/// examples set it while the Sound knob is on.
///
/// While it's hidden, it keeps its value, which the examples ignore.
bool _musicKnob(BuildContext context, {required bool shown}) =>
    shown && context.knobs.boolean(label: 'Music', initialValue: true);

/// Returns the Level knob's entry for the level at [index] in [levels]: the
/// name of its tube, which no other level's tube has.
String _levelName(int index) => levels[index].tube.name;

/// Returns Rock Storm's Level knob entry for the level at [index] in its
/// levels: the level's name.
String _stormLevelName(int index) => storm.levels[index].name;

/// The Tube Shooter game for [renderer], above a status bar.
///
/// A new renderer creates a new game that continues with the same round,
/// ship, enemies and shots, where they were. A new [firstLevel] creates a new
/// game at that level, unless it's the round's current level, which the game
/// reports to [onLevel]. The other knobs change the running game.
class const TubeShooterStory({
  required final SvgRenderer renderer,

  /// The level that a new game starts at.
  final int firstLevel = 0,

  /// Called with the round's level each time it changes, so that the Level
  /// knob can show it.
  final void Function(int level)? onLevel,

  /// How many stars there are: see [TubeHost.starCount].
  final int stars = TubeHost.defaultStarCount,

  /// Whether the lines glow: see [TubeShooterExample.glow].
  final bool glow = false,

  /// Whether the ship keeps flying down a run after a round's drop: see
  /// [TubeShooterExample.runs].
  final bool runs = true,

  /// Whether the game plays its sounds.
  final bool sound = true,

  /// Whether the runs play the music, while [sound] is on.
  final bool music = true,

  /// The camera's zoom.
  final double zoom = 1,

  /// The game's speed, from 0 (standing still) to 2.
  final double speed = 1,

  /// How fast Tube Runner's ship flies at first: see
  /// [TubeHost.flightSpeed].
  final double flightSpeed = TubeHost.defaultFlightSpeed,

  /// How many lines tall the status bar is.
  final int statusLines = 2,
  super.key,
}) extends StatefulWidget {
  @override
  State<TubeShooterStory> createState() => _TubeShooterStoryState();
}

class _TubeShooterStoryState() extends State<TubeShooterStory> {
  /// The key of the game's story: a new value replaces the game with a new
  /// one.
  int _game = 0;

  /// The round's level, as the game last reported it.
  late int _level = widget.firstLevel;

  /// The runs' music, which plays on across the renderers' games.
  late final _music = GameMusic(TubeHost.musicPath)
    ..enabled = widget.sound && widget.music;

  @override
  void didUpdateWidget(TubeShooterStory oldWidget) {
    super.didUpdateWidget(oldWidget);
    _music.enabled = widget.sound && widget.music;
    if (widget.firstLevel != _level) {
      _game++;
      _level = widget.firstLevel;
    }
  }

  @override
  void dispose() {
    _music.dispose();
    super.dispose();
  }

  void _onLevel(int level) {
    if (level != _level) {
      _level = level;
      widget.onLevel?.call(level);
    }
  }

  @override
  Widget build(BuildContext context) {
    return GameStory<TubeShooterExample, TubeShooterSnapshot>(
      key: ValueKey(_game),
      renderer: widget.renderer,
      create: (status, from) =>
          TubeShooterExample.of(
              widget.renderer,
              status,
              firstLevel: widget.firstLevel,
              from: from,
            )
            ..starCount = widget.stars
            ..glow = widget.glow
            ..runs = widget.runs
            ..sound = widget.sound
            ..music = _music
            ..flightSpeed = widget.flightSpeed
            ..onLevel = _onLevel,
      snapshot: (game) => game.snapshot,
      update: (game) => game
        ..starCount = widget.stars
        ..glow = widget.glow
        ..runs = widget.runs
        ..sound = widget.sound
        ..flightSpeed = widget.flightSpeed,
      zoom: widget.zoom,
      speed: widget.speed,
      statusLines: widget.statusLines,
    );
  }
}

class const RevolutePinballStory({
  required final SvgRenderer renderer,
  required final bool pieces,
  required final bool sound,
  final PinballDrops drops = PinballDrops.mixed,
  final bool square = false,
  final double zoom = 1,
  final double speed = 1,
  final SvgCache cache = defaultSvgCache,
  final int statusLines = 2,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return GameStory<RevolutePinballExample, RevolutePinballSnapshot>(
      renderer: renderer,
      cache: cache,
      create: (status, from) =>
          RevolutePinballExample.of(
              renderer,
              status,
              pieces: pieces,
              cache: cache,
              from: from,
            )
            ..drops = drops
            ..square = square
            ..sound = sound,
      snapshot: (game) => game.snapshot,
      update: (game) => game
        ..pieces = pieces
        ..drops = drops
        ..square = square
        ..sound = sound,
      zoom: zoom,
      speed: speed,
      statusLines: statusLines,
    );
  }
}

/// The Tube Runner game for [renderer], above a status bar.
///
/// A new renderer creates a new game that continues with the same ship,
/// enemies, spikes and shots, where they were. The other knobs change the
/// running game: a new [tube] takes over where the ship is, without a stop.
///
/// While [sound] and [music] are on, the music loops, and a new renderer
/// doesn't restart it.
class const TubeRunnerStory({
  required final SvgRenderer renderer,

  /// The tube that the ship flies down: one of [TubeRunnerExample.tubes], or
  /// the hexagon by default.
  final Tube? tube,

  /// Called with the next tube each time a lap ends: see
  /// [TubeRunnerExample.onTube].
  final void Function(Tube tube)? onTube,

  /// How many stars there are: see [TubeHost.starCount].
  final int stars = TubeHost.defaultStarCount,

  /// Whether the game plays its sounds.
  final bool sound = true,

  /// Whether the game plays the music, while [sound] is on.
  final bool music = true,

  /// The camera's zoom.
  final double zoom = 1,

  /// The game's speed, from 0 (standing still) to 2.
  final double speed = 1,

  /// How fast the ship flies at first: see [TubeHost.flightSpeed].
  final double flightSpeed = TubeHost.defaultFlightSpeed,

  /// How many lines tall the status bar is.
  final int statusLines = 2,
  super.key,
}) extends StatefulWidget {
  @override
  State<TubeRunnerStory> createState() => _TubeRunnerStoryState();
}

class _TubeRunnerStoryState() extends State<TubeRunnerStory> {
  /// The music, which plays on across the renderers' games.
  late final _music = GameMusic(TubeHost.musicPath)
    ..enabled = widget.sound && widget.music;

  @override
  void didUpdateWidget(TubeRunnerStory oldWidget) {
    super.didUpdateWidget(oldWidget);
    _music.enabled = widget.sound && widget.music;
  }

  @override
  void dispose() {
    _music.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return GameStory<TubeRunnerExample, TubeRunnerSnapshot>(
      renderer: widget.renderer,
      create: (status, from) =>
          TubeRunnerExample.of(
              widget.renderer,
              status,
              tube: widget.tube,
              from: from,
            )
            ..starCount = widget.stars
            ..sound = widget.sound
            ..music = _music
            ..flightSpeed = widget.flightSpeed
            ..onTube = widget.onTube,
      snapshot: (game) => game.snapshot,
      update: (game) => game
        ..tube = widget.tube ?? Tubes.hexagon
        ..onTube = widget.onTube
        ..starCount = widget.stars
        ..sound = widget.sound
        ..flightSpeed = widget.flightSpeed,
      zoom: widget.zoom,
      speed: widget.speed,
      statusLines: widget.statusLines,
    );
  }
}

/// The Rock Storm game for [renderer], above a status bar.
///
/// A new renderer creates a new game that continues with the same rocks,
/// shots, ring and score. A new [firstLevel] creates a new game at that
/// level, unless it's the current wave's level, which the game reports to
/// [onLevel]. The other knobs change the running game.
class const RockStormStory({
  required final SvgRenderer renderer,

  /// The level that a new game starts at.
  final int firstLevel = 0,

  /// Called with the wave's level each time it changes, so that the Level
  /// knob can show it.
  final void Function(int level)? onLevel,

  /// The camera's zoom.
  final double zoom = 1,

  /// The game's speed, from 0 (standing still) to 2.
  final double speed = 1,

  /// Whether the game plays its sounds.
  final bool sound = true,

  /// Whether the lines glow, where the renderer draws the glow.
  final bool glow = true,

  /// Whether an arena in landscape is square: see
  /// [RockStormExample.square].
  final bool square = false,

  /// How far the lines' glow reaches, in line widths.
  final double glowWidth = 2.5,

  /// The glow's strength, from 0 to 1.
  final double glowStrength = 0.75,

  /// How many lines tall the status bar is.
  final int statusLines = 2,
  super.key,
}) extends StatefulWidget {
  @override
  State<RockStormStory> createState() => _RockStormStoryState();
}

class _RockStormStoryState() extends State<RockStormStory> {
  /// The key of the game's story: a new value replaces the game with a new
  /// one.
  int _game = 0;

  /// The wave's level, as the game last reported it.
  late int _level = widget.firstLevel;

  @override
  void didUpdateWidget(RockStormStory oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.firstLevel != _level) {
      _game++;
      _level = widget.firstLevel;
    }
  }

  void _onLevel(int level) {
    if (level != _level) {
      _level = level;
      widget.onLevel?.call(level);
    }
  }

  @override
  Widget build(BuildContext context) {
    final glow = widget.glow
        ? VectorRasterizerGlow.widths(
            widget.glowWidth,
            strength: widget.glowStrength,
          )
        : null;
    return GameStory<RockStormExample, RockStormSnapshot>(
      key: ValueKey(_game),
      renderer: widget.renderer,
      create: (status, from) =>
          RockStormExample.of(
              widget.renderer,
              status,
              firstLevel: widget.firstLevel,
              from: from,
            )
            ..square = widget.square
            ..sound = widget.sound
            ..lineGlow = glow
            ..onLevel = _onLevel,
      snapshot: (game) => game.snapshot,
      update: (game) => game
        ..square = widget.square
        ..sound = widget.sound
        ..lineGlow = glow,
      zoom: widget.zoom,
      speed: widget.speed,
      statusLines: widget.statusLines,
    );
  }
}
