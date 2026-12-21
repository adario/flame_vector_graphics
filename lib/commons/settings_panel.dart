import 'dart:async';
import 'dart:math' as math;

import 'package:flame/components.dart';
import 'package:flame/events.dart';
import 'package:flame/game.dart';
import 'package:flame_gamepads/flame_gamepads.dart';
import 'package:flame_vector_graphics/commons/vector_font.dart';
import 'package:flame_vector_graphics/commons/vector_text_component.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:gamepads/gamepads.dart'
    show GamepadButton, Gamepads, NormalizedGamepadEvent;

/// A setting that the settings panel shows in a row: its [label] on the left
/// and its control on the right.
sealed class const Setting({required final String label});

/// A setting with one of [options], which the panel cycles through with an
/// arrow on each side of the value's [labelOf].
///
/// The panel skips the options for which [enabledOf] returns false.
class const ChoiceSetting<T extends Object>({
  required super.label,
  required final T value,
  required final List<T> options,
  required final String Function(T option) labelOf,
  required final ValueChanged<T> onChanged,
  final bool Function(T option)? enabledOf,
}) extends Setting {
  /// The options that the panel offers: the enabled ones, and [value].
  List<T> get offered => [
    for (final option in options)
      if (option == value || (enabledOf?.call(option) ?? true)) option,
  ];

  /// The label of the value.
  String get valueLabel => labelOf(value);

  /// The length of the longest option's label.
  int get longestLabel =>
      options.map((option) => labelOf(option).length).reduce(math.max);

  /// Changes the value to the offered option [steps] after it, going round.
  void step(int steps) {
    final offered = this.offered;
    onChanged(offered[(offered.indexOf(value) + steps) % offered.length]);
  }
}

/// A setting that is on or off, which the panel shows as a box with a cross
/// in it when on.
class const ToggleSetting({
  required super.label,
  required final bool value,
  required final ValueChanged<bool> onChanged,
}) extends Setting {
  /// Turns the setting off if on, and on if off.
  void flip() => onChanged(!value);
}

/// A setting with a value from [range]'s min to its max, which the panel
/// shows with two decimals, over a slider.
class const SliderSetting({
  required super.label,
  required final double value,
  required final ({double min, double max}) range,
  required final ValueChanged<double> onChanged,
}) extends Setting {
  /// How many steps of the arrow keys the slider has.
  static const steps = 30;

  /// Where the value is in [range], from 0 at its min to 1 at its max.
  double get fraction => (value - range.min) / (range.max - range.min);

  /// Changes the value to the one at [fraction] of [range], within it.
  void moveTo(double fraction) => onChanged(
    range.min + fraction.clamp(0.0, 1.0) * (range.max - range.min),
  );

  /// Changes the value by [count] of the arrow keys' [steps], to the nearest
  /// step.
  void step(int count) => moveTo(((fraction * steps).round() + count) / steps);

  /// The value as the panel shows it.
  String get text => value.toStringAsFixed(2);
}

/// A settings gear in its parent's top-right corner and, while it has
/// [settings], a panel of them over the rest of its parent.
///
/// It's a [Positioned] for a [Stack]. Without [settings], it takes only the
/// gear's corner, so that what is under it gets the other taps; a tap on the
/// gear calls [onOpen]. With [settings], it takes the whole stack: a tap on
/// the gear, outside the panel or on its Done button, or the Escape key,
/// calls [onClose]. The panel then has the keyboard focus, and gives it back
/// once it closes. With [gamepads], a gamepad drives it too: see
/// [SettingsGame.onGamepadEvent].
///
/// Flame components draw it all, its texts in `VectorFont`.
class const SettingsOverlay({
  required final List<Setting>? settings,
  required final VoidCallback onOpen,
  required final VoidCallback onClose,

  /// Whether a gamepad opens, drives and closes the panel.
  final bool gamepads = false,
  super.key,
}) extends StatefulWidget {
  @override
  State<SettingsOverlay> createState() => _SettingsOverlayState();
}

