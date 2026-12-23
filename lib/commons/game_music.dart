import 'package:flame_audio/bgm.dart';
import 'package:flame_audio/flame_audio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';

/// A game's background music, which loops at [level]'s volume while it's
/// [enabled] and [level] is above 0, and pauses otherwise.
///
/// Its player loads the first time the music plays. A paused music plays on
/// from where it paused. It also pauses while the app is in the background.
/// On web, where browsers hold the music back until the user has clicked,
/// tapped or pressed a key on the page, each such input starts it again until
/// it plays.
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

  /// Whether the music waits for the user's input to start, on web.
  bool _blocked = false;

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
      _start(() => bgm.play(path, volume: _level));
      return;
    }
    if (_volume != _level) {
      _volume = _level;
      _guard(() => bgm.audioPlayer.setVolume(_level));
    }
    if (!_playing) {
      _playing = true;
      _start(bgm.resume);
    }
  }

  /// Runs [action], which starts the player, and on web starts it again at
  /// the user's input until it plays.
  ///
  /// Browsers don't refuse a start before the user's first input: they hold
  /// it back until then, so the input is listened for at once.
  void _start(Future<void> Function() action) {
    _block();
    action().then((_) => _unblock(), onError: _report).ignore();
  }

  /// Listens for the user's input, on web, to start the music then.
  void _block() {
    if (!kIsWeb || _disposed || _blocked) {
      return;
    }
    _blocked = true;
    GestureBinding.instance.pointerRouter.addGlobalRoute(_onPointer);
    HardwareKeyboard.instance.addHandler(_onKey);
  }

  /// Stops listening for the user's input.
  void _unblock() {
    if (!_blocked) {
      return;
    }
    _blocked = false;
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_onPointer);
    HardwareKeyboard.instance.removeHandler(_onKey);
  }

  /// Starts the music at the end of a click or a tap, which comes soon enough
  /// after a mouse button's press for browsers.
  void _onPointer(PointerEvent event) {
    if (event is PointerUpEvent) {
      _retry();
    }
  }

  bool _onKey(KeyEvent event) {
    if (event is KeyDownEvent) {
      _retry();
    }
    return false;
  }

  /// Starts the player again while the user's input is handled, which
  /// browsers allow, if the music should be playing.
  void _retry() {
    final bgm = _bgm;
    if (!_playing || bgm == null) {
      return;
    }
    bgm.resume().then((_) => _unblock(), onError: _report).ignore();
  }

  /// Releases the player, which can't play anymore.
  void dispose() {
    _disposed = true;
    _unblock();
    _guard(_bgm?.dispose);
    _bgm = null;
  }

  /// Runs [action], and reports its error rather than throwing it.
  static void _guard(Future<void> Function()? action) {
    action?.call().catchError(_report).ignore();
  }

  static void _report(Object error) {
    debugPrint('Music failed: $error');
  }
}
