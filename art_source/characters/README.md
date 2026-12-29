# Sakura Post rider — editable reference-adapted 3D source

The fictional courier is a **24-year-old adult woman**. Her auburn ponytail, bright blue eyes, tailored postal blue uniform with gold details, peaked cap, brown leather satchel, pleated skirt, opaque navy riding shorts, white gloves and knee socks, and dark loafers were designed from the user's supplied visual reference. The reference image itself is not included in the repository; no reference image pixels, third-party meshes, text, logo, weapons, textures or external character assets were imported. The original Sakura Post envelope/flower badge is unique to the game. Geometry, colors and animations were built from scratch in the included Blender script. Intended for the Sakura Post repository under the repository owner's applicable licensing; Blender is an authoring tool, not a runtime APK dependency.

## Runtime asset and reproduction

- Runtime: `assets/characters/sakura_rider.glb` (binary glTF 2.0, 1,708,780 bytes).
- Editable Blender file: `art_source/characters/sakura_rider.blend` (Blender 4.3.2).
- Reproducible complete mesh generator:

  ```sh
  blender -b -t 6 --python art_source/characters/build_rider.py -- /tmp/sakura-rider-build
  ```

  The destination receives the binary GLB, `.blend`, triangle stats and actual Cycles renders. `art_source/.gdignore` prevents Godot from importing the Blender asset twice. Only GLB is needed at runtime; the preview images under `docs/visuals/` are actual model renders, not concept pictures.

- GLB SHA-256: `a90fc7d551afacc1c0ff0259bfacbe29eea0059a1069fddc3d17e909a656e96c`.
- **45,031 triangles**, 23,463 source vertices, seven mesh instances/surfaces, three shared standard material palettes (matte cloth/skin/hair, eyes/leather, gold fittings). No large image textures. Vertex colors preserve skin cheek tint, eye details, hair, fabric pleats and trim while batching by actual moving pivot. This is one visible stylized hero, not a flat image, and avoids expensive Forward+ material dependencies.
- Official Godot 4.8 isolated import verified 45,031 triangles, 7 meshes/surfaces, all surfaces vertex-colored, 3 shared palette materials, bounds min (-0.302169,-0.612,-0.215268), size (0.604308,1.420049,0.859955). `RideIdle` plays for 3.033 seconds with two tracks (`HeadPivot` and `PonytailPivot`), and actual head transform changes during load-and-play regression. No full walk skeleton; the rider is mesh-articulated for riding, while gameplay handles root lean/turn. Hands/feet remain at riding contact positions.
- Coordinates: seated pivot origin (0,0,0), +Y up and +Z forward (meters). Place at scooter seat y=0.94m. Hand centers x~±0.25m, y~0.45m, z~0.60m local. Foot sole y~-0.612m (world y0.328m). Knees pulled back from fairing by local shaping. Opaque safety shorts ensure coverage in every riding pose.
- Android performance on the user's physical GPU remains unmeasured; research and mobile recommendations are in `docs/research/art-modeling.md`.

## Fit preview and smoke test

```sh
blender -b -t 6 --python art_source/characters/fit_preview.py -- /tmp/sakura-rider-build "$PWD"
godot --headless --editor --import --path .
godot --headless --path . --script tests/rider_art_smoke.gd
```

The fit tool imports actual rider and scooter GLBs and renders a seated front and side check. Godot smoke checks real imported mesh dimensions, actual triangle/surface budget, vertex colors, material palettes and named two-track animation with actual head movement. The game integration should additionally be smoke-tested from the real menu and ride entry points.
