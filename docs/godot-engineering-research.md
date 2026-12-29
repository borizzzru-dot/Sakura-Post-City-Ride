# Sakura Post: City Ride — Godot 4.8 engineering research

42 distinct official versioned primary pages opened and inspected before coding, canonical URLs deduplicated. Deeper re-opens excluded from count. Decisions paraphrased.

| # | Source | Decision |
|---:|---|---|
| 1 | [CharacterBody3D](https://docs.godotengine.org/en/4.8/classes/class_characterbody3d.html) | Script-driven wall/slope handling; use arcade scooter velocity with move_and_slide and gravity. |
| 2 | [SpringArm3D](https://docs.godotengine.org/en/4.8/classes/class_springarm3d.html) | Sweep collision shape along Z; margin and excluded rider collider prevent clipping. |
| 3 | [Third-person spring arm](https://docs.godotengine.org/en/4.8/tutorials/3d/spring_arm.html) | Camera direct child enables near-plane collision shape; orbit pivot independently. |
| 4 | [Camera3D](https://docs.godotengine.org/en/4.8/classes/class_camera3d.html) | One active camera per viewport; configure FOV and near/far, avoid extra viewport for map. |
| 5 | [Input](https://docs.godotengine.org/en/4.8/classes/class_input.html) | Input Map actions unify keyboard/gamepad; global action state ignores UI handled flags, clear held actions on pause. |
| 6 | [InputEventScreenTouch](https://docs.godotengine.org/en/4.8/classes/class_inputeventscreentouch.html) | Finger index, pressed and canceled state support simultaneous steering and throttle. |
| 7 | [InputEventScreenDrag](https://docs.godotengine.org/en/4.8/classes/class_inputeventscreendrag.html) | Finger-index drag; screen_relative is resolution-independent for touch aiming, viewport position for joystick. |
| 8 | [TouchScreenButton](https://docs.godotengine.org/en/4.8/classes/class_touchscreenbutton.html) | Multitouch gameplay buttons, but Node2D lacks anchors; use custom responsive touch placement. |
| 9 | [Player scene and input](https://docs.godotengine.org/en/4.8/getting_started/first_3d_game/02.player_input.html) | CharacterBody3D root and separate visual pivot; imported GLB models supported. |
| 10 | [Introduction to 3D](https://docs.godotengine.org/en/4.8/tutorials/3d/introduction_to_3d.html) | Node3D, actual camera, world environment and lights, not editor preview. |
| 11 | [Physics introduction](https://docs.godotengine.org/en/4.8/tutorials/physics/physics_introduction.html) | Collision bodies differ; physics not deterministic. Game state tests should verify rules rather than exact replay. |
| 12 | [Area3D](https://docs.godotengine.org/en/4.8/classes/class_area3d.html) | Primitive trigger detects enter/exit. Validate active mailbox, range, speed and duplicate prevention. |
| 13 | [StaticBody3D](https://docs.godotengine.org/en/4.8/classes/class_staticbody3d.html) | Static floor/building walls collide; simplified environment collider volumes. |
| 14 | [CollisionShape3D](https://docs.godotengine.org/en/4.8/classes/class_collisionshape3d.html) | Set actual shape dimensions, don't nonuniformly scale collision nodes. |
| 15 | [VehicleBody3D](https://docs.godotengine.org/en/4.8/classes/class_vehiclebody3d.html) | Raycast car class has known issues; use CharacterBody3D arcade scooter with visual lean/wheels. |
| 16 | [Node](https://docs.godotengine.org/en/4.8/classes/class_node.html) | Lifecycle: children ready first; modular nodes, initialize once and clean up. |
| 17 | [SceneTree](https://docs.godotengine.org/en/4.8/classes/class_scenetree.html) | Game loop, pause and scene reload; explicit session reset. |
| 18 | [PackedScene](https://docs.godotengine.org/en/4.8/classes/class_packedscene.html) | Preload and instantiate reusable scenes, only owned nodes included in packed scene. |
| 19 | [GDScript reference](https://docs.godotengine.org/en/4.8/tutorials/scripting/gdscript/gdscript_basics.html) | Typed classes, enums, signals and variables; avoid inferred Variant warnings. |
| 20 | [Node instances](https://docs.godotengine.org/en/4.8/tutorials/scripting/nodes_and_scene_instances.html) | Get nodes in ready; reusable scene templates and safe disposal. |
| 21 | [Signals](https://docs.godotengine.org/en/4.8/getting_started/step_by_step/signals.html) | Typed signals decouple delivery logic, score, HUD and shift complete. |
| 22 | [Timer](https://docs.godotengine.org/en/4.8/classes/class_timer.html) | Pause-aware timeouts and notifications, use delta for shifts. |
| 23 | [Saving games](https://docs.godotengine.org/en/4.8/tutorials/io/saving_games.html) | Persist only logical score/progression; ConfigFile settings or versioned JSON. |
| 24 | [FileAccess](https://docs.godotengine.org/en/4.8/classes/class_fileaccess.html) | Use private user:// paths, check failures, flush; ResourceLoader for packed resources. |
| 25 | [JSON](https://docs.godotengine.org/en/4.8/classes/class_json.html) | Check parse result and expected data types; clamp and validate save. |
| 26 | [Autoload](https://docs.godotengine.org/en/4.8/tutorials/scripting/singletons_autoload.html) | Persistent scores/settings between scenes, autoload initialized early. |
| 27 | [CanvasLayer](https://docs.godotengine.org/en/4.8/classes/class_canvaslayer.html) | Independent HUD and lightweight top-down 2D map. |
| 28 | [Size and anchors](https://docs.godotengine.org/en/4.8/tutorials/ui/size_and_anchors.html) | Responsive landscape-wide status and touch controls, support 16:9/20:9. |
| 29 | [Using Containers](https://docs.godotengine.org/en/4.8/tutorials/ui/gui_containers.html) | VBox/HBox/Margin controls manage child positioning for menus/results. |
| 30 | [Multiple resolutions](https://docs.godotengine.org/en/4.8/tutorials/rendering/multiple_resolutions.html) | Base design size/stretch UI while 3D fills viewport, avoid fixed screen pixel assumptions. |
| 31 | [Exporting for Android](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_for_android.html) | 4.8 SDK auto-setup, manual JDK17/API36/build-tools36.1.0/NDK29; prebuilt APK template; private stable signing key, no passwords in public Git. |
| 32 | [Exporting projects](https://docs.godotengine.org/en/4.8/tutorials/export/exporting_projects.html) | Exact matching export templates and preset, Android APK instead of source-only. |
| 33 | [Command line](https://docs.godotengine.org/en/4.8/tutorials/editor/command_line_tutorial.html) | Use --headless --editor --import, --path, --quit-after, --export-debug/-release, collision/profiling options; headless logic not graphics. |
| 34 | [Optimizing 3D](https://docs.godotengine.org/en/4.8/tutorials/performance/optimizing_3d_performance.html) | Occlusion, LOD, explicit MultiMesh on Mobile/Compatibility; automatic instancing only Forward+; limited sun/shadows. |
| 35 | [Renderers](https://docs.godotengine.org/en/4.8/tutorials/rendering/renderers.html) | Mobile for newer Vulkan, Compatibility broad OpenGL; choose compatible feature set and profile. |
| 36 | [GPU optimization](https://docs.godotengine.org/en/4.8/tutorials/performance/gpu_optimization.html) | Group material/mesh draws, limit transparent overdraw, measure device-specific GPU time. |
| 37 | [WorldEnvironment](https://docs.godotengine.org/en/4.8/classes/class_worldenvironment.html) | One global lighting/background/ambient environment; no heavy effects required. |
| 38 | [DirectionalLight3D](https://docs.godotengine.org/en/4.8/classes/class_directionallight3d.html) | One directional sun; lower shadow distance and split count. |
| 39 | [MultiMeshInstance3D](https://docs.godotengine.org/en/4.8/classes/class_multimeshinstance3d.html) | Batch repeated trees/grass/props in shared meshes; simple separate colliders if needed. |
| 40 | [Rendering limitations](https://docs.godotengine.org/en/4.8/tutorials/3d/3d_rendering_limitations.html) | Typical mobile 4096 tex limit; use modest power-of-two atlases. |
| 41 | [Pause/process mode](https://docs.godotengine.org/en/4.8/tutorials/scripting/pausing_games.html) | SceneTree.paused stops physics; pause UI always/when-paused, clear input before resume. |
| 42 | [DisplayServer](https://docs.godotengine.org/en/4.8/classes/class_displayserver.html) | Android safe area uses physical screen coordinates; convert to logical UI; headless safe area dummy. |

## Architecture before implementation

Offline original 3D courier Sakura, adult 23–25, fashionable fully clothed anime postal uniform with detailed face/hair/body, pastel electric scooter, small stylized town, 6+ distinct delivery addresses per shift. Arcade CharacterBody3D acceleration/brake/turn/lean, spring-arm camera, real collisions, trigger interaction requires proximity + low speed + current mailbox; unique delivery IDs and bonuses, score/route progression, clear tutorial/menu, pause/restart/summary, validated persistent high score. Separate world, rider, session/route, HUD/input, score store. Responsive multitouch landscape and actual desktop keyboard path. Mobile-friendly opaque materials, one sun, soft ambient, batch foliage and prop geometry, avoid heavy post effects, no network permissions or copied IP. Headless engine import and end-to-end scripted shift tests; actual graphical Xvfb/Mesa screenshot and Android export/install/run via CI; physical phone GPU benchmark if available.

## Local environment read-only inspection

Godot executable exact 4.8.stable.official.6b1d9928d and Blender 4.3.2 are installed. Python Pillow, NumPy, SciPy available; Java 21 currently installed, no JDK17/SDK/adb/emulator/Xvfb discovered; no KVM/GPU device. Use local Godot headless/Blender and CI Linux virtual display, Android SDK/API36+JDK17/export template setup. No project code created yet.
