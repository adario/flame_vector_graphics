import 'package:flame_vector_graphics/commons/example_app.dart';
import 'package:flame_vector_graphics/commons/material.dart';
import 'package:flame_vector_graphics/stories/collision_detection/collision_detection.dart';
import 'package:flame_vector_graphics/stories/forge2d/forge2d.dart';
import 'package:flame_vector_graphics/stories/games/games.dart';
import 'package:flame_vector_graphics/stories/svg/svg.dart';
import 'package:widgetbook/widgetbook.dart';

/// Runs flame_vector_rasterizer's examples in a Widgetbook, as Flame does with
/// its own.
void main() {
  runApp(const FlameVectorGraphics());
}

class const FlameVectorGraphics({
  super.key,

  /// Widgetbook's first route, e.g. `/?path=svg/svg-renderers`.
  final String initialRoute = '/',
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    // Flutter's menus stay inside the safe area but can be as tall as the
    // app. Outside a SafeArea, the knobs' longer menus on a phone would end
    // below the screen, out of reach.
    return SafeArea(
      child: Widgetbook(
        appBuilder: (_, child) => ExampleApp(child: child),
        addons: [ViewportAddon(Viewports.all)],
        header: const FittedBox(
          fit: BoxFit.scaleDown,
          alignment: Alignment.centerLeft,
          child: Text(
            'Flame Vector Graphics',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
        ),
        home: const ExampleApp(
          child: Center(
            child: Text('Select an example in the navigation to try it out.'),
          ),
        ),
        enableLeafComponents: false,
        initialRoute: initialRoute,
        directories: [
          svgStories(),
          collisionDetectionStories(),
          forge2dStories(),
          gamesStories(),
        ],
      ),
    );
  }
}
