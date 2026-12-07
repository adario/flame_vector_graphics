import 'package:flame_vector_graphics/commons/sound_bank.dart';
import 'package:flutter/foundation.dart';

/// A game's sounds, loaded in the background by [load].
///
/// Nothing plays until the sounds are loaded, or if they fail to load, such
/// as in tests without an audio plugin. Each sound can play at most [size]
/// times at once, or as many times as [sizes] gives for it, and the sounds
/// in [gaps] can't start again too soon.
class GameSounds(
  /// The sounds' asset paths.
  final List<String> paths, {

  /// How many times each sound can play at once.
  final int size = 3,

  /// How many times the sounds at these paths can play at once, instead of
  /// [size]: more for a long sound that starts often.
  final Map<String, int> sizes = const {},

  /// The shortest time between two starts of the sounds at these paths: a
  /// play sooner than that after the last start is skipped. For example, a
  /// short sound that many collisions start doesn't turn into a buzz.
  final Map<String, Duration> gaps = const {},
}) {
  SoundBank? _bank;

  /// The sounds started since the last [nextFrame].
  final _played = <String>{};

  /// The clock that times the [gaps].
  static final _clock = Stopwatch()..start();

  /// When each sound in [gaps] last started, on [_clock].
  final _lastStarts = <String, Duration>{};

  bool _disposed = false;

  /// Loads every sound.
  Future<void> load() async {
    try {
      final bank = await SoundBank.load({
        for (final path in paths) path: sizes[path] ?? size,
      });
      if (_disposed) {
        await bank.dispose();
        return;
      }
      _bank = bank;
    } on Object catch (error) {
      debugPrint('Sounds failed to load: $error');
    }
  }

  /// Plays the sound at [path] once, unless it already started this frame,
  /// or sooner than its gap in [gaps] ago.
  ///
  /// For example, the enemies that a purge destroys together make a single
  /// sound.
  void play(String path) {
    final bank = _bank;
    if (bank == null || !_played.add(path)) {
      return;
    }
    final gap = gaps[path];
    if (gap != null) {
      final now = _clock.elapsed;
      final last = _lastStarts[path];
      if (last != null && now - last < gap) {
        return;
      }
      _lastStarts[path] = now;
    }
    bank.play(path);
  }

  /// Starts a new frame, so that each sound can play again.
  void nextFrame() => _played.clear();

  /// Releases the sounds.
  void dispose() {
    _disposed = true;
    _bank?.dispose();
    _bank = null;
  }
}
