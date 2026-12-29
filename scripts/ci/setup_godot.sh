#!/usr/bin/env bash
set -euo pipefail
: "${RUNNER_TEMP:?Set RUNNER_TEMP to a disposable build workspace}"
: "${ANDROID_HOME:?Set ANDROID_HOME to Android SDK root}"
: "${JAVA_HOME:?Set JAVA_HOME to JDK 17}"
engine_dir="$RUNNER_TEMP/sakura-godot"
mkdir -p "$engine_dir" "${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.8.stable" "${XDG_CONFIG_HOME:-$HOME/.config}/godot"
repo=https://github.com/godotengine/godot/releases/download/4.8-stable
download_verified() {
  local name="$1" digest="$2" dest="$engine_dir/$1"
  if ! test -f "$dest" || ! printf '%s  %s\n' "$digest" "$dest" | sha256sum -c - >/dev/null; then
    rm -f "$dest.part"
    curl --fail --silent --show-error --location --retry 3 --proto '=https' --proto-redir '=https' "$repo/$name" -o "$dest.part"
    printf '%s  %s\n' "$digest" "$dest.part" | sha256sum -c -
    mv "$dest.part" "$dest"
  fi
  printf '%s  %s\n' "$digest" "$dest" | sha256sum -c -
}
download_verified Godot_v4.8-stable_linux.x86_64.zip df6cc1aa1dab73ae61bfe9607a4cbcd8e9d8312f1c2792bc7234c2c3bb3b8893
download_verified Godot_v4.8-stable_export_templates.tpz b8469c093e25fab3b78c8e3e12474cd962550116ba363eac7bb83adc9c730c78
unzip -jo "$engine_dir/Godot_v4.8-stable_linux.x86_64.zip" Godot_v4.8-stable_linux.x86_64 -d "$engine_dir"
chmod +x "$engine_dir/Godot_v4.8-stable_linux.x86_64"
"$engine_dir/Godot_v4.8-stable_linux.x86_64" --version | grep -E '^4\.8\.stable(\.|$)'
unzip -jo "$engine_dir/Godot_v4.8-stable_export_templates.tpz" 'templates/android_debug.apk' 'templates/android_release.apk' 'templates/android_source.zip' 'templates/version.txt' -d "${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.8.stable"
for f in android_debug.apk android_release.apk; do test -s "${XDG_DATA_HOME:-$HOME/.local/share}/godot/export_templates/4.8.stable/$f"; done
# Prebuilt templates do not need NDK/CMake. Exact official versions are
# installed only if building custom Gradle/native templates later.
sdkmanager --install "platform-tools" "platforms;android-36" "build-tools;36.1.0"
if [[ "${SAKURA_NATIVE_TOOLCHAIN:-0}" == 1 ]]; then
  sdkmanager --install "ndk;29.0.14206865" "cmake;3.22.1"
fi
test -x "$ANDROID_HOME/build-tools/36.1.0/apksigner"
test -x "$ANDROID_HOME/cmdline-tools/latest/bin/apkanalyzer"
# Runner-only editor settings, never project files or signing passwords.
python3 - "$JAVA_HOME" "$ANDROID_HOME" "${XDG_CONFIG_HOME:-$HOME/.config}/godot/editor_settings-4.8.tres" <<'PY'
import json, sys
from pathlib import Path
java,sdk,path=sys.argv[1:]
Path(path).write_text('[gd_resource type="EditorSettings" format=3]\n\n[resource]\nexport/android/java_sdk_path = '+json.dumps(java)+'\nexport/android/android_sdk_path = '+json.dumps(sdk)+'\n', encoding='utf-8')
PY
if [[ -n "${GITHUB_PATH:-}" ]]; then
  echo "$engine_dir" >> "$GITHUB_PATH"
  echo "$ANDROID_HOME/build-tools/36.1.0" >> "$GITHUB_PATH"
  echo "$ANDROID_HOME/cmdline-tools/latest/bin" >> "$GITHUB_PATH"
fi
ln -sf "$engine_dir/Godot_v4.8-stable_linux.x86_64" "$engine_dir/godot"
