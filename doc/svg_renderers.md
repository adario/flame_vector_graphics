# Svg ▸ Svg Renderers

One SVG rotates in the centre, inside a ring of more. Each SVG in the ring is smaller than the one before, and starts
rotating a little later. Its knobs, in Widgetbook's panel, pick:

- **Renderer**, one of:
  - GPU (mesh): flame_vector_rasterizer with vector_rasterizer's mesh renderer, its default, which imports each SVG once
    into triangles;
  - GPU (atlas): flame_vector_rasterizer with vector_rasterizer's atlas renderer, which rasterizes the SVGs into an
    atlas each frame;
  - Canvas: flame_vector_rasterizer with the canvas renderer everywhere (`VectorRasterizer.forceCanvas`);
  - Flame SVG: flame_svg. In [Tube Shooter](tube_shooter.md), which draws no SVGs, this entry shows as Flame, as Flame's
    own components draw there.

  A GPU entry is inactive where its renderer isn't supported: on web and without Impeller. The first choice is the
  first active entry among GPU (mesh), GPU (atlas) and Canvas. An active GPU entry shows the graphics API that Impeller
  renders with: Metal (mesh) and Metal (atlas) on iOS and macOS, Vulkan (mesh) and Vulkan (atlas) on Android, and GLES
  (mesh) and GLES (atlas) on OpenGL ES. Links keep the labels GPU (mesh), GPU (atlas) and Flame SVG, so that a link
  picks the same entry on every device and in every use case. A link to an inactive GPU entry draws with Canvas.
  Widgetbook's dropdown can't make an entry inactive, so this knob is the example's own (`commons/renderer_knob.dart`).

- **Svg**: one of the 22 SVGs in `assets/svgs/`, loaded into the running game.
- **SVG Number**: the number of SVGs in the ring, from 10 to 500, 100 by default.
- **Fade SVGs**: off by default. Each SVG in the ring is fainter than the one before, through its paint's opacity.
  flame_vector_rasterizer still draws them all in one run.
- **Zoom**: the running game keeps its SVG and its times.
- **Speed**: the rotation's speed. At 1, a turn takes 2 s.
- **Cache mode** and **Cache size**: flame_svg's `fixedRatio` and `cacheSize`. The SVG loads again with them.

A new SVG, SVG number, fade or cache replaces the components. The new ones start turned as far as the ones they
replace.

The FPS is at the game's top left. The status bar under the game shows:

- the renderer;
- the frame times, in ms: render, build and raster, each the mean and the 90th percentile of the last 60 frames.
  Render is the components' own time, without flame_vector_rasterizer's frame;
- the renderer's own numbers. For flame_vector_rasterizer, its runs and entries, and with a GPU renderer, the mesh
  renderer's run targets or the atlas renderer's pages, their size, and the frame's CPU, upload and encode times. For
  flame_svg, its cache use.

Things to look at:

- the times and the FPS as the SVG number grows, for each renderer;
- Fade SVGs, which costs flame_vector_rasterizer nothing more, and makes flame_svg blend its cached images through a
  translucent paint;
- Zoom. flame_vector_rasterizer stays sharp, as it draws at the device's resolution under the camera. In integral cache
  mode, flame_svg rasterizes new images, and its cache use grows. In fixed mode, it scales the images it cached, which
  blur as it zooms in;
- Speed at 0: the renderers' cost without motion. All of them still draw every frame: flame_svg its cached images, and
  flame_vector_rasterizer the SVGs, with each of its renderers;
- setup_merge and recycle_merge: setup and recycle with most or all of their strokes in one colour, to show how each
  renderer merges strokes where they meet;
- the tiger, the heaviest SVG. With GPU (atlas), its build time is the core's work and the atlas upload, every frame.
  With GPU (mesh), it's imported once, and a frame costs the CPU what a light SVG's does, but its tens of thousands of
  triangles cost the GPU at every zoom;
- alien, invader_1, invader_2, recycle, recycle_merge, setup and setup_merge, which use clip paths.
  flame_vector_rasterizer doesn't support clip paths, so it draws these SVGs unclipped.
