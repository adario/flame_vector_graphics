import 'package:flame_vector_graphics/commons/material.dart';
import 'package:flame_vector_graphics/commons/settings_panel.dart';
import 'package:flame_vector_graphics/commons/standalone_game.dart';
import 'package:flame_vector_graphics/commons/svg_renderers.dart';
import 'package:flame_vector_graphics/commons/vector_text_component.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gamepads/gamepads.dart' show GamepadButton;

import 'gamepad_input.dart';
import 'settings_panel_driver.dart';

/// A game's settings, for the tests.
typedef _Settings = ({bool sound, double speed});

/// A standalone game whose story shows its renderer and settings, and whose
/// panel has a Sound toggle and a Speed slider. [builder] builds the story
/// instead, if given. The story's callbacks for changing its settings go to
/// [changes].
Widget _game({
  bool svgs = true,
  bool gamepads = false,
  List<SvgRenderer>? renderers,
  List<bool>? ticking,
  List<ValueChanged<_Settings>>? changes,
  Widget Function()? builder,
}) {
  return StandaloneGame<_Settings>(
    title: 'Game',
    svgs: svgs,
    gamepads: gamepads,
    settings: (sound: true, speed: 1),
    builder: (renderer, settings, onChanged) {
      renderers?.add(renderer);
      changes?.add(onChanged);
      return builder?.call() ??
          Builder(
            builder: (context) {
              ticking?.add(TickerMode.valuesOf(context).enabled);
              return Text(
                'story ${renderer.name} ${settings.sound} '
                '${settings.speed.toStringAsFixed(2)}',
              );
            },
          );
    },
    settingsBuilder: (renderer, settings, onChanged, screen) => [
      ToggleSetting(
        label: 'Sound',
        value: settings.sound,
        onChanged: (sound) => onChanged((sound: sound, speed: settings.speed)),
      ),
      SliderSetting(
        label: 'Speed',
        value: settings.speed,
        range: (min: 0.5, max: 2),
        onChanged: (speed) => onChanged((sound: settings.sound, speed: speed)),
      ),
    ],
  );
}

