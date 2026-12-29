# Sakura Post: City Ride — visual pipeline and Android rendering research
**57 distinct opened, substantive primary references (Godot 36; Khronos 21).** Read content returned by open, excluded inaccessible pages, duplicate aliases and the 3D scene index with no substantive details. Direct Blender Manual & Blender Projects pages repeatedly inaccessible via web tool, not counted. For Blender-specific workflow use official Godot Blender guidance plus Khronos-maintained Blender glTF exporter and technical notes. Godot stable documentation identifies 4.8; two older tutorial pages warn not yet revised for 4.8, rely on class API and measured validation rather than blindly copy. No code/assets made.

1. [Standard/ORM materials](https://docs.godotengine.org/en/stable/tutorials/3d/standard_material_3d.html) — Fact: Opaque quickest; alpha blend expensive; alpha scissor supports binary cutout and shadows; ORM channels combine textures. Application: Opaque toon houses/character, cutout leaves/petals, limited transparent windows.

2. [Environment/postprocessing](https://docs.godotengine.org/en/stable/tutorials/3d/environment_and_post_processing.html) — Fact: One active WorldEnvironment; runtime scene needs actual sun/sky, not editor preview; depth/height fog and color correction. Application: Pastel sky and haze, mild grading, no costly volumetric requirement.

3. [Lights & shadows](https://docs.godotengine.org/en/stable/tutorials/3d/lights_and_shadows.html) — Fact: Mobile has finite omni/spot limits per mesh; directional shadows share atlas; atlas and distance fade tune cost. Application: Single warm directional sun, few near lamps, fade or bake other lights; lower shadow resolution on low tier.

4. [3D performance](https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html) — Fact: Frustum culling automatic; hidden buildings still cost; blend materials sort; combine LOD/HLOD. Application: Curving lanes, block geometry, reduce transparency, distant detail fade.

5. [Mesh LOD](https://docs.godotengine.org/en/stable/tutorials/3d/mesh_lod.html) — Fact: glTF/Blend import creates LOD automatically; skinned mesh decimation can introduce issues. Application: LOD buildings, scooters and trees; manually inspect moving hero silhouette.

6. [Particle instancing](https://docs.godotengine.org/en/stable/tutorials/performance/vertex_animation/controlling_thousands_of_fish.html) — Fact: Particle process shader updates per-instance GPU data; page marked not yet updated for 4.8. Application: Use small, bounded airborne petals; assess on Mobile/Compatibility, not mass geometry.

7. [MultiMeshes optimization](https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html) — Fact: One primitive can instance many objects; culling entire group; page has 4.8 update warning. Application: Cluster trees/fences/flowers by district; don't one-group entire town.

8. [Occlusion](https://docs.godotengine.org/en/stable/tutorials/3d/occlusion_culling.html) — Fact: CPU occlusion benefits dense hidden geometry; Mobile lacks depth prepass. Application: Test occluder proxies for buildings; avoid unnecessary culling in open park.

9. [Renderers](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html) — Fact: Mobile modern GPU; Compatibility older. Neither supports volumetric fog/SSR/VoxelGI/SDFGI; TAA/FSR Forward+ only; baked lightmaps usable. Application: Default Mobile for supported Vulkan; compatibility fallback; common feature set and no Forward+ dependencies.

10. [GPU optimization](https://docs.godotengine.org/en/stable/tutorials/performance/gpu_optimization.html) — Fact: Draw calls, state switches, overdraw and culling tradeoff; pre-batch static nearby meshes. Application: Shared materials and section batches, not entire town single mesh.

11. [HLOD](https://docs.godotengine.org/en/stable/tutorials/3d/visibility_ranges.html) — Fact: Per-node visibility ranges and margins, distant single group instead of many meshes; combines with LOD. Application: Low-cost far scenery/trees, distant label/particles fade, avoid popping.

12. [Render limitations](https://docs.godotengine.org/en/stable/tutorials/3d/3d_rendering_limitations.html) — Fact: Mobile typical max texture dimension 4096; lower precision/banding and depth-buffer z-fighting; control camera planes. Application: 512/1024 atlas, hero 1024–2048; increase near and reduce far; don't stack coplanar road markings.

13. [Resolution scaling](https://docs.godotengine.org/en/stable/tutorials/3d/resolution_scaling.html) — Fact: GPU-limited frames benefit from smaller scale; bilinear all renderers, FSR methods Forward+ only. Application: Low 0.70–0.80, medium 0.85, high 1.0 3D scale; crisp separate UI.

14. [Image importing](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_images.html) — Fact: 3D mipmaps, VRAM compression reduce bandwidth; High Quality mobile ASTC, default ETC2; sharp low-res/pixel art exceptions. Application: ASTC where supported/ETC2 fallback; inspect hero facial detail and HUD text; use mipmaps world.

15. [LightmapGI](https://docs.godotengine.org/en/stable/tutorials/3d/global_illumination/using_lightmap_gi.html) — Fact: Baked static GI affordable runtime, UV2 required, GPU baking; dynamic changes not possible. Application: Optional baked static town and indirect lighting; no bake on device; dynamic hero simple sun/ambient.

16. [Spatial shaders](https://docs.godotengine.org/en/stable/tutorials/shaders/shader_reference/spatial_shader.html) — Fact: Supports toon diffuse/specular, vertex/fragment/light; cull_front/back and unshaded modes. Application: Start built-in toon shading; optional 2–3 band shader, small inverted-hull outline only hero or essential objects.

17. [AA](https://docs.godotengine.org/en/stable/tutorials/3d/3d_antialiasing.html) — Fact: MSAA available all renderers; higher samples cost; TAA Forward+ only; alpha-to-coverage Mobile/Forward+. Application: 2× MSAA medium, 4× high only if measured; low off/cheap supported AA.

18. [Optimization fundamentals](https://docs.godotengine.org/en/stable/tutorials/performance/general_optimization.html) — Fact: Different frame-time and spike problems; CPU/GPU profiles and multiple mobile devices necessary. Application: Fixed route benchmarks; record p50/p95 frames, peak RAM, sustained thermals.

19. [3D formats](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/available_formats.html) — Fact: glTF 2 recommended, GLB self-contained; .blend import requires Blender; OBJ loses rig/animation; deform bones only with blend shapes. Application: Keep editable .blend source, export deterministic .glb, verify mesh skeleton/morphs/materials.

20. [Import configuration](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/import_configuration.html) — Fact: Source not overwritten; inherited scenes, per-object/per-material/suffix hints; apply scale/tangents. Application: Import visual asset into wrapper gameplay scene; no gameplay edits inside reimported GLB.

21. [MultiMesh API](https://docs.godotengine.org/en/stable/classes/class_multimesh.html) — Fact: Instancing draws many identical meshes once; one AABB/culling; light limit shared, blend shapes ignored. Application: Only static props/vegetation MultiMesh; hero/NPC separate; bounded visible_instance_count.

22. [BaseMaterial3D](https://docs.godotengine.org/en/stable/classes/class_basematerial3d.html) — Fact: Properties cover albedo, AO, diffuse style, rim/cull/fog/texture controls. Application: Shared material palette, nuanced cloth vs scooter painted metal and roughness.

23. [Model export conventions](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/model_export_considerations.html) — Fact: Godot right-handed Y up; assets face +Z (Blender -Y); triangulate, apply transforms, export rest pose; light in Godot. Application: Align meters/origins, front-facing rider & scooter, freeze source transforms, test rest pose.

24. [Advanced 3D import](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/advanced_import_settings.html) — Fact: Per-node import options skip physics/nav/occluder; model/animation preview. Application: Low-poly colliders/nav proxy separately; preview rig and animation before runtime.

25. [Import suffixes](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_3d_scenes/node_type_customization.html) — Fact: -noimp excludes helpers; -col exact but slower; -convcol simplified collision. Application: Export helper colliders intentionally; simple buildings/scooter geometry, omit guides.

26. [Skeleton retargeting](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/retargeting_3d_skeletons.html) — Fact: Bone names insufficient: rest transforms/hierarchy; BoneMap profile humanoid and validation. Application: One consistent skeleton/rest pose; check imports, not assume any animation works.

27. [GridMaps](https://docs.godotengine.org/en/stable/tutorials/3d/using_gridmaps.html) — Fact: Reusable MeshLibrary tiles with mesh-level materials, collisions/navigation can be added. Application: Reusable roads/sidewalks modular kit if appropriate; individually place signature landmarks.

28. [ArrayMesh](https://docs.godotengine.org/en/stable/tutorials/3d/procedural_geometry/arraymesh.html) — Fact: Indexed vertex arrays carry normals, UV, UV2, colors, weights/bones and indices. Application: Generate reusable simple road/river/props if Blender unavailable, true mesh data not flat sprites.

29. [SurfaceTool](https://docs.godotengine.org/en/stable/tutorials/3d/procedural_geometry/surfacetool.html) — Fact: Construct vertices with normal/color/UV, index and generate normals; commit ArrayMesh. Application: Procedural road markings/curbs and roof details as immutable generated assets.

30. [AnimationTree class](https://docs.godotengine.org/en/stable/classes/class_animationtree.html) — Fact: Playback transitions through tree, AnimationPlayer stores clips. Application: Blend idle/walk/run/ride, don't simultaneously drive same clips from two systems.

31. [Skeleton3D](https://docs.godotengine.org/en/stable/classes/class_skeleton3d.html) — Fact: Hierarchy with rest/pose, skeleton-local global bone pose is not world transform. Application: Attach satchel/helmet/hand props to bone positions correctly; test mounted hands.

32. [DirectionalLight3D](https://docs.godotengine.org/en/stable/classes/class_directionallight3d.html) — Fact: Position does not affect light direction; single orthographic shadows fastest, 2 split compromise, 4 slowest. Application: 1 or 2 cascades, short shadow distance; sunny scene directional key.

33. [ProceduralSkyMaterial](https://docs.godotengine.org/en/stable/classes/class_proceduralskymaterial.html) — Fact: Lightweight procedural gradients sky/ground and directional sun; real-time updates. Application: Painted pale cyan to peach horizon, soft sun, avoid expensive physical sky.

34. [Camera3D](https://docs.godotengine.org/en/stable/classes/class_camera3d.html) — Fact: One active camera per viewport; perspective FOV and near/far/cull mask settings. Application: Third-person following 3D camera, narrow district view; UI overlay separate.

35. [AnimationTree tutorial](https://docs.godotengine.org/en/stable/tutorials/animation/animation_tree.html) — Fact: Tree uses imported AnimationPlayer, wrapper scenes, blending and root nodes. Application: Player rig scenes, transition logic, seated scooter state and letter delivery gesture.

36. [First spatial shader](https://docs.godotengine.org/en/stable/tutorials/shaders/your_first_shader/your_first_3d_shader.html) — Fact: Mesh surfaces carry materials; shared mesh and node material override; custom shaders for extra features. Application: Reusable shader parameters for hair, clothes, foliage wind; only special-purpose materials.

37. [Official Blender glTF exporter](https://github.com/KhronosGroup/glTF-Blender-IO) — Fact: Khronos-maintained built-in exporter/importer; version-specific branches/LTS; conversion and compression steps. Application: Use bundled Blender exporter matching installed version, no random add-ons.

38. [glTF skins](https://github.com/KhronosGroup/glTF-Tutorials/blob/main/gltfTutorial/gltfTutorial_020_Skins.md) — Fact: Indexed geometry, skin joint transforms and vertex weights determine deformation. Application: Low bone/weight budget and bend tests, verify imported skin.

39. [glTF 2 spec](https://registry.khronos.org/glTF/specs/2.0/glTF-2.0.html) — Fact: Binary buffers/accessors, indexed primitive/material links, morph targets as deltas, per-vertex weighted skin. Application: GLB with valid mesh and animation data, test source+import, not rely on Blender-only procedural nodes.

40. [Blender exporter technical guide](https://github.com/KhronosGroup/glTF-Blender-IO/blob/main/Technical.md) — Fact: Exporter builds/filters virtual tree and caches mapped nodes, PBR extensions explicit; import activates first action only. Application: Test every animation clip explicitly and material mapping; bake/customize toon in Godot.

41. [glTF animations](https://github.com/KhronosGroup/glTF-Tutorials/blob/main/gltfTutorial/gltfTutorial_007_Animations.md) — Fact: Node property channels and samplers; STEP/LINEAR/CUBICSPLINE; rotation uses quaternion interpolation. Application: Named clips and loop consistency, baking motion when necessary; test upright scooter and turning.

42. [glTF PBR materials](https://github.com/KhronosGroup/glTF-Tutorials/blob/main/gltfTutorial/gltfTutorial_010_Materials.md) — Fact: Base color, metallic roughness, emissive/AO/normal texture; glTF standard material representation. Application: Bake colors/texture details, assign economical PBR/Toon in Godot; not assume arbitrary Blender nodes export.

43. [glTF meshes](https://github.com/KhronosGroup/glTF-Tutorials/blob/main/gltfTutorial/gltfTutorial_009_Meshes.md) — Fact: Indexed or non-indexed mesh primitives carry geometry attributes and materials. Application: Keep material surfaces compact; inspect actual GLB primitives.

44. [glTF texture sampler](https://github.com/KhronosGroup/glTF-Tutorials/blob/main/gltfTutorial/gltfTutorial_012_TexturesImagesSamplers.md) — Fact: A texture references image and sampler filter/wrap. Application: Check atlas filtering and mipmaps in imported game.

45. [glTF buffers](https://github.com/KhronosGroup/glTF-Tutorials/blob/main/gltfTutorial/gltfTutorial_005_BuffersBufferViewsAccessors.md) — Fact: Buffers and typed accessors describe geometry, skinning and animations. Application: Validate binary ranges and mesh counts.

46. [Unlit material extension](https://github.com/KhronosGroup/glTF/blob/main/extensions/2.0/Khronos/KHR_materials_unlit/README.md) — Fact: Ratified unlit material for stylized anime/mobile applications without lighting. Application: Use limited unlit signs/backdrops, lit courier.

47. [Basis texture extension](https://github.com/KhronosGroup/glTF/blob/main/extensions/2.0/Khronos/KHR_texture_basisu/README.md) — Fact: KTX2/Basis transcodes to GPU-supported format. Application: Optional after importer/quality validation; no required speculative feature.

48. [GPU instancing extension](https://github.com/KhronosGroup/glTF/blob/main/extensions/2.0/Vendor/EXT_mesh_gpu_instancing/README.md) — Fact: Node transform arrays render many identical meshes; instancing possible without extension. Application: Godot MultiMesh spatial clusters for street props.

49. [glTF Validator](https://github.com/KhronosGroup/glTF-Validator) — Fact: Validator reports specification issues and asset statistics as JSON. Application: Validate generated GLB offline where available.

50. [Mesh quantization](https://github.com/KhronosGroup/glTF/blob/main/extensions/2.0/Khronos/KHR_mesh_quantization/README.md) — Fact: SHORT/BYTE can reduce vertex bandwidth; required extension if used. Application: Only enable after actual compatible import.

51. [Meshopt extension](https://github.com/KhronosGroup/glTF/blob/main/extensions/2.0/Vendor/EXT_meshopt_compression/README.md) — Fact: Compressed buffer views and uncompressed fallback possible. Application: Optional, not needed for modest asset.

52. [Texture transform](https://github.com/KhronosGroup/glTF/blob/main/extensions/2.0/Khronos/KHR_texture_transform/README.md) — Fact: UV offset/scale/rotation transform. Application: Inspect tile/atlas coordinates after import.

53. [Clearcoat](https://github.com/KhronosGroup/glTF/blob/main/extensions/2.0/Khronos/KHR_materials_clearcoat/README.md) — Fact: Extra layered protective coating for compatible material. Application: Optional scooter paint high tier; not necessary.

54. [Specular](https://github.com/KhronosGroup/glTF/blob/main/extensions/2.0/Khronos/KHR_materials_specular/README.md) — Fact: Specular parameters supplement metallic-roughness. Application: Use restrained highlights and validate renderer.

55. [Emissive strength](https://github.com/KhronosGroup/glTF/blob/main/extensions/2.0/Khronos/KHR_materials_emissive_strength/README.md) — Fact: Values >1 may affect bloom/tonemapping. Application: Limited lamp/sign accent, no claim of actual indirect light.

56. [Punctual lights](https://github.com/KhronosGroup/glTF/blob/main/extensions/2.0/Khronos/KHR_lights_punctual/README.md) — Fact: Directional, point and spot follow node transforms. Application: Final environment lighting authored in Godot.

57. [Material sheen](https://github.com/KhronosGroup/glTF/blob/main/extensions/2.0/Khronos/KHR_materials_sheen/README.md) — Fact: Layered cloth/fabric sheen. Application: Optional jacket detail only if importer/performance verified.

## Original art & measured performance plan
- Distinct fictional adult courier age 24; fully clothed, fashionable: bob or ponytail auburn with teal hairclip, cream utility jacket, dark teal trousers, comfortable boots and insulated gloves, simple round helmet for scooter, coral satchel/post logo. Original stylized proportions (not celebrity or known anime); expressive eyes, tidy silhouette, no school uniform or fan-service. Design front/side/back model sheet, outfit/color swatches, face expressions and poses before modeling.
- Central hub/post office, curved roads, sakura avenue, canal bridge, corner cafe, residential lanes, distant hills; deliberately compact ~180×220m first playable block (design target). Repeated modular houses/shops, overhead signs and mailbox silhouettes, vegetation/props clustered by block, unique landmarks so delivery navigable. Road markings offset correctly, avoid visual z-fighting.
- In Blender if available: create stylized base and separated clothes/hair/satchel with clean quad loops at shoulders/elbows/knees; economical mesh silhouette, seams UV/atlas and baked painted textures; one deform rig with bone names/rest standardized, 4 weights per vertex as initial target, test walk, seated pose, turning and letter handover. Export selected art with applied transforms, triangulation, rest pose, separate named animation clips, glTF 2 GLB; import wrapper scenes and verify actual materials, front direction, pivots/floor contact and animation. If no Blender available do not pretend a finished rig: procedural mesh/ArrayMesh assets and articulated body only acceptable if genuinely coherent/fleshed 3D, log limitations.
- Cohesive palette: cream plaster, terracotta/copper roofs, sage/mint plants, pink sakura, warm wood, blue river, salmon mailbox insignia. Warm sunny directional key with cool ambient/low fog, controlled toon bands; no heavy GPU screen-effect reliance. Opaque geometry, cutout foliage, sparse petals particles, no pervasive transparent layers. Bent roads/occluder proxies and short camera far; texture atlas & material reuse, MultiMesh grouped spatially, distant low LOD, no huge live GI, optional baked UV2 on static assets. No third-party character/art/music imported without rights.
- Initial measurable budgets, not guaranteed hardware performance: visible triangles ~120k baseline/250k high, hero ~12–25k tris and 2–4 materials, scooter ~4–10k; modular props hundreds to 2k; <120 visible draw calls baseline target; ≤128 MB textures/geometry GPU estimate baseline where measurable, only appropriate 512/1024/2048 world/character atlases. Confirm engine counters and actual target device, reduce by profiling if missed.
- Android quality profiles: Mobile Vulkan on supported hardware / Compatibility fallback; low 30 FPS target scale 0.7–0.8, no MSAA or reduced shadows, medium 0.85 scale/2× MSAA, high 1.0/2–4× only if measured, 60 FPS target when sustained. Static lighting and fog common feature set; no SDFGI/SSR/volumetric fog/TAA/FSR dependency. ASTC high quality only where supported, ETC2 fallback. Keep UI at native density independently, readable under sunlight.
- Acceptance: capture representative game shots (character front/back, ride city, deliver mail, compact town exploration); inspect textures/clipping/rig/LOD popping, 16:9 & taller phones, near/far clipping. Fixed route ~2 min and sustained ≥10 min profile on real low/mid/high Android when possible; log FPS p50/p95/frame time, crashes, thermal/memory; emulator verifies mechanics not physical GPU performance. No claim of physical tests or 4.8 feature availability until confirmed by actual build.
