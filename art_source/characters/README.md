# Sakura Post original rider — editable 3D source

The fictional courier is a **24-year-old adult woman**, designed specifically for Sakura Post: City Ride. All geometry, character appearance, garment, helmet, satchel insignia, eye details, colors and animation were made from scratch in the included procedural Blender script. No external character meshes, fan art, copyrighted character likeness, textures, fonts or other third-party art were imported. Intended for the Sakura Post repository under the repository owner's applicable licensing; Blender itself is the tool used, not a dependency of the APK.

## Runtime asset and reproduction

- Runtime: `assets/characters/sakura_rider.glb` (binary glTF 2.0, 606,208 bytes).
- Editable Blender scene: `art_source/characters/sakura_rider.blend` (Blender 4.3.2).
- Complete mesh generator: `art_source/characters/build_rider.py`; deterministic generation command from repository root:

  ```sh
  blender -b -t 6 --python art_source/characters/build_rider.py -- /tmp/sakura-rider-build
  ```

  The output directory receives the binary GLB, `.blend` source, triangle stats and actual Cycles renders. Source is intentionally stored under `art_source/.gdignore` to avoid duplicate Godot import. Copy only the GLB into runtime assets. Photos in `docs/visuals/` are renders of the actual model, not concept imagery or generated marketing pictures.

- Final SHA-256: `f5e10ef75fc06d1c6968ed7612fa5b201e0fb5f5369b92318a3256ad836bfa91`.
- Mesh stats: **26,819 triangles**, 14,053 mesh vertices before exporter splits, 33 grouped mesh instances/surfaces, 26 palette materials. No runtime image textures; cheek color via vertex colors. This is a stylized near-camera hero, not a high-poly sculpt or 2D sprite. Standard glTF materials avoid expensive Forward+ dependencies.
- Godot 4.8 official isolated import test verified 26,819 triangles, 33 mesh instances/surfaces, AABB min (-0.302169,-0.612,-0.177023) size (0.604308,1.409,0.82088), and one `RideIdle` animation (3.033s, two tracks). The two moving pivots are `HeadPivot` and `PonytailPivot` with small deliberate head-turn and hair-sway animation. No full skeletal walk rig: the sculpted avatar is in a seated scooter pose and the game controller handles root lean/turn; arms/feet stay at riding contact positions.
- Coordinates: seat pivot (0,0,0), +Y up, +Z forward (meters). Place at scooter seat +0.94m. Hand centers around x ±0.25m, y +0.45m, z +0.60m local. Foot sole y about -0.612m (world 0.328m at the scooter seat), knees pulled back from fairing by 0.062m with smooth local shaping. Head shell top ~0.797m. The hero remains a three-dimensional model from any viewpoint.
- Actual Android GPU performance has not been physically measured; the mobile rendering target and optimization recommendations are documented in `docs/research/art-modeling.md`.

## Original aesthetic

Mint open-face helmet with coral trim, chestnut asymmetric fringe and low ponytail, expressive sea-glass irises with layered highlights, gradual cheek tint, anatomically shaped nose/jaw, tailored ivory utility jacket with dark teal trousers, gloved grip, dark boots and a persimmon postal satchel. The character uses fully clothed adult proportions; the scooter helmet/chin strap is part of the design. The visual design is stylized rather than photorealistic and should remain consistent across game tiers.

## Fit preview and smoke test

`fit_preview.py` imports the exact rider and scooter GLBs into an independent Blender studio and renders front and side fit-checks at seat y=0.94. It reads the freshly generated rider GLB from the first directory and the current scooter GLB from the project in the second:

```sh
blender -b -t 6 --python art_source/characters/fit_preview.py -- /tmp/sakura-rider-build "$PWD"
godot --headless --editor --import --path .
godot --headless --path . --script tests/rider_art_smoke.gd
```

Godot smoke validates triangle budget, dimensions, named idle animation and a real change in animated head pose. Exact final fit screenshots show hands at the grips, seated pelvis, raised soles meeting the deck and knees set back from the fairing.
