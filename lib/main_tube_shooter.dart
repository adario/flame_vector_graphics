import 'package:flame_vector_graphics/commons/material.dart';
import 'package:flame_vector_graphics/commons/settings_panel.dart';
import 'package:flame_vector_graphics/commons/standalone_game.dart';
import 'package:flame_vector_graphics/stories/games/games.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/level.dart';

/// Runs Tube Shooter on its own, outside the Widgetbook.
///
/// Start it with `flutter run -t lib/main_tube_shooter.dart`.
void main() {
  runApp(const TubeShooterApp());
}

/// Tube Shooter's story without a status bar.
///
/// A settings panel holds the story's Widgetbook knobs, except zoom, which
/// stays at 1, and speed, which the build picks (see [definedSpeed]).
/// The game starts at the first level, with 500 stars and without glow.
class const TubeShooterApp({
  /// Whether the game plays its sounds at the start.
  final bool sound = true,
  super.key,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    return StandaloneGame<TubeShooterSettings>(
      title: 'Tube Shooter',
      // With Flame SVG, Flame's own components draw its paths.
      svgs: false,
      // Back on a gamepad opens the panel, which the gamepad then drives.
      gamepads: true,
      settings: TubeShooterSettings(sound: sound),
      builder: (renderer, settings, onChanged) => TubeShooterStory(
        renderer: renderer,
        firstLevel: settings.level,
        // The Level setting follows the round's current level, as the knob
        // does.
        onLevel: (level) => onChanged(settings.copyWith(level: level)),
        glow: settings.glow,
        speed: definedSpeed,
        sound: settings.sound,
        music: settings.music,
        statusLines: 0,
      ),
      settingsBuilder: (renderer, settings, onChanged, screen) => [
        ChoiceSetting<int>(
          label: 'Level',
          value: settings.level,
          options: [for (var i = 0; i < levels.length; i++) i],
          labelOf: (level) => levels[level].tube.name,
          onChanged: (level) => onChanged(settings.copyWith(level: level)),
        ),
        ToggleSetting(
          label: 'Glow',
          value: settings.glow,
          onChanged: (glow) => onChanged(settings.copyWith(glow: glow)),
        ),
        ToggleSetting(
          label: 'Sound',
          value: settings.sound,
          onChanged: (sound) => onChanged(settings.copyWith(sound: sound)),
        ),
        // Shown only while Sound is on, which it needs.
        if (settings.sound)
          ToggleSetting(
            label: 'Music',
            value: settings.music,
            onChanged: (music) => onChanged(settings.copyWith(music: music)),
          ),
      ],
    );
  }
}

/// Tube Shooter's settings, which stand in for its Widgetbook knobs except
/// zoom and speed.
class const TubeShooterSettings({
  /// The level that a new game starts at, which then follows the round's
  /// current level.
  final int level = 0,

  /// Whether the lines glow.
  final bool glow = false,

  /// Whether the game plays its sounds.
  final bool sound = true,

  /// Whether the game plays the music, while [sound] is on.
  final bool music = true,
}) {
  /// Returns a copy of these settings with the given ones changed.
  TubeShooterSettings copyWith({
    int? level,
    bool? glow,
    bool? sound,
    bool? music,
  }) => TubeShooterSettings(
    level: level ?? this.level,
    glow: glow ?? this.glow,
    sound: sound ?? this.sound,
    music: music ?? this.music,
  );
}
