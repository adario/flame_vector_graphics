part of 'rock_storm_example.dart';

/// The state that a game with another renderer continues from.
///
/// It holds the game's state and HUD values, the ring, the rocks, the shots,
/// the ship's angle, the core's blinking, and the banner if it shows.
///
/// It leaves out the shards, the sparks, the bodies that haven't loaded yet,
/// and the input: the new game waits for the keys, the mouse or a finger
/// again.
typedef RockStormSnapshot = ({
  StormState state,
  int score,
  int lives,
  int firstLevel,
  int wave,
  RingSnapshot ring,
  List<({RockSize size, int variant, BodySnapshot body})> rocks,
  List<({BodySnapshot body, double age, int bounces})> shots,
  double shipAngle,
  double fireWait,
  double shield,
  double? waveDelay,
  ({String text, double time})? banner,
});

/// Takes a [RockStormExample]'s snapshot, and continues a game from one.
extension RockStormSnapshots on RockStormExample {
  RockStormSnapshot get snapshot => (
    state: state,
    score: score,
    lives: lives,
    firstLevel: firstLevel,
    wave: wave,
    ring: ring.snapshot,
    rocks: [
      for (final rock in rocks)
        if (rock.isLoaded && !rock.dead)
          (size: rock.size, variant: rock.variant, body: rock.body.snapshot),
    ],
    shots: [
      for (final shot in shots)
        if (shot.isLoaded && !shot.dead)
          (body: shot.body.snapshot, age: shot.age, bounces: shot.bounces),
    ],
    shipAngle: _shipAngle,
    fireWait: _fireWait,
    shield: _shield,
    waveDelay: _waveDelay,
    banner: _banner.parent != null
        ? (text: _banner.text, time: _bannerTime)
        : null,
  );

  /// Restores the snapshot's values. Call it before the ring and the arena
  /// are built, as they're the wave's level's.
  void _goOnFrom(RockStormSnapshot from) {
    state = from.state;
    score = from.score;
    lives = from.lives;
    wave = from.wave;
    _shipAngle = from.shipAngle;
    _fireWait = from.fireWait;
    _shield = from.shield;
    _waveDelay = from.waveDelay;
    if (from.banner case (:final text, :final time)) {
      _banner.text = text;
      _bannerTime = time;
    }
  }

  /// Adds the snapshot's rocks and shots back, and hides the ship as the old
  /// game did. Call it after the core is made.
  void _addBodiesFrom(RockStormSnapshot from) {
    for (final (:size, :variant, :body) in from.rocks) {
      final rock = RockComponent(
        size: size,
        variant: variant,
        start: body.position,
        velocity: body.linearVelocity,
        spin: body.angularVelocity,
        from: body,
      );
      rocks.add(rock);
      world.add(rock);
    }
    for (final (:body, :age, :bounces) in from.shots) {
      final shot = ShotComponent(
        body.position,
        body.linearVelocity,
        age: age,
        bounces: bounces,
      );
      shots.add(shot);
      world.add(shot);
    }
    core.shipShown =
        state != StormState.over && _shield < RockStormExample._shieldTime / 2;
  }
}
