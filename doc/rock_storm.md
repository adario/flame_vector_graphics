# Games ▸ Rock Storm

A vector game with Forge2D physics, made to show the mesh renderer: a ship in the core of a castle, inside a turning
ring of shield segments as in Star Castle (1980), against the rocks of Asteroids (1979), which the castle pulls toward
it. The arena fits the window, 40 to 60 meters across its shorter side, and is built again when the window is resized.

- **Controls.** A key or a tap starts the game. The ship aims at the mouse or at a finger, and fires while a button or
  a finger is down. Left and Right, or A and D, turn it, and the space bar fires.
- **Play.** The rocks orbit the castle, bounce off each other, the walls and the pinball bumpers, and wear the ring
  down. A shot splits a rock in two smaller ones, until the smallest shatter, and bounces off the walls and the
  bumpers twice, each bounce doubling the rock's score. A rock that reaches the core costs a life. When a wave's rocks
  are gone, the ring comes back whole, and the next wave comes in the next of four arenas. After the last, the waves
  start again, faster and with more rocks.
- **Drawing.** Everything is a path, imported once and moved by its body's transform: the rocks, the ring, the ship,
  the walls and the texts. A destroyed rock, ring segment or ship flies apart into its own edges, each a Forge2D body,
  as the lines of an explosion in a vector game do. The mesh renderer draws the lines' glow with them. The sparks are
  Flame particles, drawn as vector streaks with one `drawVertices` a burst.

Its knobs pick:

- **Renderer**: as in [Tube Shooter](tube_shooter.md). The new game starts afresh.
- **Zoom** and **Speed**: as in [Revolute Joint Svgs](revolute_joint_svgs.md).

The status bar shows the rocks, the shards and all the bodies, after the renderer's numbers.
