# Games ▸ Revolute Pinball

A pinball with [Revolute Joint Svgs](revolute_joint_svgs.md)' bodies, wheel and walls, in a `Forge2DGame` at 10 pixels a
meter. The table fits the window, and is built again when the window is resized.

- **Controls.** A key or a tap starts the game. Left, A or Left Shift kicks the left flipper, and Right, D or Right
  Shift the right one. So does a touch in the left or right half of the bottom third.
- **Play.** Each drop puts 10 bodies over the wheel. Once each is in a bucket, has drained, or is at rest, the wheel
  turns the other way and the next 10 drop, up to 200 bodies. A body scores once, when it comes to rest in a bucket:
  the bigger the body and the fuller the bucket, the more it scores. Each drained body takes energy by its area. A full
  bucket gives back energy, empties, and kicks the bodies in the other bucket up and out. When the energy runs out, the
  game is over.
- **Drawing.** The flippers, guides and buckets draw their outlines and glows as paths, imported once. Most SVG bodies
  draw as their outlines' paths too. The flame draws as its SVG, and the spaceship and the robot as their wireframes.

Its knobs pick:

- **Renderer**: as in [Svg Renderers](svg_renderers.md). The new game goes on from where the old one was.
- **Pieces**: as in Revolute Joint Svgs.
- **Drops**: Mixed by default, balls and SVGs in turn. Balls or SVGs drop only that kind. It applies from the next drop.
- **Sound**: as in [Tube Shooter](tube_shooter.md).
- **Zoom** and **Speed**: as in Revolute Joint Svgs.
- **Cache mode** and **Cache size**: as in Revolute Joint Svgs.
