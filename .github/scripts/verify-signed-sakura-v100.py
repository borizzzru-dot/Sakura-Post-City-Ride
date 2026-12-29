"""Branch-only exact signed release smoke (no debug markers or user data)."""
import argparse
import hashlib
import json
import re
import subprocess
import time
from io import BytesIO
from pathlib import Path
from PIL import Image, ImageChops, ImageStat


def adb(*args, binary=False, timeout=50):
    return subprocess.check_output(["adb", *args], timeout=timeout, text=not binary, stderr=subprocess.PIPE)


def require(ok, explanation):
    if not ok:
        raise AssertionError(explanation)


def wait_until(fn, seconds, desc):
    end = time.monotonic() + seconds
    while time.monotonic() < end:
        try:
            if fn():
                return
        except subprocess.SubprocessError:
            pass
        time.sleep(1)
    raise AssertionError(desc)


def main(args):
    out = Path(args.output)
    out.mkdir(parents=True, exist_ok=True)
    apk = Path(args.apk)
    metadata = json.loads(apk.with_suffix(".json").read_text())
    h = hashlib.sha256()
    with apk.open("rb") as f:
        for chunk in iter(lambda: f.read(1024 * 1024), b""):
            h.update(chunk)
    require(h.hexdigest() == metadata["sha256"], "Artifact hash changed before install")
    require(metadata["package"] == args.package, "Wrong downloaded package")
    pkg = args.package

    def logs():
        return adb("logcat", "-d", "-v", "threadtime", timeout=30)

    def alive():
        return bool(adb("shell", "pidof", pkg).strip())

    def screenshot(name):
        raw = adb("exec-out", "screencap", "-p", binary=True)
        im = Image.open(BytesIO(raw)).convert("RGB")
        require(im.width >= 640 and im.height >= 360 and im.width > im.height,
                f"Game not rendered in landscape: {im.size}")
        sample = im.resize((80, 45))
        require(max(ImageStat.Stat(sample).stddev) > 12, "Blank/uniform screenshot")
        im.save(out / f"{name}.png")
        return im

    def touch(im, x, y, end=None, ms=1000):
        xy = (str(round(im.width*x)), str(round(im.height*y)))
        if end is None:
            adb("shell", "input", "tap", *xy)
        else:
            endxy = (str(round(im.width*end[0])), str(round(im.height*end[1])))
            adb("shell", "input", "swipe", *xy, *endxy, str(ms))

    def launch():
        result = adb("shell", "am", "start", "-W", "-a", "android.intent.action.MAIN",
                     "-c", "android.intent.category.LAUNCHER", "-p", pkg)
        require("Status: ok" in result or "Activity:" in result, result)
        wait_until(alive, 40, "Game process failed to launch")

    def marker(name):
        if args.mode == "qa":
            wait_until(lambda: name in logs(), 40, "Missing real UI event marker: " + name)

    try:
        require("Success" in adb("install", "-r", str(apk), timeout=120), "Package installation failed")
        require("package:"+pkg in adb("shell", "pm", "list", "packages", pkg), "Package not installed")
        adb("logcat", "-c")
        launch()
        marker("SAKURA_QA_MENU_READY")
        time.sleep(4)
        menu = screenshot("01-menu")
        touch(menu, .20, .61)
        marker("SAKURA_QA_START_RIDE")
        time.sleep(4)
        game = screenshot("02-ride")
        diff = ImageStat.Stat(ImageChops.difference(menu.resize((90, 50)), game.resize((90, 50)))).mean
        require(sum(diff)/3 > 3, "No visible change after tapping actual Start menu")
        # Hold the real graphical throttle, then move the steering control.
        def world_delta(left, right):
            # Compare the rendered street/world center, excluding timer, minimap,
            # HUD controls and speed text. Animations alone are not proof of
            # steering sign, but obvious world motion after input is verified.
            def crop(image):
                w, h = image.size
                return image.crop((int(w*.27),int(h*.23),int(w*.73),int(h*.67))).resize((160,80))
            d = ImageStat.Stat(ImageChops.difference(crop(left),crop(right))).mean
            return sum(d)/3
        touch(game, .93, .85, end=(.93, .85), ms=2200)
        marker("SAKURA_QA_THROTTLE")
        moved = screenshot("03-after-throttle")
        throttle_delta = world_delta(game,moved)
        require(throttle_delta > 2.0, f"No visible street movement after holding throttle ({throttle_delta:.2f})")
        touch(moved, .10, .84, end=(.15, .84), ms=1200)
        marker("SAKURA_QA_STEER")
        steered = screenshot("04-after-steer")
        steer_delta = world_delta(moved,steered)
        require(steer_delta > 1.0, f"No visible street change after steering ({steer_delta:.2f})")
        print(f"World-region pixel change: throttle={throttle_delta:.2f}; steer={steer_delta:.2f}")
        require(alive(), "Game stopped after controls")
        adb("shell", "input", "keyevent", "KEYCODE_HOME")
        time.sleep(3)
        launch()
        time.sleep(3)
        screenshot("05-resume")
        require(alive(), "Game stopped on lifecycle resume")
        adb("shell", "am", "force-stop", pkg)
        launch()
        time.sleep(4)
        screenshot("06-relaunch")
        require(alive(), "Game failed after process restart")
        records = logs()
        require("SAKURA_QA_" not in records, "Unexpected debug-only markers in signed release")
        # GDScript errors are game errors even when process does not crash.
        require(not re.search(r"(?i)SCRIPT ERROR:|Parse Error:", records), "Game script error in logcat")
        require(not re.search(r"(?m)FATAL EXCEPTION:[^\n]*\n[^\n]*Process:\s*"+re.escape(pkg)+r"\b", records),
                "Game AndroidRuntime exception")
        print(json.dumps({"package":pkg, "api":adb("shell","getprop","ro.build.version.sdk").strip(),
                          "device_abi":adb("shell","getprop","ro.product.cpu.abi").strip(),
                          "page_size":adb("shell","getconf","PAGESIZE").strip(),
                          "apk_sha256":h.hexdigest(),
                          "mode":args.mode,"real_touch_markers":args.mode=="qa",
                          "screenshots":6, "world_delta_throttle":throttle_delta, "world_delta_steer":steer_delta,"hardware_gpu":False}, indent=2))
    finally:
        try:
            (out / "logcat.txt").write_text(logs(), encoding="utf-8")
        except subprocess.SubprocessError:
            pass


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("apk")
    p.add_argument("--package", required=True)
    p.add_argument("--mode", required=True, choices=["qa", "release"])
    p.add_argument("--output", required=True)
    main(p.parse_args())
