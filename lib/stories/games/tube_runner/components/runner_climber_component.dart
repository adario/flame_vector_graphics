import 'package:flame_vector_graphics/stories/games/tube_runner/components/runner_enemy_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/runner_mode.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/components/enemy_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/level.dart';

/// A climber that climbs its [lane] toward the ship from [at], flips now and
/// then, and fires down its lane.
///
/// It acts as Tube Shooter's `ClimberComponent` does at its first level's
/// pace, except that it climbs as fast as a seeder.
///
/// It fires with [RunnerMode.fireFrom].
///
/// If a splitter split into it, [split] stands for that split, and the other
/// climber of the split shares it.
class RunnerClimberComponent(
  int lane,
  double at, {
  super.flashes,
  final Object? split,
  super.from,
}) extends RunnerFlipperComponent {
  this : super(EnemyKind.climber, lane, at);

  @override
  Range get flipPeriod => RunnerFlipperComponent.level.flipPeriod;

  /// The seconds until it fires, picked when it first climbed.
  late double? _untilFire = switch (from?.own) {
    (:final double? untilFire, split: _) => untilFire,
    _ => null,
  };

  @override
  Record get ownSnapshot => (untilFire: _untilFire, split: split);

  @override
  void move(double dt) {
    super.move(dt);
    final level = RunnerFlipperComponent.level;
    var untilFire = (_untilFire ?? between(level.firstFirePeriod)) - dt;
    if (untilFire <= 0) {
      untilFire = between(level.firePeriod);
      runner.fireFrom(this);
    }
    _untilFire = untilFire;
  }
}