void main() {
  /// Pumps the app, and lets the panel's game load.
  Future<SettingsDriver> start(WidgetTester tester, Widget game) async {
    await tester.pumpWidget(game);
    await pumpFrames(tester, 10);
    return SettingsDriver(tester);
  }

  testWidgets('the panel picks the renderer that the story gets once it '
      'closes', (tester) async {
    final renderers = <SvgRenderer>[];
    final panel = await start(tester, _game(renderers: renderers));
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).title, 'Game');
    expect(find.byType(AppBar), findsNothing);
    expect(renderers.last, SvgRenderer.firstChoice);
    expect(panel.open, isFalse);
    await panel.tapGear();
    expect(panel.open, isTrue);
    expect(
      panel.texts,
      containsAll([
        'SETTINGS',
        'Renderer',
        SvgRenderer.firstChoice.entryText(svgs: true),
        'DONE',
      ]),
    );
    await panel.pick('Renderer', 'Flame SVG');
    expect(renderers.last, SvgRenderer.firstChoice);
    await panel.tapDone();
    expect(panel.open, isFalse);
    expect(panel.texts, isEmpty);
    expect(renderers.last, SvgRenderer.flameSvg);
    expect(find.text('story flameSvg true 1.00'), findsOneWidget);
  });

  testWidgets('the panel offers only the supported renderers, and without '
      'SVGs it shows Flame for Flame SVG', (tester) async {
    final panel = await start(tester, _game(svgs: false));
    await panel.tapGear();
    final renderer = panel.setting('Renderer') as ChoiceSetting<SvgRenderer>;
    expect(renderer.offered, [
      for (final value in SvgRenderer.values)
        if (value.supported) value,
    ]);
    await panel.pick('Renderer', 'Flame');
    expect(panel.texts, isNot(contains('Flame SVG')));
    await panel.tapDone();
    expect(find.text('story flameSvg true 1.00'), findsOneWidget);
  });

  testWidgets('the story is paused while the panel shows, and gets its '
      'settings once it closes, however it closes', (tester) async {
    final ticking = <bool>[];
    final panel = await start(tester, _game(ticking: ticking));
    expect(ticking.last, isTrue);
    await panel.tapGear();
    expect(ticking.last, isFalse);
    await panel.tapRow('Sound');
    expect((panel.setting('Sound') as ToggleSetting).value, isFalse);
    expect(find.textContaining('true'), findsOneWidget);
    // Outside the panel, on the barrier.
    await tester.tapAt(const Offset(10, 300));
    await pumpFrames(tester, 10);
    expect(panel.open, isFalse);
    expect(ticking.last, isTrue);
    expect(find.textContaining('false'), findsOneWidget);
    // Without a change, it goes on as it was; the gear closes it too.
    await panel.tapGear();
    expect(ticking.last, isFalse);
    await panel.tapGear();
    expect(panel.open, isFalse);
    expect(ticking.last, isTrue);
    expect(find.textContaining('false'), findsOneWidget);
  });

  testWidgets('the panel is in the same place each time it opens', (
    tester,
  ) async {
    final panel = await start(tester, _game());
    await panel.tapGear();
    final done = panel.globalOf(panel.game.centerOf(null));
    final sound = panel.globalOf(panel.game.centerOf('Sound'));
    // The panel is centered in the window, which is 800 by 600.
    expect(done.dx, closeTo(400, 1e-3));
    for (var i = 0; i < 2; i++) {
      await panel.tapDone();
      expect(panel.open, isFalse);
      await panel.tapGear();
      expect(
        panel.globalOf(panel.game.centerOf(null)),
        within(distance: 1e-3, from: done),
      );
      expect(
        panel.globalOf(panel.game.centerOf('Sound')),
        within(distance: 1e-3, from: sound),
      );
    }
  });

  testWidgets('a change that the story makes as the panel opens, before the '
      'pause, stays once it closes', (tester) async {
    final changes = <ValueChanged<_Settings>>[];
    final panel = await start(tester, _game(changes: changes));
    await tester.tapAt(panel.globalOf(panel.game.gearCenter));
    // As a game would in the frame before the pause, such as on a new level.
    changes.last((sound: false, speed: 1));
    await pumpFrames(tester, 10);
    await panel.tapDone();
    expect(
      find.text('story ${SvgRenderer.firstChoice.name} false 1.00'),
      findsOne,
    );
  });

  testWidgets('the slider follows a drag along its line, and keeps it as '
      'the value changes', (tester) async {
    final panel = await start(tester, _game());
    await panel.tapGear();
    Set<VectorTextComponent> textsOf() =>
        panel.game.descendants().whereType<VectorTextComponent>().toSet();
    final texts = textsOf();
    expect(panel.texts, contains('1.00'));
    await panel.drag('Speed', 0.5, 1);
    // A drag to an end of the line ends there, give or take the rounding.
    expect((panel.setting('Speed') as SliderSetting).value, closeTo(2, 1e-6));
    expect(panel.texts, contains('2.00'));
    // The rows were updated, not built again.
    expect(textsOf(), texts);
    await panel.drag('Speed', 1, 0);
    expect(
      (panel.setting('Speed') as SliderSetting).value,
      closeTo(0.5, 1e-6),
    );
    await panel.tapDone();
    expect(find.textContaining(' 0.50'), findsOneWidget);
  });

  testWidgets('the keyboard moves through the rows, changes them and '
      'closes the panel, and the story keeps the focus once it closes', (
    tester,
  ) async {
    final focusNode = FocusNode();
    addTearDown(focusNode.dispose);
    final panel = await start(
      tester,
      _game(
        builder: () => Focus(
          focusNode: focusNode,
          autofocus: true,
          child: const SizedBox.expand(),
        ),
      ),
    );
    expect(focusNode.hasFocus, isTrue);
    await panel.tapGear();
    expect(focusNode.hasFocus, isFalse);
    // Down to Sound, which Space flips; down to Speed, which Right steps up.
    for (final key in [
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.space,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowRight,
    ]) {
      await tester.sendKeyEvent(key);
      await pumpFrames(tester, 2);
    }
    expect((panel.setting('Sound') as ToggleSetting).value, isFalse);
    expect(
      (panel.setting('Speed') as SliderSetting).value,
      closeTo(1.05, 1e-9),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await pumpFrames(tester, 10);
    expect(panel.open, isFalse);
    expect(focusNode.hasFocus, isTrue);
  });

  testWidgets("a gamepad's Back opens the panel, its d-pad moves through the "
      'rows and changes them, A selects, and B or Back closes it', (
    tester,
  ) async {
    final panel = await start(tester, _game(gamepads: true));
    Future<void> press(GamepadButton button) async {
      padPress(panel.game, button);
      padRelease(panel.game, button);
      await pumpFrames(tester, 2);
    }

    await press(GamepadButton.back);
    await pumpFrames(tester, 10);
    expect(panel.open, isTrue);
    // Down to Sound, which A flips; down to Speed, which Right steps up.
    for (final button in [
      GamepadButton.dpadDown,
      GamepadButton.a,
      GamepadButton.dpadDown,
      GamepadButton.dpadRight,
    ]) {
      await press(button);
    }
    expect((panel.setting('Sound') as ToggleSetting).value, isFalse);
    expect(
      (panel.setting('Speed') as SliderSetting).value,
      closeTo(1.05, 1e-9),
    );
    // A held button acts once, however many events repeat it.
    padPress(panel.game, GamepadButton.dpadLeft);
    await pumpFrames(tester, 2);
    padPress(panel.game, GamepadButton.dpadLeft);
    await pumpFrames(tester, 2);
    padRelease(panel.game, GamepadButton.dpadLeft);
    await pumpFrames(tester, 2);
    expect((panel.setting('Speed') as SliderSetting).value, closeTo(1, 1e-9));
    // Down to Done, which A closes.
    await press(GamepadButton.dpadDown);
    await press(GamepadButton.a);
    await pumpFrames(tester, 10);
    expect(panel.open, isFalse);
    for (final close in [GamepadButton.b, GamepadButton.back]) {
      await press(GamepadButton.back);
      await pumpFrames(tester, 10);
      expect(panel.open, isTrue);
      await press(close);
      await pumpFrames(tester, 10);
      expect(panel.open, isFalse);
    }
  });

  testWidgets("without gamepads, a gamepad's Back doesn't open the panel", (
    tester,
  ) async {
    final panel = await start(tester, _game());
    padPress(panel.game, GamepadButton.back);
    padRelease(panel.game, GamepadButton.back);
    await pumpFrames(tester, 10);
    expect(panel.open, isFalse);
  });

  test('the SPEED define gives speeds above 0 and up to 2, or else 1', () {
    expect(speedFrom('0.8'), 0.8);
    expect(speedFrom('2'), 2);
    expect(speedFrom('1e-05'), 1e-5);
    for (final define in ['', '0', '-0.5', '2.01', 'NaN', 'fast']) {
      expect(speedFrom(define), 1, reason: define);
    }
    // No define, as in this test run.
    expect(definedSpeed, 1);
  });
}
