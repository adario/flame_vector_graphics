# Games ▸ Svg Shooter

A vertical shooter after Rogue Shooter, one of Flame's example games, with SVGs for its sprites
(`stories/games/svg_shooter/`, a file per component). The player's spaceship is an SVG in colour, and the enemies and
missiles are wireframe SVGs. Hundreds of SVGs are on screen at once, each with an `SvgHitbox` in the shape of its
paths, whatever draws it.

- **Controls.** Drag anywhere, or use the arrow keys or WASD, to move the spaceship. Fire while dragging, or while
  holding the space bar. A click on the game takes the keys back from Widgetbook's knobs.
- **Play.** Waves of enemies fall from the top: two kinds of spaceships, rockets, and robots that swing as they fall,
  in random colours. A missile that hits an enemy blows it up and scores. An enemy that hits the spaceship takes some
  of its health, which comes back after a while without a hit. When the health runs out, the game is over, and a tap
  starts a new one.
- **The rest.** The stars are sprites, and the explosions are particles, as in the original.

Its knobs pick:

- **Renderer**: as in [Svg Renderers](svg_renderers.md), with the same hitboxes for all.
- **Zoom**: the camera's zoom on the play area. A drag moves the player as far as the finger, at any zoom.
- **Speed**: as in the [shared knobs](../README.md#shared-knobs-and-svgs).
- **Cache mode** and **Cache size**: as in [Collidable Svgs](collidable_svgs.md).

The health, the score and the number of components are at the bottom right. Things to look at: the runs.
flame_vector_rasterizer draws all the SVGs in one run, as the explosions draw above them all.
