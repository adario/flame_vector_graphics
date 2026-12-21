import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame_gamepads/flame_gamepads.dart';
import 'package:flame_vector_graphics/commons/example_game.dart';
import 'package:flame_vector_graphics/commons/material.dart';
import 'package:flame_vector_graphics/commons/settings_panel.dart';
import 'package:flame_vector_graphics/main_revolute_pinball.dart';
import 'package:flame_vector_graphics/main_rock_storm.dart';
import 'package:flame_vector_graphics/main_tube_runner.dart';
import 'package:flame_vector_graphics/main_tube_shooter.dart';
import 'package:flame_vector_graphics/stories/games/revolute_pinball/revolute_pinball_example.dart';
import 'package:flame_vector_graphics/stories/games/rock_storm/rock_storm_example.dart';
import 'package:flame_vector_graphics/stories/games/tube_runner/tube_runner_example.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube.dart';
import 'package:flame_vector_graphics/stories/games/tube_shooter/tube_shooter_example.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:gamepads/gamepads.dart' show GamepadButton;
import 'package:widgetbook/widgetbook.dart';

import 'gamepad_input.dart';
import 'settings_panel_driver.dart';

void main() {
  /// Returns the running game of type [G].
  G gameOf<G extends FlameGame>(WidgetTester tester) => tester
      .widget<GameWidget<G>>(find.byWidgetPredicate((w) => w is GameWidget<G>))
      .game!;

  /// Expects the app to be titled [title], with no app bar and no status bar,
  /// and the game to draw with [renderer]: its status starts with that.
  void expectBars(
    WidgetTester tester,
    String title,
    StoryGame game, {
    String renderer = 'Canvas',
  }) {
    expect(tester.widget<MaterialApp>(find.byType(MaterialApp)).title, title);
    expect(find.byType(AppBar), findsNothing);
    expect(find.textContaining(' · render '), findsNothing);
    expect(game.status.value, startsWith('$renderer · render '));
  }

  /// Opens the settings panel, picks the renderer that shows [text], and
  /// [then] does what else it's given, before the panel's Done.
  Future<void> pick(
    WidgetTester tester,
    String text, {
    Future<void> Function(SettingsDriver panel)? then,
  }) async {
    final panel = SettingsDriver(tester);
    await panel.tapGear();
    await pumpFrames(tester, 20);
    await panel.pick('Renderer', text);
    await then?.call(panel);
    await panel.tapDone();
    await pumpFrames(tester, 30);
  }

  testWidgets('Tube Shooter runs on its own, with its status bar, and the '
      'panel switches its renderer', (tester) async {
    tester.view
      ..physicalSize = const Size(1000, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const TubeShooterApp(sound: false));
    await pumpFrames(tester, 30);
    expect(find.byType(Widgetbook), findsNothing);
    final game = gameOf<TubeShooterExample>(tester);
    expect(game.isLoaded, isTrue);
    expect(game.descendants().whereType<FpsTextComponent>(), isNotEmpty);
    // Headless, with no GPU, the canvas renderer draws.
    expectBars(tester, 'Tube Shooter', game);
    // Tube Shooter draws no SVGs, so Flame SVG shows Flame.
    await pick(tester, 'Flame');
    final flameGame = gameOf<TubeShooterExample>(tester);
    expect(flameGame, isNot(same(game)));
    expect(flameGame.isLoaded, isTrue);
    expectBars(tester, 'Tube Shooter', flameGame, renderer: 'Flame');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("a gamepad's Back opens Tube Shooter's panel, and the A that "
      'closes it on Done neither fires nor begins the level', (tester) async {
    await tester.pumpWidget(const TubeShooterApp(sound: false));
    await pumpFrames(tester, 30);
    final game = gameOf<TubeShooterExample>(tester);
    final panel = SettingsDriver(tester);
    // Each gamepad event goes to both games, as from the gamepads' stream.
    void pad(GamepadButton button, {required bool down}) {
      for (final target in <GamepadCallbacks>[panel.game, game]) {
        down ? padPress(target, button) : padRelease(target, button);
      }
    }

    Future<void> press(GamepadButton button) async {
      pad(button, down: true);
      pad(button, down: false);
      await pumpFrames(tester, 2);
    }

    for (var i = 0; i < 300 && !game.isReady; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    await press(GamepadButton.back);
    await pumpFrames(tester, 20);
    expect(panel.open, isTrue);
    expect(game.isPaused, isTrue);
    expect(game.isReady, isTrue);
    final rows = panel.game.settings!.length;
    for (var i = 0; i < rows; i++) {
      await press(GamepadButton.dpadDown);
    }
    pad(GamepadButton.a, down: true);
    await pumpFrames(tester, 30);
    expect(panel.open, isFalse);
    expect(game.isPaused, isFalse);
    expect(game.isReady, isTrue);
    expect(game.isFiring, isFalse);
    pad(GamepadButton.a, down: false);
    await press(GamepadButton.a);
    expect(game.isReady, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets("a gamepad's Back doesn't open Rock Storm's panel", (
    tester,
  ) async {
    await tester.pumpWidget(const RockStormApp(sound: false));
    await pumpFrames(tester, 30);
    final panel = SettingsDriver(tester);
    padPress(panel.game, GamepadButton.back);
    padRelease(panel.game, GamepadButton.back);
    await pumpFrames(tester, 10);
    expect(panel.open, isFalse);
    await tester.pumpWidget(const SizedBox());
  });

  // Not switched to Flame SVG: flame_svg games with random SVGs need a test
  // file of their own (see cache_knobs_test.dart).
  testWidgets('Revolute Pinball runs on its own, and the panel changes its '
      'settings', (tester) async {
    tester.view
      ..physicalSize = const Size(1000, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const RevolutePinballApp(sound: false));
    await pumpFrames(tester, 30);
    expect(find.byType(Widgetbook), findsNothing);
    final game = gameOf<RevolutePinballExample>(tester);
    expect(game.isLoaded, isTrue);
    expect(game.descendants().whereType<FpsTextComponent>(), isNotEmpty);
    expectBars(tester, 'Revolute Pinball', game);
    expect(game.pieces, isFalse);
    // The same game shows its pieces, and no cache settings without Flame
    // SVG.
    final panel = SettingsDriver(tester);
    await panel.tapGear();
    await pumpFrames(tester, 20);
    expect(panel.texts, contains('Pieces'));
    expect(panel.texts, isNot(contains('Cache mode')));
    await panel.tapRow('Pieces');
    await panel.tapDone();
    await pumpFrames(tester, 30);
    expect(gameOf<RevolutePinballExample>(tester), same(game));
    expect(game.pieces, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Tube Runner runs on its own, paused while the panel shows, '
      'which switches its renderer, going on from where it was', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(1000, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const TubeRunnerApp(sound: false));
    await pumpFrames(tester, 30);
    expect(find.byType(Widgetbook), findsNothing);
    final game = gameOf<TubeRunnerExample>(tester);
    expect(game.isLoaded, isTrue);
    expect(game.descendants().whereType<FpsTextComponent>(), isNotEmpty);
    expectBars(tester, 'Tube Runner', game);
    game.score = 1234;
    // Tube Runner draws no SVGs, so Flame SVG shows Flame.
    await pick(
      tester,
      'Flame',
      then: (panel) async {
        expect(game.isPaused, isTrue);
        final flown = game.runner.flown;
        await pumpFrames(tester, 30);
        expect(game.runner.flown, flown);
        await panel.pick('Tube', 'Diamond');
      },
    );
    final flameGame = gameOf<TubeRunnerExample>(tester);
    expect(flameGame, isNot(same(game)));
    expect(flameGame.isLoaded, isTrue);
    expect(flameGame.isPaused, isFalse);
    expect(flameGame.score, 1234);
    expect(flameGame.tube, same(Tubes.diamond));
    expectBars(tester, 'Tube Runner', flameGame, renderer: 'Flame');
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('Rock Storm runs on its own, square in landscape, paused while '
      'the panel shows, which switches its renderer, starting afresh', (
    tester,
  ) async {
    tester.view
      ..physicalSize = const Size(1000, 700)
      ..devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(const RockStormApp(sound: false));
    await pumpFrames(tester, 30);
    expect(find.byType(Widgetbook), findsNothing);
    final game = gameOf<RockStormExample>(tester);
    expect(game.isLoaded, isTrue);
    expect(game.sound, isFalse);
    expect(game.square, isTrue);
    expect(game.halfArena.x, game.halfArena.y);
    expectBars(tester, 'Rock Storm', game);
    // Rock Storm draws no SVGs, so Flame SVG shows Flame.
    await pick(
      tester,
      'Flame',
      then: (panel) async {
        expect(game.isPaused, isTrue);
        expect((panel.setting('Sound') as ToggleSetting).value, isFalse);
        await panel.tapRow('Square');
      },
    );
    final flameGame = gameOf<RockStormExample>(tester);
    expect(flameGame, isNot(same(game)));
    expect(flameGame.isLoaded, isTrue);
    expect(flameGame.isPaused, isFalse);
    expect(flameGame.sound, isFalse);
    expect(flameGame.square, isFalse);
    expect(flameGame.halfArena.x, greaterThan(flameGame.halfArena.y));
    expectBars(tester, 'Rock Storm', flameGame, renderer: 'Flame');
    await tester.pumpWidget(const SizedBox());
  });
}
