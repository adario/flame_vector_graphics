import 'package:flame_vector_graphics/commons/material.dart';
import 'package:flame_vector_graphics/commons/standalone_game.dart';
import 'package:flame_vector_graphics/stories/games/games.dart';

/// Runs Rock Storm on its own, outside the Widgetbook.
///
/// Start it with `flutter run -t lib/main_rock_storm.dart`.
void main() {
  runApp(const RockStormApp());
}

/// Rock Storm's story without a status bar.
///
/// A settings dialog holds the game's sound, as the story has no knobs but
/// the renderer, zoom and speed, which stay at 1.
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
      builder: (renderer, settings, _) => RockStormStory(
        renderer: renderer,
        sound: settings.sound,
        statusLines: 0,
      ),
      settingsBuilder: (renderer, settings, onChanged) => [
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
  /// Whether the game plays its sounds.
  final bool sound = true,
}) {
  /// Returns a copy of these settings with the given ones changed.
  RockStormSettings copyWith({bool? sound}) =>
      RockStormSettings(sound: sound ?? this.sound);
}
