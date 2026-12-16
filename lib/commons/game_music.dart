import 'package:flame_audio/bgm.dart';
import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';

/// A game's background music, which loops at [level]'s volume while it's
/// [enabled] and [level] is above 0, and pauses otherwise.
///
/// Its player loads the first time the music plays. A paused music plays on
/// from where it paused. It also pauses while the app is in the background.
/// If the player fails, such as in tests without an audio plugin, it reports
/// the error and stays silent.
class GameMusic(
  /// The music's asset path.
  final String path,
) {
  Bgm? _bgm;

  /// Whether the player was last asked to play rather than pause.
  bool _playing = false;

  /// The volume that the player was last given.
  double? _volume;

  bool _disposed = false;

  /// Whether the music has started playing, even if it's paused now.
  bool get hasStarted => _bgm != null;

  /// Whether the music can play: while the game's Sound and Music knobs are
  /// both on.
  bool get enabled => _enabled;
  bool _enabled = false;

  set enabled(bool value) {
    if (value != _enabled) {
      _enabled = value;
      _follow();
    }
  }

  /// How loud the music plays, from 0 (paused) to 1.
  double get level => _level;
  double _level = 0;

  set level(double value) {
    final level = value.clamp(0.0, 1.0);
    if (level != _level) {
      _level = level;
      _follow();
    }
  }

  /// Plays, pauses or sets the volume of the player, as [enabled] and [level]
  /// ask.
  void _follow() {
    if (_disposed) {
      return;
    }
    if (!_enabled || _level == 0) {
      if (_playing) {
        _playing = false;
        _guard(_bgm?.pause);
      }
      return;
    }
    final bgm = _bgm;
    if (bgm == null) {
      final bgm = _bgm = Bgm(audioCache: FlameAudio.audioCache);
      _playing = true;
      _volume = _level;
      _guard(bgm.initialize);
      // Called at once, so that a pause from now on keeps it from starting.
      _guard(() => bgm.play(path, volume: _level));
      return;
    }
    if (_volume != _level) {
      _volume = _level;
      _guard(() => bgm.audioPlayer.setVolume(_level));
    }
    if (!_playing) {
      _playing = true;
      _guard(bgm.resume);
    }
  }

  /// Releases the player, which can't play anymore.
  void dispose() {
    _disposed = true;
    _guard(_bgm?.dispose);
    _bgm = null;
  }

  /// Runs [action], and reports its error rather than throwing it.
  static void _guard(Future<void> Function()? action) {
    action?.call().catchError((Object error) {
      debugPrint('Music failed: $error');
    }).ignore();
  }
}