class _SettingsOverlayState() extends State<SettingsOverlay> {
  late final _game = SettingsGame(
    onOpen: () => widget.onOpen(),
    onClose: () => widget.onClose(),
    gamepads: widget.gamepads,
  )..settings = widget.settings;

  final _focusNode = FocusNode(debugLabel: 'Settings');

  @override
  void didUpdateWidget(SettingsOverlay oldWidget) {
    super.didUpdateWidget(oldWidget);
    final open = widget.settings != null;
    final wasOpen = oldWidget.settings != null;
    _game.settings = widget.settings;
    if (open && !wasOpen) {
      // Once the build lets the panel take the focus.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && widget.settings != null) {
          _focusNode.requestFocus();
        }
      });
    }
  }

  @override
  void dispose() {
    _focusNode.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final open = widget.settings != null;
    return Positioned(
      top: 0,
      right: 0,
      left: open ? 0 : null,
      bottom: open ? 0 : null,
      width: open ? null : SettingsGame.gearBox,
      height: open ? null : SettingsGame.gearBox,
      child: ExcludeFocus(
        excluding: !open,
        child: GameWidget(
          game: _game,
          focusNode: _focusNode,
          autofocus: false,
        ),
      ),
    );
  }
}

/// The game of a [SettingsOverlay].
///
/// While it has no [settings], it stops its loop once the panel is gone, so
/// that the gear costs nothing in the frames of the game under it.
class SettingsGame({
  required final VoidCallback onOpen,
  required final VoidCallback onClose,

  /// Whether a gamepad opens, drives and closes the panel.
  final bool gamepads = false,
}) extends FlameGame
    with PathComponents, FlamePathComponents, KeyboardEvents, GamepadCallbacks {
  /// The side of the square that the game takes in its parent's top-right
  /// corner while it has no settings.
  static const gearBox = 40.0;

  /// The color of the row that has the focus.
  static const accent = Color(0xFF40C4FF);

  /// The panel's largest cap height, in logical pixels.
  static const maxCapHeight = 14.0;

  static const _barrierColor = Color(0x8A000000);

  /// The panel's settings, or null while it's closed.
  List<Setting>? get settings => _settings;
  List<Setting>? _settings;

  set settings(List<Setting>? value) {
    // Still closed, as the app builds again while the game plays.
    if (value == null && _settings == null) {
      return;
    }
    if (value != null && _settings == null) {
      _focus = 0;
    }
    _settings = value;
    _closedFrames = 0;
    if (value != null && isPaused) {
      resumeEngine();
    }
    if (isLoaded) {
      _show();
    }
  }

  /// The index of the row that has the focus: a setting's, or the settings'
  /// count for the Done button.
  int get focus => _focus;
  var _focus = 0;

  set focus(int value) {
    _focus = value;
    _panel?.focus = value;
  }

  late final _gear = _Gear();
  _Barrier? _barrier;
  _Panel? _panel;

  /// How many frames the loop has run since the panel closed.
  var _closedFrames = 0;

  /// The gear's center, in the game's coordinates.
  @visibleForTesting
  Vector2 get gearCenter => _gear.absoluteCenter;

  /// The center of the panel's row with [label], or of its Done button for
  /// null, in the game's coordinates.
  @visibleForTesting
  Vector2 centerOf(String? label) {
    final panel = _panel!;
    if (label == null) {
      return panel._done.absoluteCenter;
    }
    return panel._rows
        .firstWhere((row) => row._setting.label == label)
        .absoluteCenter;
  }

  /// The point at [fraction] along the slider of the row with [label], in the
  /// game's coordinates.
  @visibleForTesting
  Vector2 sliderPoint(String label, double fraction) {
    final row = _panel!._rows.firstWhere(
      (row) => row._setting.label == label,
    );
    return row.absolutePositionOf(
      Vector2(fraction * row.size.x, _SettingRow._trackY),
    );
  }

  @override
  Color backgroundColor() => const Color(0x00000000);

  @override
  Future<void> onLoad() async {
    add(_gear);
    _show();
  }

  @override
  void onGameResize(Vector2 size) {
    super.onGameResize(size);
    _gear.position.setValues(size.x - gearBox / 2, gearBox / 2);
    _barrier?.size.setFrom(size);
  }

  @override
  void update(double dt) {
    super.update(dt);
    // The panel's components go in the update after it closes.
    if (_settings == null && ++_closedFrames > 2) {
      pauseEngine();
    }
  }

  /// Shows the panel of [settings], or removes it without settings.
  ///
  /// A panel with the same rows as the shown one only updates their values,
  /// so that a slider keeps its drag.
  void _show() {
    final settings = _settings;
    if (settings == null) {
      _barrier?.removeFromParent();
      _panel?.removeFromParent();
      _barrier = null;
      _panel = null;
      return;
    }
    final shown = _panel;
    if (shown != null && shown.fits(settings)) {
      shown.refresh(settings);
      return;
    }
    shown?.removeFromParent();
    _focus = math.min(_focus, settings.length);
    if (_barrier == null) {
      add(_barrier = _Barrier()..size.setFrom(size));
    }
    add(_panel = _Panel(settings));
  }

  @override
  KeyEventResult onKeyEvent(
    KeyEvent event,
    Set<LogicalKeyboardKey> keysPressed,
  ) {
    final settings = _settings;
    if (settings == null) {
      return KeyEventResult.ignored;
    }
    if (event is! KeyDownEvent && event is! KeyRepeatEvent) {
      return KeyEventResult.handled;
    }
    final key = event.logicalKey;
    final _PanelInput input;
    if (key == LogicalKeyboardKey.arrowUp) {
      input = _PanelInput.up;
    } else if (key == LogicalKeyboardKey.arrowDown) {
      input = _PanelInput.down;
    } else if (key == LogicalKeyboardKey.arrowLeft) {
      input = _PanelInput.left;
    } else if (key == LogicalKeyboardKey.arrowRight) {
      input = _PanelInput.right;
    } else if (key == LogicalKeyboardKey.enter ||
        key == LogicalKeyboardKey.numpadEnter ||
        key == LogicalKeyboardKey.space) {
      input = _PanelInput.select;
    } else if (key == LogicalKeyboardKey.escape) {
      input = _PanelInput.close;
    } else {
      return KeyEventResult.ignored;
    }
    _apply(settings, input);
    return KeyEventResult.handled;
  }

  /// The gamepad buttons that are down, from all the gamepads together, so
  /// that only a button's press acts, and not the events that repeat it.
  final _padDown = <GamepadButton>{};

  StreamSubscription<void>? _padDisconnections;

  @override
  void onMount() {
    super.onMount();
    if (gamepads) {
      // A disconnected gamepad's releases won't come.
      _padDisconnections = Gamepads.onDisconnected.listen(
        (_) => _padDown.clear(),
      );
    }
  }

  @override
  void onRemove() {
    _padDisconnections?.cancel();
    _padDisconnections = null;
    super.onRemove();
  }

  /// Handles a gamepad's [event], with [gamepads].
  ///
  /// While the panel is closed, Back (View, Select or Share on some
  /// gamepads) calls [onOpen]. While it shows, the d-pad does what the arrow
  /// keys do, A what Enter does, and B or Back what Escape does.
  @override
  void onGamepadEvent(NormalizedGamepadEvent event) {
    super.onGamepadEvent(event);
    final button = event.button;
    if (!gamepads || button == null) {
      return;
    }
    if (event.value < 0.5) {
      _padDown.remove(button);
      return;
    }
    if (!_padDown.add(button)) {
      return;
    }
    final settings = _settings;
    if (settings == null) {
      if (button == GamepadButton.back) {
        onOpen();
      }
      return;
    }
    final input = switch (button) {
      GamepadButton.dpadUp => _PanelInput.up,
      GamepadButton.dpadDown => _PanelInput.down,
      GamepadButton.dpadLeft => _PanelInput.left,
      GamepadButton.dpadRight => _PanelInput.right,
      GamepadButton.a => _PanelInput.select,
      GamepadButton.b || GamepadButton.back => _PanelInput.close,
      _ => null,
    };
    if (input != null) {
      _apply(settings, input);
    }
  }

  /// Applies [input] to the open panel of [settings]: up and down move the
  /// focus through the rows and the Done button, left and right change the
  /// focused setting, select changes it as a tap does, or closes the panel on
  /// Done, and close closes it.
  void _apply(List<Setting> settings, _PanelInput input) {
    final setting = _focus < settings.length ? settings[_focus] : null;
    switch (input) {
      case _PanelInput.up:
        focus = math.max(_focus - 1, 0);
      case _PanelInput.down:
        focus = math.min(_focus + 1, settings.length);
      case _PanelInput.left:
        _change(setting, -1);
      case _PanelInput.right:
        _change(setting, 1);
      case _PanelInput.select:
        if (setting == null) {
          onClose();
        } else if (setting is! SliderSetting) {
          _change(setting, 1);
        }
      case _PanelInput.close:
        onClose();
    }
  }

  /// Changes [setting] one step in [direction]: to the next or previous
  /// option, on or off, or along its slider.
  void _change(Setting? setting, int direction) {
    switch (setting) {
      case null:
        break;
      case ChoiceSetting():
        setting.step(direction);
      case ToggleSetting():
        setting.flip();
      case SliderSetting():
        setting.step(direction);
    }
  }
}

