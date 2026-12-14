import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame_vector_graphics/commons/settings_panel.dart';
import 'package:flame_vector_graphics/commons/vector_text_component.dart';
import 'package:flutter_test/flutter_test.dart';

/// Pumps [frames] frames of 16 milliseconds: the settings panel's game never
/// settles while it shows.
Future<void> pumpFrames(WidgetTester tester, int frames) async {
  for (var i = 0; i < frames; i++) {
    await tester.pump(const Duration(milliseconds: 16));
  }
}

/// Drives the settings panel of a standalone game in a widget test, by
/// tapping and dragging its components.
extension type SettingsDriver(WidgetTester tester) {
  static final _finder = find.byWidgetPredicate(
    (widget) => widget is GameWidget<SettingsGame>,
  );

  /// The panel's game.
  SettingsGame get game =>
      tester.widget<GameWidget<SettingsGame>>(_finder).game!;

  /// Whether the panel shows.
  bool get open => game.settings != null;

  /// Returns [point] in the game's coordinates as a global position.
  Offset globalOf(Vector2 point) =>
      tester.getTopLeft(_finder) + Offset(point.x, point.y);

  /// Taps the gear, which opens or closes the panel.
  Future<void> tapGear() async {
    await tester.tapAt(globalOf(game.gearCenter));
    await pumpFrames(tester, 10);
  }

  /// Taps the middle of the row with [label].
  ///
  /// That moves a choice to its next option, and flips a toggle.
  Future<void> tapRow(String label) async {
    await tester.tapAt(globalOf(game.centerOf(label)));
    await pumpFrames(tester, 10);
  }

  /// Taps the Done button, which closes the panel.
  Future<void> tapDone() async {
    await tester.tapAt(globalOf(game.centerOf(null)));
    await pumpFrames(tester, 10);
  }

  /// Drags the slider of the row with [label] from [from] to [to], as
  /// fractions of its length.
  Future<void> drag(String label, double from, double to) async {
    final start = globalOf(game.sliderPoint(label, from));
    await tester.dragFrom(start, globalOf(game.sliderPoint(label, to)) - start);
    await pumpFrames(tester, 10);
  }

  /// The setting of the row with [label].
  Setting setting(String label) =>
      game.settings!.firstWhere((setting) => setting.label == label);

  /// The texts that the panel draws: those with a glyph for each character
  /// but spaces.
  List<String> get texts => [
    for (final text in game.descendants().whereType<VectorTextComponent>())
      if (text.children.whereType<PathComponent>().length ==
          text.text.replaceAll(' ', '').length)
        text.text,
  ];

  /// Taps the row with [label], a choice, until it shows [text]: at most once
  /// per option.
  Future<void> pick(String label, String text) async {
    final setting = this.setting(label) as ChoiceSetting;
    for (var i = 0; i < setting.options.length; i++) {
      if (texts.contains(text)) {
        return;
      }
      await tapRow(label);
    }
    expect(texts, contains(text));
  }
}
