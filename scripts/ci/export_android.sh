#!/usr/bin/env bash
set -euo pipefail
umask 077
mode="${1:-qa}"
: "${RUNNER_TEMP:?Set RUNNER_TEMP to a disposable build workspace}"
keydir="$(mktemp -d "$RUNNER_TEMP/sakura-key.XXXXXX")"
trap 'rm -rf "$keydir"' EXIT
mkdir -p build
if [[ "$mode" == qa ]]; then
  apk=build/Sakura-Post-QA.apk
  preset="Android QA"
  package=ru.borizzzru.sakurapost.qa
  keytool -genkeypair -noprompt -keystore "$keydir/qa.p12" -storetype PKCS12 \
    -alias androiddebugkey -storepass android -keypass android -keyalg RSA -keysize 2048 \
    -validity 730 -dname "CN=Sakura Ephemeral QA" >/dev/null 2>&1
  export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$keydir/qa.p12"
  export GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey
  export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android
  flag=--export-debug
elif [[ "$mode" == unsigned ]]; then
  # Exporter configuration validation still expects at least one valid
  # keystore. This throwaway QA key is not used to sign the production
  # package (Android Unsigned explicitly sets package/signed=false).
  unset GODOT_ANDROID_KEYSTORE_RELEASE_PATH GODOT_ANDROID_KEYSTORE_RELEASE_USER GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD
  keytool -genkeypair -noprompt -keystore "$keydir/config-only-qa.p12" -storetype PKCS12 \
    -alias androiddebugkey -storepass android -keypass android -keyalg RSA -keysize 2048 \
    -validity 730 -dname "CN=Sakura Unsigned Export Config" >/dev/null 2>&1
  export GODOT_ANDROID_KEYSTORE_DEBUG_PATH="$keydir/config-only-qa.p12"
  export GODOT_ANDROID_KEYSTORE_DEBUG_USER=androiddebugkey
  export GODOT_ANDROID_KEYSTORE_DEBUG_PASSWORD=android
  apk=build/Sakura-Post-City-Ride-UNSIGNED.apk
  preset="Android Unsigned"
  package=ru.borizzzru.sakurapost.cityride
  flag=--export-release
elif [[ "$mode" == release ]]; then
  # Production key may only be supplied by the trusted main dispatch job
  # or by a local owner-controlled release build; never generated here.
  : "${SAKURA_ANDROID_KEYSTORE_B64:?Missing stable release keystore secret}"
  : "${SAKURA_ANDROID_KEYSTORE_USER:?Missing stable release key alias}"
  : "${SAKURA_ANDROID_KEYSTORE_PASSWORD:?Missing stable release password}"
  : "${SAKURA_ANDROID_CERT_SHA256:?Missing expected public signing certificate SHA-256}"
  if [[ ! "$SAKURA_ANDROID_CERT_SHA256" =~ ^[A-Fa-f0-9]{64}$ ]]; then
    echo 'Expected certificate SHA-256 must be exactly 64 hexadecimal characters' >&2; exit 1
  fi
  printf '%s' "$SAKURA_ANDROID_KEYSTORE_B64" | base64 --decode >"$keydir/sakura-release.p12"
  test -s "$keydir/sakura-release.p12"
  export GODOT_ANDROID_KEYSTORE_RELEASE_PATH="$keydir/sakura-release.p12"
  export GODOT_ANDROID_KEYSTORE_RELEASE_USER="$SAKURA_ANDROID_KEYSTORE_USER"
  export GODOT_ANDROID_KEYSTORE_RELEASE_PASSWORD="$SAKURA_ANDROID_KEYSTORE_PASSWORD"
  unset SAKURA_ANDROID_KEYSTORE_B64 SAKURA_ANDROID_KEYSTORE_USER SAKURA_ANDROID_KEYSTORE_PASSWORD
  apk=build/Sakura-Post-City-Ride.apk
  preset=Android
  package=ru.borizzzru.sakurapost.cityride
  flag=--export-release
else
  echo 'Usage: export_android.sh qa|unsigned|release' >&2; exit 2
fi
rm -f "$apk"
# Do not upload release engine stderr/stdout as artifacts; the runner owns
# the signing key for only this step, and output is never printed verbosely.
log="$keydir/export.log"
if ! timeout 600 godot --headless --path . "$flag" "$preset" "$apk" >"$log" 2>&1; then
  [[ "$mode" == release ]] || cat "$log" >&2
  echo "Godot $mode export failed" >&2; exit 1
fi
if grep -Eq 'SCRIPT ERROR:|Parse Error:|Failed to export' "$log"; then
  [[ "$mode" == release ]] || cat "$log" >&2
  echo "Godot $mode export reported an error" >&2; exit 1
fi
[[ "$mode" == release ]] || cp "$log" build/godot-qa-export.log
test -s "$apk"
if [[ "$mode" == unsigned ]]; then
  "$ANDROID_HOME/build-tools/36.1.0/zipalign" -P 16 -f 4 "$apk" "$keydir/aligned-unsigned.apk"
  mv "$keydir/aligned-unsigned.apk" "$apk"
fi
python3 scripts/ci/verify_apk.py "$apk" --mode "$mode" --package "$package" --version 1.1.0 --code 2 --target 36