/// What a key or a gamepad's button does in the open panel: see
/// [SettingsGame._apply].
enum _PanelInput() {
  up,
  down,
  left,
  right,
  select,
  close,
}

/// The panel's sizes, in the font's units: its cap height is 6.
const _cap = VectorFont.capHeight;
const _pad = 8.0;
const _titleGap = 8.0;
const _rowHeight = 14.0;
const _labelGap = 12.0;
const _doneGap = 6.0;

/// The top of a text in the middle of a row.
const _textTop = (_rowHeight - _cap) / 2;

/// The margins of the Done button's frame around its text.
const _doneMargin = (x: 4.0, y: 3.0);

/// Returns a paint for the panel's lines, as wide as the font's strokes.
Paint _linePaint() => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = VectorFont.stroke
  ..strokeCap = StrokeCap.square
  ..color = const Color(0xFFFFFFFF);

/// Returns a component of [game]'s renderer that draws [path] with [paint]
/// where the path is.
PathComponent _shape(SettingsGame game, Path path, Paint paint) {
  final bounds = path.getBounds();
  return game.pathComponent(
    path,
    paint,
    position: Vector2(bounds.left, bounds.top),
  );
}

/// Tints [shape] with the accent color if [focused], and clears its tint
/// otherwise.
void _tintShape(PathComponent shape, {required bool focused}) {
  if (focused) {
    shape.tint(SettingsGame.accent);
  } else {
    shape.paint.colorFilter = null;
  }
}

