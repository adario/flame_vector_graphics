# Svg ▸ Collidable Svgs

After flame_path_shapes' `CollidableSvgPathsExample`. SVGs picked at random move and spin in an arena the size of the
game at a zoom of 1. Their hitboxes are flame_vector_rasterizer's `SvgHitbox`es, in the shape of their paths, whatever
draws them. Two SVGs that collide swap their velocities, and one that hits a wall bounces off it.

Flame checks collisions once a frame, after the moves. So on a long frame, a small, fast SVG can cross a wall without
touching it. An SVG whose centre went past a wall comes back to it, moving away from it.

Its knobs pick:

- **Renderer**: as in [Svg Renderers](svg_renderers.md), with the same hitboxes for all.
- **SVG Number**: 2 to 50, 4 by default, in the running game. New SVGs come in where there's room, or the last ones go.
  All the SVGs shrink when too many wouldn't fit.
- **Zoom**: the camera's zoom on the arena, whose walls stay put.
- **Speed**: as in the [shared knobs](../README.md#shared-knobs-and-svgs).
- **Cache mode** and **Cache size**: as in the shared knobs.

The status bar adds the collisions so far. The game doesn't draw hitboxes.
