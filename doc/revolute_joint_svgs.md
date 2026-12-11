# Forge2D ▸ Revolute Joint Svgs

After flame_path_shapes' `RevoluteJointWithMotorExample`, which extends Flame's Forge2D example. In a `Forge2DGame` at
10 pixels a meter, a motor turns a wheel of five circles under a funnel of two ramps. Walls run along the game's edges
at a zoom of 1. Each tap drops 15 bodies, half balls and half SVGs picked at random, 3 to 3.5 m at their longer side.
They fall through the funnel into the wheel.

The SVG bodies collide as the convex pieces of their outlines, made once for each SVG and size (`commons/forge2d.dart`).
An `SvgHitbox` of the SVG's `outline`, sampled every 0.1 m, gives polygons, and Flame's `convexPieces` cuts them into
convex pieces, which Box2D takes as polygons. The example leaves out pieces under 0.1 m across, about a pixel, as
flame_forge2d warns about them.

Its knobs pick:

- **Renderer**: as in [Svg Renderers](svg_renderers.md).
- **Pieces**: off by default. It draws the SVG bodies' convex pieces over them, those dropped before too, to show how
  closely the bodies follow the SVGs.
- **Zoom**: the camera's zoom, on top of the world's 10 pixels a meter. The walls stay put.
- **Speed**: the physics' speed.
- **Cache mode** and **Cache size**: as in [Collidable Svgs](collidable_svgs.md). The SVGs are sized in pixels and
  scaled to meters, so that fixed mode rasterizes them at 10 pixels a meter, not at their size in meters.

The status bar adds the balls and SVGs dropped. As in flame_path_shapes, the number of bodies, the walls, ramps and
wheel included, is at the top right.

Things to look at: the runs. flame_vector_rasterizer draws one, however many bodies fall. The SVG bodies have a higher
priority than the balls, walls, ramps and wheel, which the canvas draws, so they draw above them, all in one run. In the
component tree's order, the balls between them would end a run at nearly every SVG body, and with the mesh renderer,
each run has a target of its own. Bodies don't overlap, so the game looks the same. A Forge2D game can do the same: give
its vector bodies a priority above its canvas-drawn ones. Pieces draws after all the bodies, which keeps the SVGs in one
run too.

The game destroys its Box2D world when it's removed, as Box2D has room for only 128 worlds at once, and removing a game
from its widget doesn't free its world.

flame_forge2d's forge2d binds Box2D's C library. Its build hook compiles the library with the platform's C toolchain, as
vector_rasterizer's hook does its core. On web, forge2d loads Box2D's WebAssembly build, bundled as an asset.
