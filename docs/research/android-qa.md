## Установка версии 1.1.0

Сборка 1.1.0 (код 2) использует отдельный пакет `ru.borizzzru.sakurapost.cityride` и собственный сертификат. APK 1.0.0 остаётся под прежним идентификатором. Первоначальная инструкция ниже относится к 1.0.0; её ожидаемый сертификат и идентификатор не применимы к параллельной установке. При проверке контролируйте совместную установку, а не замену 1.0.0.

# Android build, QA and release research

Verified December 29, 2026: 46 distinct primary pages, opened and inspected (19 Godot, 21 Android, 4 GitHub, Creative Commons, Poly Haven). Redirects counted once; inaccessible guessed URLs excluded. This is one portion of the project's larger 127-source research, not 46 independent website domains. Technical summaries are paraphrased; build and hardware claims require actual tests.

## Recommendations

- Pin Godot **4.8-stable**, verify official editor and export template SHA-256. GDScript and Compatibility renderer for broad mobile GPU support; test Mobile Vulkan only after the base game is stable.
- Official Android 4.8 toolchain: JDK17, SDK platform36, build-tools36.1.0, platform-tools, cmdline tools. NDK29.0.14206865/CMake3.22.1 only needed for custom native/Gradle template builds (not the official prebuilt APK template). Target SDK36; check minSdk actual. No Play publication is included.
- Package `ru.borizzzru.sakurapost`, version 1.0.0/code1, landscape, native 64-bit ARM/x86. QA package `ru.borizzzru.sakurapost.qa` has an installable ephemeral debug signer, distinct app data; never distribute its debug key or treat it as stable. Stable release uses one owner-controlled PKCS12 key, RSA3072, alias `sakura-release`, identical key/store password, via local trusted signing, or the optional trusted main workflow dispatch.
- Repository secrets: `SAKURA_ANDROID_KEYSTORE_B64`, `SAKURA_ANDROID_KEYSTORE_USER`, `SAKURA_ANDROID_KEYSTORE_PASSWORD`; repository variable `SAKURA_ANDROID_CERT_SHA256` is the 64 lowercase hex public cert fingerprint (no colons). Keep protected offline backup of keystore and password; don't print, commit, upload key or use temporary key for production. For the optional secret-backed flow, configure dispatcher input signed_release=true only on trusted main. Local signing does not require repository secrets. Build cannot sign with missing or mismatched key.
- Release artifact contains exact APK, SHA-256, cert/package/version/ABI metadata. The separate exact-byte emulator job verifies SHA and installs it; publish that artifact only after all jobs pass, not a rebuilt file. Do not claim an OS reputation verdict from a signature check, and avoid broad storage/camera/mic/location/contacts permissions. No automatic publishing or third-party asset uploads.
- QA: script/headless catches logical bugs, real graphics/Xvfb checks rendering (not physical GPU), two API-level emulators exercise normal launcher/UI, visible screen, actual touch and lifecycle; exact stable signed file launch on emulator. Physical Android performance, thermals, true multi-touch, sound, install via Android system Package Installer, 16KB real device runtime and upgrade across future stable versions remain physical tests. 30 FPS sustainable floor, optional 60 only when measured, cap render scale, budget texture and draw calls; avoid transparent overdraw, save atomic versioned user:// data on milestone and background; release all touch state on cancel/pause. Use original/CC0 assets with recorded provenance and required notices.

## 1–19: Godot