/// The gear, centered on its position, which opens and closes the panel.
class _Gear()
    extends PositionComponent
    with TapCallbacks, HasGameRef<SettingsGame> {
  this : super(size: Vector2.all(32), anchor: Anchor.center, priority: 2);

  @override
  Future<void> onLoad() async {
    add(RectangleComponent(size: size, paint: Paint()..color = _backColor));
    final path = Path();
    const teeth = 8;
    const center = Offset(16, 16);
    final points = <Offset>[];
    for (var i = 0; i < teeth; i++) {
      final angle = i * 2 * math.pi / teeth;
      // Each tooth's corners, at turns of a tooth's angle around its middle.
      for (final corner in const [
        (radius: 7.5, turn: -0.24),
        (radius: 10.0, turn: -0.14),
        (radius: 10.0, turn: 0.14),
        (radius: 7.5, turn: 0.24),
      ]) {
        points.add(
          center +
              Offset.fromDirection(
                angle + corner.turn * 2 * math.pi / teeth,
                corner.radius,
              ),
        );
      }
    }
    path
      ..addPolygon(points, true)
      ..addOval(Rect.fromCircle(center: center, radius: 3.5));
    add(
      _shape(
        gameRef,
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.5
          ..strokeJoin = StrokeJoin.round
          ..color = const Color(0xFFFFFFFF),
      ),
    );
  }

  static const _backColor = Color(0x8A000000);

  @override
  void onTapUp(TapUpEvent event) {
    if (gameRef.settings == null) {
      gameRef.onOpen();
    } else {
      gameRef.onClose();
    }
  }
}

