# Games ▸ Tube Shooter

A tube shooter in vector lines, inspired by Atari's Tempest (1981) (`stories/games/tube_shooter/`, a file per
component). It draws no SVGs: every line in it, text included, is a path, drawn by a `RasterizerPathComponent`, or with
the Flame entry, by Flame's `PathComponent`.

- **Controls.** Move the ship round the rim of the tube with the Left and Right arrows or A and D, by dragging left and
  right, or by a lane per scroll of the mouse wheel. On Android and iOS, a finger that circles round the tube's centre
  moves it instead. Fire down the ship's lane with the space bar, the Up or Down arrow, or W or S, so that one hand on
  either side of the keyboard can play, or while dragging. Enter, or a double tap, destroys all the enemies in the tube,
  once a round. A tap or a key starts each round, and goes on after a lost ship.
- **Gamepads.** The left stick points where the ship goes round the tube, or across a tube that runs left to right, and
  the d-pad moves it as the Left and Right arrows do. A or the right trigger fires, and X destroys all the enemies. Any
  button but Back starts a round, and Start a new game after Game Over. On Android, the app's `MainActivity` hands
  gamepad input to the `gamepads` plugin. Tube Runner reads gamepads the same way. On its own, outside the Widgetbook,
  Back opens the settings panel, which the d-pad and A then drive, and B or Back closes.
- **Play.** Five kinds of enemies climb the tube. Once they're all gone, the ship drops down its lane, and a spike left
  in that lane destroys it. The ship then flies down Tube Runner's endless tube while the round's enemies come again,
  and flies out onto the rim of the next of ten tubes. Each round is 5% faster than the last.
- **Paths.** The game makes some paths again every frame, such as the tube's during the zoom. It shares others among
  many components, such as the enemies' shapes, which move by their transforms with no new import. Fading and tinting
  cost no import either.

Its knobs pick:

- **Renderer**: GPU (mesh), GPU (atlas) and Canvas draw with `RasterizerPathComponent`s, and Flame with Flame's
  `PathComponent`s. Flame is the Flame SVG entry of the other use cases (see [Svg Renderers](svg_renderers.md)). On web,
  the GPU entries are inactive, as Flutter GPU isn't available there, and the canvas renderer draws the paths.
- **Level**: the level a new game starts at, by its tube's name, so that the player can see any tube without playing
  up to it. It also shows the current round's level.
- **Glow**: off by default. It makes the lines glow. The mesh renderer draws the glow with the lines, and the other
  renderers draw it with a shader over the world.
- **Sound**: on by default. It changes the running game, which loads its sounds the first time it's on.
- **Zoom**: the camera's zoom on the tube, whose lines keep their widths in device pixels, as the game makes its paths
  and strokes again for it.
- **Speed**: as in the [shared knobs](../README.md#shared-knobs-and-svgs).

The status bar shows the paths made a second, after the renderer's numbers. Things to look at:

- the runs: one with flame_vector_rasterizer;
- the paths made a second: one a frame during the zoom and the drop, while seeders climb, and while zappers pulse, and
  the frame times then;
- the dots, the stars and the texts, which make no paths.
