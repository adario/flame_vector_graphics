import 'package:flame_vector_graphics/commons/material.dart';
import 'package:flame_vector_graphics/commons/settings_panel.dart';
import 'package:flame_vector_graphics/commons/svg_renderers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// An app that runs a game's story on its own, outside the Widgetbook.
///
/// A settings gear in the story's top-right corner opens a panel of
/// settings, a [SettingsOverlay]. The panel has a row for the renderer, which
/// starts at [SvgRenderer.firstChoice], and the rows that [settingsBuilder]
/// builds for the game's other settings: the ones that are knobs in the
/// Widgetbook.
///
/// While the panel shows, the story sits under a [TickerMode] that is off,
/// which pauses a `GameStory`'s game. However the panel closes, the story
/// then continues with the panel's renderer and settings. When the renderer
/// changes, a `GameStory` continues from a snapshot of the old game.
class const StandaloneGame<S extends Object>({
  /// The app's title, which the platform shows in the task switcher or the
  /// browser tab.
  required final String title,

  /// The game's settings at the start.
  required final S settings,

  /// Builds the story for a renderer and settings.
  ///
  /// The story can change its settings, such as the level that it plays, with
  /// the callback it gets.
  required final Widget Function(
    SvgRenderer renderer,
    S settings,
    ValueChanged<S> onChanged,
  )
  builder,

  /// Builds the panel's rows for the settings, which go under the renderer's
  /// row.
  ///
  /// It gets the renderer picked in the panel so far, and the screen's size.
  required final List<Setting> Function(
    SvgRenderer renderer,
    S settings,
    ValueChanged<S> onChanged,
    Size screen,
  )
  settingsBuilder,

  /// Whether the game draws SVGs.
  ///
  /// Without them, the renderer row shows Flame instead of Flame SVG, because
  /// Flame's own components draw in that case.
  final bool svgs = true,

  /// Whether a gamepad opens, drives and closes the settings panel, for the
  /// games that play with one.
  final bool gamepads = false,
  super.key,
}) extends StatefulWidget {
  @override
  State<StandaloneGame<S>> createState() => _StandaloneGameState<S>();
}

class _StandaloneGameState<S extends Object>()
    extends State<StandaloneGame<S>> {
  var _renderer = SvgRenderer.firstChoice;
  late var _settings = widget.settings;

  /// Whether the settings panel shows, which pauses the game.
  var _open = false;

  /// The renderer and the settings picked in the open panel.
  ///
  /// The settings are copied as the panel first builds: the game can still
  /// change its settings in the frame before the pause takes effect.
  SvgRenderer? _pickedRenderer;
  S? _picked;

  @override
  void initState() {
    super.initState();
    // On a phone or tablet the game takes the whole screen: the status bar
    // and the navigation bar or home indicator hide, and a swipe from the
    // screen's edge shows them for a while.
    if (!kIsWeb &&
        (defaultTargetPlatform == TargetPlatform.android ||
            defaultTargetPlatform == TargetPlatform.iOS)) {
      SystemChrome.setEnabledSystemUIMode(SystemUiMode.immersiveSticky);
    }
  }

  /// Closes the panel, and continues with its renderer and settings.
  void _close() {
    setState(() {
      _renderer = _pickedRenderer ?? _renderer;
      _settings = _picked ?? _settings;
      _pickedRenderer = null;
      _picked = null;
      _open = false;
    });
  }

  /// The panel's rows, while it shows.
  List<Setting>? _rows(BuildContext context) {
    if (!_open) {
      return null;
    }
    final renderer = _pickedRenderer ??= _renderer;
    final settings = _picked ??= _settings;
    return [
      ChoiceSetting<SvgRenderer>(
        label: 'Renderer',
        value: renderer,
        options: SvgRenderer.values,
        labelOf: (value) => value.entryText(svgs: widget.svgs),
        enabledOf: (value) => value.supported,
        onChanged: (value) => setState(() => _pickedRenderer = value),
      ),
      ...widget.settingsBuilder(
        renderer,
        settings,
        (value) => setState(() => _picked = value),
        MediaQuery.sizeOf(context),
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: widget.title,
      debugShowCheckedModeBanner: false,
      darkTheme: ThemeData.dark(),
      // The game fills the whole screen, under the notch and the home
      // indicator too; only the settings gear keeps out of them.
      home: Scaffold(
        backgroundColor: Colors.black,
        body: Builder(
          builder: (context) => Stack(
            children: [
              Positioned.fill(
                child: TickerMode(
                  enabled: !_open,
                  child: widget.builder(
                    _renderer,
                    _settings,
                    (value) => setState(() => _settings = value),
                  ),
                ),
              ),
              Positioned.fill(
                child: SafeArea(
                  child: Stack(
                    children: [
                      SettingsOverlay(
                        settings: _rows(context),
                        onOpen: () => setState(() => _open = true),
                        onClose: _close,
                        gamepads: widget.gamepads,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The world's speed in the standalone games that take one, from the `SPEED`
/// define, as `--dart-define=SPEED=0.8` or tool/build_standalone.py's
/// `--speed 0.8` give it: see [speedFrom].
///
/// A build define, because the standalone games' panels have no Speed row.
// ignore: do_not_use_environment
final double definedSpeed = speedFrom(const String.fromEnvironment('SPEED'));

/// Returns the speed that [define] gives, if it's a number above 0 and up to
/// 2, as the Speed addon's range is, or else 1.
@visibleForTesting
double speedFrom(String define) {
  final speed = double.tryParse(define);
  if (speed == null || !(speed > 0 && speed <= 2)) {
    return 1;
  }
  return speed;
}
