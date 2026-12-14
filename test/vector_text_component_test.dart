import 'package:flame/components.dart';
import 'package:flame/game.dart';
import 'package:flame_vector_graphics/commons/vector_text_component.dart';
import 'package:flutter_test/flutter_test.dart';

/// A game whose texts draw with Flame's path components.
class _Game() extends FlameGame with PathComponents, FlamePathComponents;

/// A component that sets its text's text right after adding it, while the
/// text loads.
class _Holder() extends PositionComponent {
  final text = VectorTextComponent(capHeight: 6);

  @override
  Future<void> onLoad() async {
    add(text);
    text.text = 'AB';
  }
}

void main() {
  testWidgets('a text set while it loads draws its glyphs', (tester) async {
    final game = _Game();
    await tester.pumpWidget(GameWidget(game: game));
    await tester.pump();
    final holder = _Holder();
    game.add(holder);
    for (var i = 0; i < 5; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(holder.text.isLoaded, isTrue);
    expect(holder.text.children.whereType<PathComponent>(), hasLength(2));
  });
}