/// The dimmed game under the panel, where a tap closes it.
class _Barrier()
    extends RectangleComponent
    with TapCallbacks, HasGameRef<SettingsGame> {
  this : super(paint: Paint()..color = SettingsGame._barrierColor);

  @override
  void onTapUp(TapUpEvent event) => gameRef.onClose();
}

/// The panel: a title, a row per setting and a Done button in a frame, in the
/// font's units, scaled to fit its game.
class _Panel(List<Setting> settings)
    extends PositionComponent
    with TapCallbacks, HasGameRef<SettingsGame> {
  this : super(anchor: Anchor.center, priority: 1);

  final _rows = <_SettingRow>[];
  late final _done = _DoneButton(index: _settings.length);
  final List<Setting> _settings = settings;

  /// Whether [settings] have the same rows as the panel's.
  bool fits(List<Setting> settings) {
    if (settings.length != _settings.length) {
      return false;
    }
    for (final (i, setting) in settings.indexed) {
      final shown = _settings[i];
      if (setting.runtimeType != shown.runtimeType ||
          setting.label != shown.label) {
        return false;
      }
    }
    return true;
  }

  /// Shows the values of [settings], which [fits] the panel's rows.
  void refresh(List<Setting> settings) {
    for (final (i, row) in _rows.indexed) {
      row.setting = settings[i];
    }
  }

  /// Highlights the row at [index], or the Done button for the settings'
  /// count.
  set focus(int index) {
    for (final (i, row) in _rows.indexed) {
      row.focused = i == index;
    }
    _done.focused = index == _settings.length;
  }

  /// Lays the panel out, and sets its size.
  ///
  /// Each control is as wide as its widest value, so that the panel keeps its
  /// size as the values change.
  @override
  Future<void> onLoad() async {
    var labelWidth = 0.0;
    var controlWidth = 0.0;
    for (final setting in _settings) {
      labelWidth = math.max(labelWidth, VectorFont.widthOf(setting.label));
      controlWidth = math.max(
        controlWidth,
        _SettingRow.controlWidthOf(setting),
      );
    }
    final innerWidth = [
      labelWidth + _labelGap + controlWidth,
      VectorFont.widthOf(_title),
      _DoneButton.frameWidth,
    ].reduce(math.max);
    var y = _pad + _cap + _titleGap;
    for (final (i, setting) in _settings.indexed) {
      final row = _SettingRow(
        index: i,
        setting: setting,
        width: innerWidth,
        controlWidth: _SettingRow.controlWidthOf(setting),
      )..position.setValues(_pad, y);
      _rows.add(row);
      y += row.size.y;
    }
    y += _doneGap;
    _done.position.setValues(_pad + innerWidth / 2, y + _rowHeight / 2);
    size.setValues(innerWidth + 2 * _pad, y + _rowHeight + _pad);
    addAll([
      RectangleComponent(
        size: size,
        paint: Paint()..color = const Color(0xCC000000),
        // Under the texts, whose priority is -1.
        priority: -2,
      ),
      _shape(
        gameRef,
        Path()..addRect(Offset.zero & size.toSize()),
        _linePaint(),
      ),
      VectorTextComponent(
        capHeight: _cap,
        text: _title,
        position: Vector2(size.x / 2, _pad),
        anchor: Anchor.topCenter,
      ),
      ..._rows,
      _done,
    ]);
    focus = gameRef.focus;
  }

  static const _title = 'SETTINGS';

  /// Scales the panel to fit [gameSize], and centers it there.
  ///
  /// Flame calls this when the panel mounts, once it's loaded and sized, and
  /// each time the game's size changes.
  ///
  /// It leaves the gear's height free above and below, and doesn't grow its
  /// cap height past [SettingsGame.maxCapHeight].
  @override
  void onGameResize(Vector2 gameSize) {
    super.onGameResize(gameSize);
    if (!isLoaded) {
      // Fitted once it mounts.
      return;
    }
    final scale = [
      SettingsGame.maxCapHeight / _cap,
      (gameSize.x - 16) / size.x,
      (gameSize.y - 2 * SettingsGame.gearBox) / size.y,
    ].reduce(math.min);
    this.scale.setAll(math.max(scale, 0.01));
    position.setValues(gameSize.x / 2, gameSize.y / 2);
  }

  /// Takes the taps between the rows, so that they don't close the panel.
  @override
  void onTapUp(TapUpEvent event) {}
}

