import 'package:flame_vector_graphics/commons/material.dart';
import 'package:flame_vector_graphics/commons/standalone_game.dart';
import 'package:flame_vector_graphics/stories/games/games.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/rock_storm_example.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/storm_level.dart';

/// Runs Rock Storm on its own, outside the Widgetbook.
///
/// Start it with `flutter run -t lib/main_rock_storm.dart`.
void main() {
  runApp(const RockStormApp());
}

/// Rock Storm's story without a status bar.
///
/// A settings dialog holds the story's Widgetbook knobs, except zoom and
/// speed, which stay at 1, and the glow, which stays on. The game starts at
/// the first level. In landscape, a Square setting, on at the start, narrows
/// the arena to the game's height.
class const RockStormApp({
  /// Whether the game plays its sounds at the start.
  final bool sound = true,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return StandaloneGame<RockStormSettings>(
      title: 'Rock Storm',
      // With Flame SVG, Flame's own components draw its paths.
      svgs: false,
      settings: RockStormSettings(sound: sound),
      builder: (renderer, settings, onChanged) => RockStormStory(
        renderer: renderer,
        firstLevel: settings.level,
        // The Level setting follows the wave's level, as the knob does.
        onLevel: (level) => onChanged(settings.copyWith(level: level)),
        square: settings.square,
        sound: settings.sound,
        statusLines: 0,
      ),
      settingsBuilder: (renderer, settings, onChanged) => [
        SettingDropdown<int>(
          label: 'Level',
          value: settings.level,
          options: [for (var i = 0; i < levels.length; i++) i],
          labelOf: (level) => levels[level].name,
          onChanged: (level) => onChanged(settings.copyWith(level: level)),
        ),
        // Shown only where it applies: in landscape.
        Builder(
          builder: (context) {
            final size = MediaQuery.sizeOf(context);
            return RockStormExample.landscape(size.width, size.height)
                ? SettingSwitch(
                    label: 'Square',
                    value: settings.square,
                    onChanged: (square) =>
                        onChanged(settings.copyWith(square: square)),
                  )
                : const SizedBox.shrink();
          },
        ),
        SettingSwitch(
          label: 'Sound',
          value: settings.sound,
          onChanged: (sound) => onChanged(settings.copyWith(sound: sound)),
        ),
      ],
    );
  }
}

/// Rock Storm's settings, which stand in for its Widgetbook knobs except
/// zoom and speed.
class const RockStormSettings({
  /// The level that a new game starts at, which then follows the wave's
  /// level.
  final int level = 0,

  /// Whether an arena in landscape is square: see [RockStormExample.square].
  final bool square = true,

  /// Whether the game plays its sounds.
  final bool sound = true,
}) {
  /// Returns a copy of these settings with the given ones changed.
  RockStormSettings copyWith({int? level, bool? square, bool? sound}) =>
      RockStormSettings(
        level: level ?? this.level,
        square: square ?? this.square,
        sound: sound ?? this.sound,
      );
}
