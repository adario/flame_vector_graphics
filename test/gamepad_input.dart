// Simulated gamepad input for the tests of the tube games and the settings
// panel: there are no gamepads in tests, so the events go straight to the
// game's onGamepadEvent.
import 'dart:ui';

import 'package:flame_gamepads/flame_gamepads.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/components/player_component.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube_host.dart';
import 'package:gamepads/gamepads.dart';

/// Sends [game] a gamepad event of [button] or [axis] at [value].
void padEvent(
  GamepadCallbacks game, {
  required double value,
  GamepadButton? button,
  GamepadAxis? axis,
}) {
  game.onGamepadEvent(
    NormalizedGamepadEvent(
      gamepadId: '1',
      timestamp: 0,
      value: value,
      button: button,
      axis: axis,
      rawEvent: GamepadEvent(
        gamepadId: '1',
        timestamp: 0,
        type: button != null ? KeyType.button : KeyType.analog,
        key: 'test',
        value: value,
      ),
    ),
  );
}

/// Presses gamepad [button] on [game].
void padPress(GamepadCallbacks game, GamepadButton button) =>
    padEvent(game, button: button, value: 1);

/// Releases gamepad [button] on [game].
void padRelease(GamepadCallbacks game, GamepadButton button) =>
    padEvent(game, button: button, value: 0);

/// Tilts the left stick of [game]'s gamepad to [x] and [y], y up.
void padStick(GamepadCallbacks game, double x, double y) {
  padEvent(game, axis: GamepadAxis.leftStickX, value: x);
  padEvent(game, axis: GamepadAxis.leftStickY, value: y);
}

/// Returns where the ship is at [step] round [tube], in tube units.
Offset stepPoint(Tube tube, int step) {
  const stepsPerLane = PlayerComponent.stepsPerLane;
  final lane = step ~/ stepsPerLane;
  return Offset.lerp(
    tube.points[lane],
    tube.points[tube.pointAfter(lane)],
    (step % stepsPerLane + 0.5) / stepsPerLane,
  )!;
}

/// Tilts the left stick of [game]'s gamepad fully toward [step] round the
/// game's tube, from the centre of its near end.
void padStickAt(TubeHost game, int step) {
  final direction = stepPoint(game.view.tube, step).direction;
  final at = Offset.fromDirection(direction);
  // The stick's y is up, the tube's down.
  padStick(game, at.dx, -at.dy);
}
