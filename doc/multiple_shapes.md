# Collision Detection ▸ Multiple Shapes

After Flame's `MultipleShapesExample`. Shapes made from SVGs picked at random fill the arena in rows, with a snowman of
three `CircleHitbox`es. They move, spin, and wrap around the arena's walls. Their hitboxes are `SvgHitbox`es of the
SVGs' outlines, whatever draws them. While a shape collides with another, Flame's `tint` turns it green, and on a wall,
purple. The snowman's circles take their own colours. Drag a shape to throw it.

Its knobs pick:

- **Renderer**: as in [Svg Renderers](svg_renderers.md).
- **Shapes**: Paths, the default, or SVGs, drawn as they are. A path shape is its SVG's outline (`SvgOutline.path`) as
  one path, with two paint layers: a fill in a colour of its own at an alpha of 0.8, and a round stroke in a lighter
  colour, 1/50 of the outline's longer side wide. flame_vector_rasterizer draws paths with `RasterizerPathComponent`,
  and Flame SVG with Flame's `PathComponent`. The shapes of one SVG share one path, sized by their components' scale, so
  with flame_vector_rasterizer they share one scene, tinted or not. New shapes make a new game, as a new renderer does.
- **Shape Number**: 2 to 50, 15 by default, not counting the snowman, in the running game. As in
  [Collidable Svgs](collidable_svgs.md), new shapes come in where there's room, or the last ones go. The game then
  resizes all the shapes to the largest scale, up to 1, at which the rows hold that many. The snowman keeps the size it
  has in Flame's example.
- **Zoom** and **Speed**: as in Collidable Svgs.
- **Cache mode** and **Cache size**: as in Collidable Svgs, with SVGs only, as paths use no flame_svg cache.

The status bar adds the number of shapes, and of those colliding now.

Things to look at:

- the runs. flame_vector_rasterizer draws one, however many shapes are tinted, SVGs or paths, as it folds a tint into
  each SVG's or path's paints rather than drawing a layer per tint;
- the raster time and the size of the targets or atlas, while shapes are tinted and while none are;
- with Paths, Flame's `PathComponent`, which draws each path with the canvas, against flame_vector_rasterizer's.