1. [Official archive](https://godotengine.org/download/archive/) — 4.8 stable 10 Dec 2026; pin engine/templates.
2. [Export Android](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_android.html) — JDK17/exact SDK36 setup, non-debug signing and adaptive icon safe zone; Android preset/CI.
3. [Export projects](https://docs.godotengine.org/en/stable/tutorials/export/exporting_projects.html) — mobile compressed textures differ; select runtime resources only.
4. [Save games](https://docs.godotengine.org/en/stable/tutorials/io/saving_games.html) — identify persistent objects and serializable state; version progress/checkpoint, ConfigFile options.
5. [File paths](https://docs.godotengine.org/en/stable/tutorials/io/data_paths.html) — res:// resources vs writable user://; never write installed assets.
6. [InputEvent](https://docs.godotengine.org/en/stable/tutorials/inputs/inputevent.html) — InputMap abstracts actions, UI routes events; touch/keyboard share controls without double input.
7. [ScreenTouch](https://docs.godotengine.org/en/stable/classes/class_inputeventscreentouch.html) — finger index, press/release/cancel; simultaneous steer/brake/throttle, reset canceled state.
8. [DisplayServer](https://docs.godotengine.org/en/stable/classes/class_displayserver.html) — Android get_display_safe_area returns physical unobscured rect; remap into viewport, HUD inside notches. Headless dummy values are not evidence.
9. [Renderers](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html) — Mobile modern GPU drivers, GL Compatibility low-end devices, Forward+ desktop; design shared features/measure device.
10. [Optimization](https://docs.godotengine.org/en/stable/tutorials/performance/general_optimization.html) — measure continuous slowness, spikes, loading separately; profile worst route.
11. [Android plugins](https://docs.godotengine.org/en/stable/tutorials/platform/android/android_plugin.html) — v2 AAR/Gradle plugins; avoid native SDK unless necessary.
12. [MultiMesh](https://docs.godotengine.org/en/stable/tutorials/performance/using_multimesh.html) — efficient grouped instances, group-level culling; spatial batches of sakura/props. Page warns not updated for 4.8, verify engine behavior.
13. [3D performance](https://docs.godotengine.org/en/stable/tutorials/performance/optimizing_3d_performance.html) — culling, LOD/HLOD and transparent overdraw; divide town into blocks and use opaque materials.
14. [Texture import](https://docs.godotengine.org/en/stable/tutorials/assets_pipeline/importing_images.html) — multiple imported/compressed formats; optimize import dimensions/device.
15. [Quit requests](https://docs.godotengine.org/en/stable/tutorials/inputs/handling_quit_requests.html) — mobile app can be killed suspended; pause/save before background rather than only on exit.
16. [Multiple resolutions](https://docs.godotengine.org/en/stable/tutorials/rendering/multiple_resolutions.html) — base size and stretch; anchored HUD 16:9/20:9/tablets.
17. [Command-line](https://docs.godotengine.org/en/stable/tutorials/editor/command_line_tutorial.html) — import/check/headless export with templates; CI.
18. [Profiler](https://docs.godotengine.org/en/stable/tutorials/scripting/debug/the_profiler.html) — frame/physics/idle measured separately; profile before optimization.
19. [Complying with licenses](https://docs.godotengine.org/en/stable/about/complying_with_licenses.html) — MIT notices and third-party license obligations; bundle credits and notices.

## 20–40: Android

20. [Frame Pacing](https://developer.android.com/games/sdk/frame-pacing) — sync render/display reduces irregular repeated frames; profile Godot first, no unnecessary custom Swappy integration.
21. [Vulkan native engines](https://developer.android.com/games/develop/vulkan/native-engine-support) — available API24, not all devices reliably support Vulkan features; fallback tests.
22. [System tracing](https://developer.android.com/games/optimize) — trace CPU and render delay; 20-second worst-route capture.
23. [Slow sessions](https://developer.android.com/games/optimize/vitals/slow-session) — 20/30 FPS frame-time thresholds after first minute; sustained runtime test.
24. [ADPF](https://developer.android.com/games/optimize/adpf) — thermal/dynamic CPU constraints; 20-minute heat/battery test, quality levels.
25. [uses-permission](https://developer.android.com/guide/topics/manifest/uses-permission-element) — hardware permissions can imply required hardware filter; no unused camera/mic/location/storage/contact access.
26. [App-specific storage](https://developer.android.com/training/data-storage/app-specific) — internal files need no storage permission, removed on uninstall; user:// and upgrade persistence.
27. [Activity lifecycle](https://developer.android.com/guide/components/activities/activity-lifecycle) — background/process death/rotation disrupt progress, release resources, restore.
28. [Display cutouts](https://developer.android.com/develop/ui/views/layout/display-cutout) — safe insets and system bars; test edge-to-edge API35+.
29. [Sign your app](https://developer.android.com/studio/publish/app-signing) — APK needs signature; protect same stable key; Play uses upload key and signing service for AAB.
30. [App Bundles](https://developer.android.com/guide/app-bundle) — Play uses AAB/device splits; separately offer signed standalone APK for direct distribution.
31. [Test app bundle](https://developer.android.com/guide/app-bundle/test) — generate/install device-specific splits with bundletool if Play distribution added; offline first-run.
32. [Play Asset Delivery](https://developer.android.com/guide/playcore/asset-delivery) — install-time, fast-follow, on-demand non-code asset packs; keep first build small and self-contained.
33. [ADB](https://developer.android.com/tools/adb) — real device/emulator install, launch/debug; clean and -r update on synthetic fixture, logcat.
34. [apksigner](https://developer.android.com/tools/apksigner) — verify signature after packaging; alignment before signing; print cert SHA.
35. [Managed devices](https://developer.android.com/studio/test/managed-devices) — consistent provisioning/clean snapshots; API matrix, not hardware guarantees.
36. [Technical quality](https://developer.android.com/quality/technical) — crash, ANR, low-memory, continuity; startup/menu/delivery/upgrade tests.
37. [16KB page sizes](https://developer.android.com/guide/practices/page-sizes) — Android15+ 16KB native pages; check ELF/ZIP alignment and real device/emulator. Current Play update enforcement Feb1 2027.
38. [Target SDK](https://developer.android.com/google/play/requirements/target-sdk) — new apps/updates on Play target API36 from Aug31 2026; target differs from min SDK.
39. [Accessibility](https://developer.android.com/guide/topics/ui/accessibility/apps) — contrast 4.5:1 small or 3:1 large, touch targets 48dp; readable controls with labels, not color alone.
40. [Multitouch](https://developer.android.com/develop/ui/views/touch-and-input/gestures/multi) — stable pointer ID vs shifting index, cancel resets all; test simultaneous camera/steering controls and interruptions.

## 41–46: build security and asset licensing

41. [Workflow secrets](https://docs.github.com/en/actions/how-tos/write-workflows/choose-what-workflows-do/use-secrets) — environment/runner-only secret handling; no private keys in Git.
42. [Artifacts](https://docs.github.com/en/actions/concepts/workflows-and-actions/workflow-artifacts) — preserve binary/test logs/screenshots; exact source commit/digest.
43. [Secure Actions](https://docs.github.com/en/actions/reference/security/secure-use) — minimal token permissions, redaction not guaranteed; pin actions, no PR release credentials.
44. [Release management](https://docs.github.com/en/repositories/releasing-projects-on-github/managing-releases-in-a-repository) — draft with exact tag/assets/release notes; tested matching artifact/sha, no rebuild.
45. [CC0](https://creativecommons.org/publicdomain/zero/1.0/) — copy/modify/distribute commercially, other rights such as trademarks not automatically conveyed; preserve asset origin and author info.
46. [Poly Haven license](https://polyhaven.com/license) — contributed original HDRIs/textures/models licensed CC0, attribution optional; record per-item license and optimize source size.

Additional implementation cross-check (not included in the above 46-source count): [Godot Android export preset class reference](https://docs.godotengine.org/en/stable/classes/class_editorexportplatformandroid.html) and [4.8 official release](https://github.com/godotengine/godot/releases/tag/4.8-stable). 


## Owner-local signing fallback (no signing credential in GitHub)

Trusted `main` builds also export `Android Unsigned` with the production package, version, 64-bit ABIs, same project/resources and non-debug template; `package/signed=false`. The [4.8 exporter source](https://github.com/godotengine/godot/blob/4.8-stable/platform/android/export/export_plugin.cpp) passes this flag to the export helper. A short-lived configuration-only debug keystore satisfies Godot's editor config validation, but the unsigned production output is never signed with it. The workflow runs official zipalign before output verification. Its artifact is explicitly named `sakura-android-UNSIGNED-production-not-installable`; cert is null and unsigned verification requires no v1 signature entries, no APK signing block, and apksigner verification failure. **This file is not installable. Do not publish or send it as the user APK.**

Wait for all QA jobs for the same trusted source commit to pass. Download that commit's artifact and verify the SHA-256 in its JSON/hash file, recording the source commit. On the owner-controlled machine, install official Android SDK [command-line tools](https://developer.android.com/studio) after reviewing applicable SDK license terms. Use [sdkmanager](https://developer.android.com/tools/sdkmanager) with `--sdk_root="$ANDROID_HOME" --install 'build-tools;36.1.0' 'cmdline-tools;latest'` to install official apksigner, zipalign and apkanalyzer. No need for Android Studio IDE or export templates on the signing computer.

With the existing stable owner key (PKCS12, RSA3072, alias sakura-release) and same store/key password kept in a private mode-0600 file, use this procedure. Variables refer only to local file paths, not secret text. Never put password values into shell history, process arguments, commands, Git, issue text, screenshots, or artifacts. Keep the backup and access under owner control.

```bash
set -euo pipefail
umask 077
# e.g. SAKURA_LOCAL_KEYSTORE and SAKURA_LOCAL_PASSWORD_FILE point to
# existing private files outside the repo; do not echo their contents.
test -r "$SAKURA_LOCAL_KEYSTORE"
test -r "$SAKURA_LOCAL_PASSWORD_FILE"
test -n "$SAKURA_ANDROID_CERT_SHA256"  # public cert digest, 64 hex, no colons
cd /path/to/verified/downloaded/artifact
sha256sum -c Sakura-Post-City-Ride-UNSIGNED.sha256
tools="$ANDROID_HOME/build-tools/36.1.0"
"$tools/zipalign" -P 16 -f 4 Sakura-Post-City-Ride-UNSIGNED.apk aligned-unsigned.apk
"$tools/apksigner" sign --ks "$SAKURA_LOCAL_KEYSTORE" --ks-type PKCS12 \
    --ks-key-alias sakura-release \
    --ks-pass "file:$SAKURA_LOCAL_PASSWORD_FILE" \
    --key-pass "file:$SAKURA_LOCAL_PASSWORD_FILE" \
    --out Sakura-Post-City-Ride-v1.0.0.apk aligned-unsigned.apk
"$tools/apksigner" verify --verbose --print-certs Sakura-Post-City-Ride-v1.0.0.apk
"$tools/zipalign" -c -P 16 4 Sakura-Post-City-Ride-v1.0.0.apk
```

Compare the **exact** printed signer SHA-256 to the previously pinned owner public certificate; only verified expected signer accepted. Before release use the repository verifier on the final signed APK, with its `release` mode, pinned certificate environment variable, correct package/version/target and source commit. Example from repo root (change file location to the verified artifact path):

```bash
export SAKURA_ANDROID_CERT_SHA256 GITHUB_SHA  # public expected cert digest and exact source SHA
python3 scripts/ci/verify_apk.py /path/to/Sakura-Post-City-Ride-v1.0.0.apk \
    --mode release --package ru.borizzzru.sakurapost --version 1.0.0 --code 1 --target 36
```

Never change ZIP contents after signing. Retain verifier JSON and final SHA-256 alongside the **signed** APK. Verify the actual final signed file on Android where available, or perform a separate exact published-byte diagnostic on a disposable emulator; QA debug APK verifies project behavior but does not itself prove release signing/install. If GitHub uploader uses a browser, upload only the verified APK/hash and public metadata, never the keystore/password/aligned unsigned intermediate. Use the ordinary Android package installer without disabling Play Protect.

### Prebuilt template target SDK
The exact [Godot 4.8-stable Android build configuration](https://github.com/godotengine/godot/blob/4.8-stable/platform/android/java/app/config.gradle) sets target SDK 36, min SDK 24 and build-tools 36.1.0. Godot's prebuilt-template exporter rejects an explicit target SDK override when Gradle Build is disabled, so the preset keeps the override empty. The APK verifier still requires the emitted manifest's target SDK to be exactly 36.
