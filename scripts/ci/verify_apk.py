"""Fail-closed APK checks against actual shipped manifest and certificate."""
import argparse
import hashlib
import json
import os
import re
import subprocess
import tempfile
import zipfile
from pathlib import Path
from xml.etree import ElementTree as ET

ANDROID = "{http://schemas.android.com/apk/res/android}"
SAFE_NORMAL = {"android.permission.WAKE_LOCK", "android.permission.VIBRATE"}


def run(*args):
    return subprocess.check_output(args, text=True, stderr=subprocess.STDOUT)


def require(condition, explanation):
    if not condition:
        raise SystemExit(explanation)


def protected_profile_receiver(component):
    # Official AndroidX ProfileInstaller is invoked by the system/shell for
    # baseline-profile installation. DUMP is a privileged signature-level
    # permission; the exception is never for a general exported receiver.
    # Source: https://android.googlesource.com/platform/frameworks/support/+/refs/heads/androidx-main/profileinstaller/profileinstaller/src/main/AndroidManifest.xml
    if (component.tag != "receiver" or component.attrib.get(ANDROID + "name") !=
            "androidx.profileinstaller.ProfileInstallReceiver" or
            component.attrib.get(ANDROID + "permission") != "android.permission.DUMP"):
        return False
    allowed = {"androidx.profileinstaller.action." + action for action in
               ("INSTALL_PROFILE", "SKIP_FILE", "SAVE_PROFILE", "BENCHMARK_OPERATION")}
    filters = component.findall("intent-filter")
    if not filters:
        return False
    for f in filters:
        actions = {a.attrib.get(ANDROID + "name") for a in f.findall("action")}
        if not actions or not actions <= allowed or f.findall("data") or f.findall("category"):
            return False
    return True