/// A row of the panel: a setting's label, and its control on the right.
///
/// A slider's row has the slider on a second line, under the value.
class _SettingRow({
  required final int index,
  required Setting setting,
  required double width,
  required final double controlWidth,
}) extends PositionComponent
    with TapCallbacks, DragCallbacks, HasGameRef<SettingsGame> {
  this
    : super(
        size: Vector2(
          width,
          (setting is SliderSetting ? 2 : 1) * _rowHeight,
        ),
      );

  /// Returns the width of [setting]'s control, as wide as its widest value.
  static double controlWidthOf(Setting setting) => switch (setting) {
    ChoiceSetting() => VectorFont.widthOf('< ${'W' * setting.longestLabel} >'),
    ToggleSetting() => _cap,
    SliderSetting() => VectorFont.widthOf(
      '0' *
          math.max(
            setting.range.min.toStringAsFixed(2).length,
            setting.range.max.toStringAsFixed(2).length,
          ),
    ),
  };

  Setting _setting = setting;

  set setting(Setting value) {
    _setting = value;
    if (isLoaded) {
      _showValue();
    }
  }

  late final _label = VectorTextComponent(
    capHeight: _cap,
    text: _setting.label,
    position: Vector2(0, _textTop),
  );

  /// The value's text: a choice's option, or a slider's value.
  VectorTextComponent? _value;

  /// The texts and shapes that the row's focus tints.
  final _texts = <VectorTextComponent>[];
  final _shapes = <PathComponent>[];

  /// A toggle's cross, or a slider's knob.
  PathComponent? _mark;

  @override
  Future<void> onLoad() async {
    _texts.add(_label);
    final right = size.x;
    switch (_setting) {
      case ChoiceSetting():
        _texts.addAll([
          VectorTextComponent(
            capHeight: _cap,
            text: '<',
            position: Vector2(right - controlWidth, _textTop),
          ),
          VectorTextComponent(
            capHeight: _cap,
            text: '>',
            position: Vector2(right, _textTop),
            anchor: Anchor.topRight,
          ),
          _value = VectorTextComponent(
            capHeight: _cap,
            position: Vector2(right - controlWidth / 2, _textTop),
            anchor: Anchor.topCenter,
          ),
        ]);
      case ToggleSetting():
        final box = Rect.fromLTWH(right - _cap, _textTop, _cap, _cap);
        _shapes.addAll([
          _shape(gameRef, Path()..addRect(box), _linePaint()),
          _mark = _shape(
            gameRef,
            Path()
              ..moveTo(box.left + 1.5, box.top + 1.5)
              ..lineTo(box.right - 1.5, box.bottom - 1.5)
              ..moveTo(box.right - 1.5, box.top + 1.5)
              ..lineTo(box.left + 1.5, box.bottom - 1.5),
            _linePaint(),
          ),
        ]);
      case SliderSetting():
        _texts.add(
          _value = VectorTextComponent(
            capHeight: _cap,
            position: Vector2(right, _textTop),
            anchor: Anchor.topRight,
          ),
        );
        _shapes.addAll([
          _shape(
            gameRef,
            Path()
              ..moveTo(0, _trackY)
              ..lineTo(right, _trackY),
            _linePaint(),
          ),
          _mark = gameRef.pathComponent(
            Path()..addOval(
              Rect.fromCircle(center: Offset.zero, radius: _knobRadius),
            ),
            Paint()..color = const Color(0xFFFFFFFF),
            anchor: Anchor.center,
          ),
        ]);
    }
    addAll([..._texts, ..._shapes]);
    _showValue();
    focused = _focused;
  }

  /// The slider's line, in the middle of the row's second line.
  static const _trackY = _rowHeight * 1.5;
  static const _knobRadius = 2.5;

  /// Shows the setting's value in the control.
  void _showValue() {
    switch (_setting) {
      case final ChoiceSetting<Object> setting:
        _value?.text = setting.valueLabel;
      case final ToggleSetting setting:
        _mark?.opacity = setting.value ? 1 : 0;
      case final SliderSetting setting:
        _value?.text = setting.text;
        _mark?.position.setValues(setting.fraction * size.x, _trackY);
    }
  }

  /// Whether the row has the focus, which tints it with the accent color.
  bool get focused => _focused;
  var _focused = false;

  set focused(bool value) {
    _focused = value;
    for (final text in _texts) {
      text.tint = value ? SettingsGame.accent : null;
    }
    for (final shape in _shapes) {
      _tintShape(shape, focused: value);
    }
  }

  /// Changes the setting: a tap on a choice's left arrow, or on the left half
  /// of its value, picks the previous option, and a tap elsewhere on the row
  /// the next one; a tap flips a toggle; a tap on a slider's line moves it
  /// there.
  @override
  void onTapUp(TapUpEvent event) {
    gameRef.focus = index;
    final local = event.localPosition;
    switch (_setting) {
      case final ChoiceSetting<Object> setting:
        final previous =
            local.x >= size.x - controlWidth &&
            local.x < size.x - controlWidth / 2;
        setting.step(previous ? -1 : 1);
      case final ToggleSetting setting:
        setting.flip();
      case final SliderSetting setting:
        if (local.y >= _rowHeight) {
          setting.moveTo(local.x / size.x);
        }
    }
  }

  /// A slider's row reaches a knob's width past each end of its line, so
  /// that the whole knob takes taps and drags at either end.
  @override
  bool containsLocalPoint(Vector2 point) {
    if (_setting is! SliderSetting) {
      return super.containsLocalPoint(point);
    }
    const reach = 2 * _knobRadius;
    return point.x >= -reach &&
        point.x <= size.x + reach &&
        point.y >= 0 &&
        point.y <= size.y;
  }

  /// Whether the drag started on a slider's line, which it then moves.
  var _sliding = false;

  @override
  void onDragStart(DragStartEvent event) {
    super.onDragStart(event);
    gameRef.focus = index;
    _sliding = _setting is SliderSetting && event.localPosition.y >= _rowHeight;
  }

  @override
  void onDragUpdate(DragUpdateEvent event) {
    if (_setting case final SliderSetting setting when _sliding) {
      setting.moveTo(event.localEndPosition.x / size.x);
    }
  }

  @override
  void onDragEnd(DragEndEvent event) {
    super.onDragEnd(event);
    _sliding = false;
  }
}

/// The Done button, centered on its position, which closes the panel.
class _DoneButton({required final int index})
    extends PositionComponent
    with TapCallbacks, HasGameRef<SettingsGame> {
  this
    : super(
        size: Vector2(frameWidth, _cap + 2 * _doneMargin.y),
        anchor: Anchor.center,
      );

  static const _text = 'DONE';

  /// The width of the button's frame.
  static final frameWidth = VectorFont.widthOf(_text) + 2 * _doneMargin.x;

  late final _label = VectorTextComponent(
    capHeight: _cap,
    text: _text,
    position: Vector2(size.x / 2, _doneMargin.y),
    anchor: Anchor.topCenter,
  );

  late final _frame = _shape(
    gameRef,
    Path()..addRect(Offset.zero & size.toSize()),
    _linePaint(),
  );

  @override
  Future<void> onLoad() async {
    addAll([_label, _frame]);
    focused = _focused;
  }

  var _focused = false;

  set focused(bool value) {
    _focused = value;
    if (isLoaded) {
      _label.tint = value ? SettingsGame.accent : null;
      _tintShape(_frame, focused: value);
    }
  }

  @override
  void onTapUp(TapUpEvent event) {
    gameRef.focus = index;
    gameRef.onClose();
  }
}
