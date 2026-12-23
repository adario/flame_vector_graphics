# flame_vector_graphics

[flame_vector_rasterizer](https://github.com/flame-engine/flame/tree/main/packages/flame_vector_rasterizer)'s
example app. It shows flame_vector_rasterizer's SVGs next to flame_svg's, in a
[Widgetbook](https://pub.dev/packages/widgetbook) laid out as Flame's own examples are. Run it with
`flutter run -d <macos | chrome | iPhone/Android ID | Simulator/emulator ID | linux | windows>`. On an iPhone, pick your development
team in Xcode first (Runner ▸ Signing & Capabilities), as the project has none. Try it on the web:
https://adario.github.io/flame_vector_graphics/ (drawn with the canvas renderer, the only one there).

On Linux, the app's sounds go through flame_audio's audioplayers_linux, which builds against GStreamer. On Debian or
Ubuntu, install its headers first: `sudo apt install libgstreamer1.0-dev libgstreamer-plugins-base1.0-dev`. Playing the
sounds also needs `gstreamer1.0-plugins-base` and `gstreamer1.0-plugins-good`, for its WAV parser, which most desktops
already have. The Linux container of the archived rasterizer_flutter,
[`archived/tool/linux/`](https://github.com/adario/rasterizer_flutter/tree/main/archived/tool/linux), installs all four.

On Windows, building needs Visual Studio's "Desktop development with C++" workload, and Developer Mode on, for the
symlinks Flutter makes to the app's plugins: see Flutter's
[Windows setup](https://docs.flutter.dev/platform-integration/windows/setup).

The example runs on Flame's main branch: flame 2.0.0-dev, flame_audio 2.13.0-dev, flame_svg 3.0.0-dev and
flame_forge2d 0.21.0-dev, through the dependency overrides in its `pubspec.yaml`, as Flame's examples do; It gets
[vector_rasterizer](https://pub.dev/packages/vector_rasterizer) from pub.dev. On web, flame_vector_rasterizer draws with
the canvas renderer.

## Games on their own

Four games also run on their own, outside the Widgetbook and without the status bar. A settings gear in the top right
corner opens a panel with the renderer and the game's knobs, except Zoom and Speed, which Flame components draw in the
games' vector font. The game pauses while the panel shows, and goes on with the new settings once it closes. Release
builds don't show the FPS. Tube Shooter and Tube Runner also play with a gamepad, through `flame_gamepads`: its Back
button opens their panel, its d-pad moves through the rows and changes them, A selects, and B or Back closes it.

- [Tube Shooter](doc/tube_shooter.md): `flutter run -t lib/main_tube_shooter.dart`.
- [Revolute Pinball](doc/revolute_pinball.md): `flutter run -t lib/main_revolute_pinball.dart`. On a desktop or in a desktop
  browser, in landscape, its Square setting, off at first, narrows the table to the window's height.
- Tube Runner: `flutter run -t lib/main_tube_runner.dart`. It's a prototype of an endless runner on Tube Shooter's
  tubes, which only runs on its own.
- [Rock Storm](doc/rock_storm.md): `flutter run -t lib/main_rock_storm.dart`. Its panel has no glow setting: the glow
  stays on.

`tool/build_standalone.py` builds one of them for Android (an APK), iOS, macOS or the web, in debug, profile or release
mode, and opens the folder with the built app once it's done. For instance:

```sh
python3 -I tool/build_standalone.py tube_shooter android release
```

Arguments after `--` go to `flutter build`, such as `-- --no-codesign`. On Android, iOS and macOS, the game gets its own
app id, name and icon, so it installs beside the example, and its file is named after it, such as
`TubeShooter-release.apk` or `TubeShooter.app`. `tool/make_icons.py` makes the icons. On Android, the script passes
`--android-project-arg standalone=tube_shooter` (`android/app/build.gradle.kts`) and renames the APK. On iOS and macOS,
it sets the `APP_ID_SUFFIX`, `APP_DISPLAY_NAME`, `APP_FILE_NAME` and `APP_ICON_NAME` build settings, as `FLUTTER_XCODE_`
environment variables, over the defaults in `ios/Flutter/*.xcconfig` and `macos/Runner/Configs/AppInfo.xcconfig`.

Its options:

- **`--bundle-id com.example.tubeShooter`**, on iOS and macOS, replaces the whole bundle id (`APP_BUNDLE_ID`).
- **`--team-id ABCDE12345`**, on iOS and macOS, gives the development team that signs the app (`APP_TEAM_ID`). Without
  a team, iOS builds take the one that flutter finds, and macOS builds are signed to run locally. With one, macOS builds
  are signed with its Apple Development identity (`APP_SIGN_IDENTITY`). These settings apply only to the Runner target:
  `PRODUCT_BUNDLE_IDENTIFIER`, `DEVELOPMENT_TEAM` or `PRODUCT_NAME` set on the command line would also change the
  plugins' Swift package targets.
- **`--archive`**, in profile or release mode, makes an iOS or macOS build an Xcode archive instead, such as
  `build/macos/archive/TubeShooter.xcarchive`, to open later in Xcode's Organizer to notarize or distribute the app. On
  iOS, `flutter build ipa` makes it, and also tries an App Store IPA in `build/ios/ipa` (none with `-- --no-codesign`).
  On macOS, which flutter doesn't archive, `xcodebuild archive` makes it, once `flutter build macos --config-only` has
  set the project up for the game. It uses the same build settings, plus the Hardened Runtime that notarization needs
  (`APP_HARDENED_RUNTIME`, off in other builds).
- **`--speed 0.8`**, for Tube Shooter and Tube Runner, makes the game run at that speed instead of 1, above 0 and up
  to 2, as the Widgetbook's Speed does. It passes `--dart-define=SPEED=0.8`, which `flutter run` takes too.
- **`--install <device>`**, on Android and iOS without `--archive`, installs the app on a device, given by its id or
  name as `flutter devices` lists them, before the folder opens.

## Use cases

The Widgetbook groups its use cases as Flame's examples do. Each one has a page of its own:

- Svg ▸ [Svg Renderers](doc/svg_renderers.md): a ring of rotating SVGs, to compare the renderers;
- Svg ▸ [Collidable Svgs](doc/collidable_svgs.md): SVGs that bounce off each other and the walls;
- Collision Detection ▸ [Multiple Shapes](doc/multiple_shapes.md): SVG shapes, or their outlines as paths, tinted on
  collisions;
- Forge2D ▸ [Revolute Joint Svgs](doc/revolute_joint_svgs.md): balls and SVG bodies that fall into a turning wheel;
- Games ▸ [Svg Shooter](doc/svg_shooter.md): a vertical shooter with SVG sprites;
- Games ▸ [Tube Shooter](doc/tube_shooter.md): a tube shooter in vector lines;
- Games ▸ [Revolute Pinball](doc/revolute_pinball.md): a pinball with Revolute Joint Svgs' bodies;
- Games ▸ [Rock Storm](doc/rock_storm.md): a vector game with Forge2D physics, made to show the mesh renderer.

## Shared knobs and SVGs

Every use case has a Renderer knob (see [Svg Renderers](doc/svg_renderers.md)) and a status bar under the game. They
also share these knobs:

- **Zoom**: the camera's zoom, from 1× to 5×.
- **Speed**: the game's speed, from 0, which stands still, to 2×.
- **Cache mode** and **Cache size**: flame_svg's image cache, shown with Flame SVG only. Tube Shooter, which draws no
  SVGs, doesn't have them.

Zoom and Speed are continuous sliders, which show their values to two decimals. A new renderer makes a new game, which
goes on from where the old one was. So does a new cache, except in Svg Renderers, which loads its SVG again in the
running game. The other knobs change the running game.

The use cases other than Svg Renderers, Svg Shooter and Tube Shooter pick their SVGs at random from 13 of the 27
(`randomSvgNames`, in `commons/svg_renderers.dart`). They leave out:

- setup_merge and recycle_merge, which pair with setup and recycle in Svg Renderers;
- prism and spaceship_2, which only Svg Renderers shows;
- Svg Shooter's rocket_ship, missile, spaceship_game and wireframes (`wireframe/`);
- tiger, until the cost of its hitboxes and Box2D pieces is measured;
- android, which doesn't suit collisions.

Collidable Svgs and Revolute Joint Svgs follow [flame_path_shapes](https://github.com/adario/flame_path_shapes), a Flame
examples app with path shapes, which isn't part of Flame. Multiple Shapes follows Flame's own
[`MultipleShapesExample`](https://github.com/flame-engine/flame/blob/main/examples/lib/stories/collision_detection/multiple_shapes_example.dart).

## Tests

`flutter test` runs the unit tests, in `test/`:

- `example_test.dart`: the Widgetbook builds, and each use case's knobs fit in its sheet and side panel, in windows of
  several widths. Knobs show only where they apply, and the Renderer knob's GPU entries are inactive without Impeller.
  The Svg Renderers game loads with each renderer, and its knobs change it in place.
- `cache_knobs_test.dart`: the other use cases' flame_svg knobs show only with Flame SVG, and in Multiple Shapes only
  with SVGs. It's a file of its own, because these games load random SVGs with flame_svg, whose loads the tests in a
  file share.
- `status_bar_test.dart`: the status bar keeps the game's size, leaves blank the times it has no frames for, and shows
  one flame_svg cache total for all the SVGs.
- `removed_while_loading_test.dart`: a game removed while it loads stops loading.
- `game_story_test.dart`: a new renderer or cache goes on from a snapshot of the old game, and the game pauses while
  its ticker is off.
- `standalone_game_test.dart` and `standalone_test.dart`: the games that run on their own, and their settings panel,
  which `settings_panel_driver.dart` taps and drags.
- `collidable_test.dart`, `multiple_shapes_test.dart`, `forge2d_test.dart`, `svg_shooter_test.dart`,
  `tube_shooter_test.dart`, `tube_shooter_run_test.dart` (Tube Shooter's flights down Tube Runner's tube),
  `tube_runner_test.dart` and `revolute_pinball_test.dart`: each game loads with each renderer, follows its rules, and
  goes on from where it was with a new renderer. The tube games' gamepad tests send the events that
  `gamepad_input.dart` makes, as there's no gamepad in a test.
- `rock_storm_test.dart`: Rock Storm loads with Flame and the mesh entry, starts and plays its first wave, splits and
  shatters its rocks, and ends and starts again after its lives.
- `vector_font_test.dart`: the vector font's glyphs stay within its grid, and none has a join sharper than 60°.
- `vector_text_component_test.dart`: a vector text whose text is set while it loads draws its glyphs.

The integration tests, in `integration_test/`, run on a device, with
`flutter test integration_test/<file> -d <macos | an iPhone's UDID | emulator-5554>`:

- `knobs_test.dart`, on a phone: the Svg menu reaches its last SVG, above the system's bars. The app sits in the safe
  area, because Flutter's menus can be as tall as the screen, but are placed in its safe area. The Renderer knob's GPU
  entries are active where their renderers are supported, and then show the graphics API, such as Metal (mesh). The
  knob picks the first active one, but keeps the Canvas of a link. Tube Shooter's Glow knob shows with the first
  active renderer.
- `renderers_test.dart`: each renderer draws all 27 SVGs, every other one faded, with 100 in the ring, and
  flame_vector_rasterizer draws them in one run. Then the test changes the other knobs in place, and switches between
  renderers.
- `collidable_test.dart`: Collidable Svgs with each renderer, with 4 and 50 SVGs, for about two seconds.
  flame_vector_rasterizer draws them in one run, and they stay in the arena.
- `multiple_shapes_test.dart`: Multiple Shapes with each renderer and both kinds of shapes, 15 of them, for about two
  seconds. flame_vector_rasterizer draws them in one run while some are tinted.
- `forge2d_test.dart`: Revolute Joint Svgs with each renderer. Three drops give 45 bodies, which stay inside the walls,
  and flame_vector_rasterizer draws all the bodies in one run, with Pieces on.
- `svg_shooter_test.dart`: Svg Shooter with each renderer, firing for about two seconds. flame_vector_rasterizer draws
  the SVGs in one run, and the game scores.
- `tube_shooter_test.dart`: after a warm-up, Tube Shooter with the mesh renderer on three tubes: the octagon, closed,
  the horseshoe, open, and the star, concave. Each plays a round with its glow on and off: its zoom, two seconds of
  fire round the rim without zappers, and its drop. flame_vector_rasterizer draws the paths in one run, and the game
  makes the tube's path again each frame of the zoom and the drop. Then, except on web, it plays a whole game with each
  GPU renderer, with the glow on, and none of its frames may fall back to the canvas renderer.
- `app_icons_test.dart`, on macOS: captures the standalone games' app icons, for `tool/make_icons.py`, which runs it.

Each test but `app_icons_test.dart` prints `RASTERIZER_EXAMPLE` lines with its results: each game's status, and for Svg
Shooter and Tube Shooter, the score. On web, these tests run with `flutter drive`, through the archived
rasterizer_flutter's [`tool/device_tests.py`](https://github.com/adario/rasterizer_flutter/blob/main/tool/device_tests.py), with device `chrome`.

From a clean checkout, build the app once (`flutter build macos`, `flutter build ios`, `flutter build linux`,
`flutter build windows`, or `flutter build apk --debug --target-platform android-arm64`) before `flutter test`.
Otherwise `flutter test` checks the assets before vector_rasterizer's build hook has written its shader bundle.

## Android

The app leaves Impeller's backend to Flutter, which picks OpenGL ES on the emulator and on devices whose Vulkan can't
work. A debug or profile build made with the environment variable `IMPELLER_BACKEND=vulkan` or
`IMPELLER_BACKEND=opengles` asks for that backend in its manifest. Release builds ignore it. The app crashes at launch
where the backend it asks for can't start: Vulkan on some older GPUs, and any backend below API 29, where Flutter
renders with Skia.

On the emulator's Vulkan with its host GPU, the canvas renderer can't draw the heaviest frames (see vector_rasterizer's
README). That Vulkan has other problems too:

- With KosmicKrisp, the emulator's default where the Mac supports Metal 4, 100 tigers take seconds per frame and never
  reach the screen, and opening the Svg dropdown over 100 SVGs can make the emulator quit.
- With MoltenVK, 100 SVGs hang the app with Flutter 3.47.9, and come out empty or wrong with Flutter 3.50.0.
  Widgetbook's Navigation, Addons and Knobs panels don't show either: the screen dims, but nothing draws above the
  dimming, even in a plain Flutter app with Flutter 3.50.0
  ([flutter#196603](https://github.com/flutter/flutter/issues/196603)).

On that Vulkan, run `renderers_test.dart` with `--name "^(GPU|Flame SVG)"`, which leaves out Canvas's games and the
switching test. On OpenGL ES, it runs in full.

## The SVGs' licences

The SVGs come from [flame_extended_svg](https://github.com/adario/flame_extended_svg), under this repository's MIT
licence, with three exceptions (see `assets/README.md`):

- Svg Shooter's `rocket_ship.svg`, `missile.svg` and `spaceship_game.svg` are CC0, from SVG Repo;
- the wireframes are under their originals' terms;
- `tiger.svg` is AGPL.