def verify(args):
    apk = Path(args.apk).resolve()
    require(apk.is_file() and 0 < apk.stat().st_size <= 300 * 1024 * 1024,
            "Missing APK or initial 300 MiB size budget exceeded")
    sdk = Path(os.environ["ANDROID_HOME"])
    tools = sdk / "build-tools" / "36.1.0"
    analyzer = Path(os.environ.get("SAKURA_APKANALYZER", str(sdk / "cmdline-tools" / "latest" / "bin" / "apkanalyzer")))
    if not (analyzer.is_file() and os.access(analyzer, os.X_OK)):
        candidates = sorted(sdk.glob("cmdline-tools/*/bin/apkanalyzer"))
        analyzer = next((p for p in reversed(candidates) if p.is_file() and os.access(p, os.X_OK)), analyzer)
    require(analyzer.is_file() and os.access(analyzer, os.X_OK), "Android apkanalyzer unavailable")
    if args.mode == "unsigned":
        # Fail unless the actual package contains no v1 signature records
        # and no v2/v3 signing block, and apksigner does not verify it.
        with zipfile.ZipFile(apk) as raw:
            require(not any(re.fullmatch(r"META-INF/[^/]+\.(RSA|DSA|EC|SF)", n, re.I)
                            for n in raw.namelist()), "Unsigned APK unexpectedly has v1 signature records")
            with apk.open("rb") as f:
                require(raw.start_dir >= 16, "Invalid APK central directory")
                f.seek(raw.start_dir - 16)
                require(f.read(16) != b"APK Sig Block 42", "Unsigned APK unexpectedly signed")
        result = subprocess.run([str(tools / "apksigner"), "verify", str(apk)],
                                stdout=subprocess.PIPE, stderr=subprocess.STDOUT, text=True)
        require(result.returncode != 0, "Unsigned APK unexpectedly verifies as signed")
        cert = None
    else:
        sig = run(str(tools / "apksigner"), "verify", "--verbose", "--print-certs", str(apk))
        certs = re.findall(r"Signer #\d+ certificate SHA-256 digest:\s*([0-9a-fA-F]{64})", sig)
        require(len(certs) == 1, "Expected exactly one verified signing certificate")
        cert = certs[0].lower()
    if args.mode == "release":
        expected = os.environ.get("SAKURA_ANDROID_CERT_SHA256", "").lower()
        require(re.fullmatch(r"[0-9a-f]{64}", expected) and cert == expected,
                "Release signer does not match pinned public certificate digest")
    # Native .so ZIP alignment is checked; this is distinct from ELF alignment.
    run(str(tools / "zipalign"), "-c", "-P", "16", "4", str(apk))
    xml = run(str(analyzer), "manifest", "print", str(apk))
    manifest = ET.fromstring(xml)
    require(manifest.attrib.get("package") == args.package, "Unexpected Android package ID")
    require(manifest.attrib.get(ANDROID + "versionName") == args.version, "Unexpected versionName")
    require(manifest.attrib.get(ANDROID + "versionCode") == str(args.code), "Unexpected versionCode")
    sdk_node = manifest.find("uses-sdk")
    require(sdk_node is not None, "Missing uses-sdk")
    require(int(sdk_node.attrib.get(ANDROID + "targetSdkVersion", 0)) == args.target,
            "Target SDK does not match API 36")
    min_sdk = int(sdk_node.attrib.get(ANDROID + "minSdkVersion", 0))
    require(23 <= min_sdk <= 30, "Unexpected min SDK, API 30 test compatibility lost")
    app = manifest.find("application")
    require(app is not None, "Missing application manifest")
    is_debug = app.attrib.get(ANDROID + "debuggable", "false") in {"true", "1", "0xffffffff"}
    require(is_debug == (args.mode == "qa"), "Wrong debuggable state in APK")
    allowed = set(SAFE_NORMAL)
    # A template/AndroidX may declare an app-local signature-only receiver
    # permission. It cannot grant access to other apps' data.
    expected_custom = args.package + ".DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION"
    for p in manifest.findall("permission"):
        if p.attrib.get(ANDROID + "name") == expected_custom and p.attrib.get(
                ANDROID + "protectionLevel") in {"signature", "2", "0x2", "0x00000002"}:
            allowed.add(expected_custom)
    if args.mode == "qa":
        allowed.add("android.permission.INTERNET")  # Debug templates only.
    perms = sorted({p.attrib[ANDROID + "name"] for p in manifest
                    if p.tag.startswith("uses-permission") and ANDROID + "name" in p.attrib})
    require(set(perms) <= allowed, "Unexpected permissions in manifest: " + ", ".join(sorted(set(perms) - allowed)))
    # Only a real launchable game activity is expected; avoid exported providers,
    # services or other activities that could expose private game state.
    launcher = []
    for component in app:
        if component.tag not in {"activity", "activity-alias", "receiver", "provider", "service"}:
            continue
        is_launcher = any(
            any(a.attrib.get(ANDROID + "name") == "android.intent.action.MAIN" for a in f.findall("action"))
            and any(c.attrib.get(ANDROID + "name") == "android.intent.category.LAUNCHER" for c in f.findall("category"))
            for f in component.findall("intent-filter"))
        if is_launcher:
            launcher.append(component)
        require(component.attrib.get(ANDROID + "exported") not in {"true", "1"} or
                is_launcher or protected_profile_receiver(component),
                "Unexpected exported component: " + str(component.attrib.get(ANDROID + "name")))
    require(len(launcher) == 1, "Expected exactly one launchable game activity")
    # Android activity aliases inherit activities' orientation. The alias
    # itself cannot declare screenOrientation; resolve its exact target.
    activity = launcher[0]
    def canonical_name(name):
        if name.startswith("."):
            return args.package + name
        return name if "." in name else args.package + "." + name
    if activity.tag == "activity-alias":
        target = activity.attrib.get(ANDROID + "targetActivity", "")
        require(bool(target), "Launcher alias has no target activity")
        matches = [a for a in app.findall("activity")
                   if canonical_name(a.attrib.get(ANDROID + "name", "")) == canonical_name(target)]
        require(len(matches) == 1, "Launcher alias target absent or ambiguous: " + target)
        activity = matches[0]
    orient = activity.attrib.get(ANDROID + "screenOrientation", "")
    print("Launcher manifest orientation:", json.dumps({
        "launcher": launcher[0].attrib.get(ANDROID + "name"),
        "launcher_tag": launcher[0].tag,
        "target": activity.attrib.get(ANDROID + "name"),
        "orientation": orient,
        "activities": [{"name": a.attrib.get(ANDROID + "name"),
                        "orientation": a.attrib.get(ANDROID + "screenOrientation")}
                       for a in app.findall("activity")]
    }))
    require(orient in {"landscape", "sensorLandscape", "reverseLandscape", "0", "6", "8", "0x0", "0x6", "0x8",
                       "0x00000000", "0x00000006", "0x00000008"},
            "Expected a landscape launcher activity; got " + orient)
    with zipfile.ZipFile(apk) as archive, tempfile.TemporaryDirectory(prefix="sakura-elf-") as td:
        names = archive.namelist()
        libs = [n for n in names if re.fullmatch(r"lib/[^/]+/[^/]+\.so", n)]
        abis = sorted({n.split("/")[1] for n in libs})
        require(abis == ["arm64-v8a", "x86_64"], "Expected universal 64-bit ARM and x86 package")
        for abi in abis:
            require(f"lib/{abi}/libgodot_android.so" in libs, "Missing Godot native library for " + abi)
        # Ensure no test source, key or developer secret files were exported.
        forbidden = [n for n in names if re.search(r"(^|/)(tests|\.github)(/|$)|\.(jks|keystore|p12|pem|pk8)$", n, re.I)]
        require(not forbidden, "Unexpected private/test artifact in APK: " + ", ".join(forbidden))
        for i, lib in enumerate(libs):
            member = archive.getinfo(lib)
            require(member.file_size <= 150 * 1024 * 1024, "Unbounded native library")
            path = Path(td) / f"{i}.so"
            with archive.open(member) as source, path.open("wb") as dest:
                for chunk in iter(lambda: source.read(1024 * 1024), b""):
                    dest.write(chunk)
            elf = run("readelf", "-lW", str(path))
            aligns = [int(line.split()[-1], 0) for line in elf.splitlines()
                      if line.strip().startswith("LOAD ")]
            require(aligns and min(aligns) >= 16384, "16 KiB ELF LOAD alignment missing: " + lib)
            path.unlink()
    h = hashlib.sha256()
    with apk.open("rb") as source:
        for chunk in iter(lambda: source.read(1024 * 1024), b""):
            h.update(chunk)
    report = {
        "apk": apk.name, "sha256": h.hexdigest(), "size": apk.stat().st_size,
        "certificate_sha256": cert, "package": args.package, "version_name": args.version,
        "version_code": args.code, "target_sdk": args.target, "min_sdk": min_sdk,
        "debuggable": is_debug, "permissions": perms, "abis": abis,
        "alignment_16k": True, "source_commit": os.environ.get("GITHUB_SHA", ""),
        "classification": {"qa": "internal-qa-temporary-key", "unsigned": "unsigned-not-installable", "release": "stable-owner-key"}[args.mode],
    }
    apk.with_suffix(".sha256").write_text(h.hexdigest() + "  " + apk.name + "\n")
    apk.with_suffix(".json").write_text(json.dumps(report, ensure_ascii=False, indent=2) + "\n")
    print(json.dumps(report, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    parser = argparse.ArgumentParser()
    parser.add_argument("apk")
    parser.add_argument("--mode", required=True, choices=("qa", "unsigned", "release"))
    parser.add_argument("--package", required=True)
    parser.add_argument("--version", required=True)
    parser.add_argument("--code", required=True, type=int)
    parser.add_argument("--target", required=True, type=int)
    verify(parser.parse_args())
