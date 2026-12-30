"""Run against a disposable Android emulator; uses the actual launcher and touch UI."""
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

    def raw_touch(im,x,y):
        # Emulator-console hardware MT contact; verify with actual start
        # marker first, so this cannot silently stand in for a mouse tap.
        axes = adb("shell","getevent","-lp")
        if "ABS_MT_POSITION_X" not in axes:
            try:
                axes = adb("shell","su","0","getevent","-lp")
            except subprocess.SubprocessError:
                pass
        devs = re.split(r"add device \d+:",axes)
        device = next((d for d in devs if "ABS_MT_POSITION_X" in d and "ABS_MT_POSITION_Y" in d and "INPUT_PROP_DIRECT" in d),None)
        if device is None:
            device = next((d for d in devs if "ABS_MT_POSITION_X" in d and "ABS_MT_POSITION_Y" in d),None)
        print("RAW_HW axes",axes[:8000])
        require(device is not None,"No direct MT device found in emulator")
        def limits(axis):
            m = re.search(axis+r"[^\n]*?min (-?\d+), max (-?\d+)",device)
            require(m is not None,"No calibrated axis "+axis)
            return int(m.group(1)),int(m.group(2))
        xmin,xmax=limits("ABS_MT_POSITION_X");ymin,ymax=limits("ABS_MT_POSITION_Y")
        # Landscape rotation=1 maps native portrait X to inverted display Y.
        logical_x=round(xmin+(1-y)*(xmax-xmin))
        logical_y=round(ymin+x*(ymax-ymin))
        print("RAW_HW",device.splitlines()[0],"range",xmin,xmax,ymin,ymax,"xy",logical_x,logical_y)
        down=["EV_ABS:ABS_MT_SLOT:0","EV_ABS:ABS_MT_TRACKING_ID:42",
              f"EV_ABS:ABS_MT_POSITION_X:{logical_x}",f"EV_ABS:ABS_MT_POSITION_Y:{logical_y}",
              "EV_ABS:ABS_MT_PRESSURE:80","EV_KEY:BTN_TOUCH:1","EV_SYN:0:0"]
        up=["EV_ABS:ABS_MT_SLOT:0","EV_ABS:ABS_MT_TRACKING_ID:-1","EV_ABS:ABS_MT_PRESSURE:0","EV_KEY:BTN_TOUCH:0","EV_SYN:0:0"]
        require("OK" in adb("emu","event","send",*down),"Hardware down not accepted")
        time.sleep(.18)
        require("OK" in adb("emu","event","send",*up),"Hardware up not accepted")

    def launch():
        result = adb("shell", "am", "start", "-W", "-a", "android.intent.action.MAIN",
                     "-c", "android.intent.category.LAUNCHER", "-p", pkg)
        require("Status: ok" in result or "Activity:" in result, result)
        wait_until(alive, 40, "Game process failed to launch")
        wait_until(lambda: any(pkg in line for line in adb("shell","dumpsys","window").splitlines() if "mCurrentFocus=" in line), 45, "Game window did not gain focus")

    def marker(name):
        if args.mode == "qa":
            wait_until(lambda: name in logs(), 120, "Missing real UI event marker: " + name)

    def primary_button(im, centered=False):
        scan = im.resize((320,180))
        groups = []
        for y in range(8,172):
            line = []
            for x in (range(75,245) if centered else range(5,142)):
                r,g,b = scan.getpixel((x,y))
                if r > 190 and 120 < g < 230 and b < 170 and r > g and g-b > 40:
                    line.append(x)
            if len(line) >= 64:
                if not groups or y > groups[-1][-1][0]+1:
                    groups.append([])
                groups[-1].append((y,line))
        if not groups:
            return None
        target = max(groups,key=len)
        if len(target) < 4:
            return None
        mid = target[len(target)//2]
        return ((min(mid[1])+max(mid[1]))/640,mid[0]/180)

    def wait_menu(name, centered=False):
        # Scene can signal _ready before the first GPU frame reaches SurfaceFlinger.
        # Wait for the actual button to appear, not merely the Godot splash.
        end = time.monotonic()+135
        while time.monotonic()<end:
            raw = adb("exec-out","screencap","-p",binary=True)
            im = Image.open(BytesIO(raw)).convert("RGB")
            if im.width>im.height and im.width>=640 and im.height>=360:
                im.save(out/f"{name}.png")
                target = primary_button(im,centered)
                if target is not None:
                    return im,target
            time.sleep(2)
        raise AssertionError(("Pause" if centered else "Story")+" menu was not drawn within 135 s")

    try:
        # This is a disposable AVD, not a user's phone. Keep actual 20:9 ratio
        # but use 720p to avoid starving a CPU-only graphics backend.
        adb("shell","wm","size","720x1600")
        adb("shell","wm","density","240")
        adb("shell","settings","put","secure","immersive_mode_confirmations","confirmed")
        # Stabilize the test display before launching the native activity.
        # Avoid emulator-specific configuration recreation while Godot starts.
        adb("shell","settings","put","system","accelerometer_rotation","0")
        adb("shell","settings","put","system","user_rotation","1")
        time.sleep(4)
        require("Success" in adb("install", "-r", str(apk), timeout=120), "Package installation failed")
        require("package:"+pkg in adb("shell", "pm", "list", "packages", pkg), "Package not installed")
        adb("logcat", "-c")
        launch()
        marker("SAKURA_QA_MENU_READY")
        menu,target = wait_menu("01-menu")
        raw_touch(menu,*target)
        marker("SAKURA_QA_START_RIDE")
        end = time.monotonic()+100
        game = None
        while time.monotonic()<end:
            im = screenshot("02-ride")
            diff = ImageStat.Stat(ImageChops.difference(menu.resize((90,50)),im.resize((90,50)))).mean
            world = im.crop((int(im.width*.28),int(im.height*.32),int(im.width*.72),int(im.height*.72))).resize((120,80))
            world_variation = max(ImageStat.Stat(world).stddev)
            if primary_button(im) is None and sum(diff)/3>3 and world_variation>14:
                game = im
                break
            time.sleep(2)
        require(game is not None,"No distinct ride frame after tapping story")
        # Stationary A/B arm: never touch throttle or steering before Home.
        screenshot("03-stationary")
        time.sleep(3)
        for line in adb("shell","dumpsys","input").splitlines():
            if "TouchState" in line:
                print("DIAGNOSTIC before HOME",line.strip())
        foreground_count = logs().count("SAKURA_QA_APP_FOREGROUND") if args.mode=="qa" else 0
        adb("shell", "input", "keyevent", "KEYCODE_HOME")
        marker("SAKURA_QA_PAUSE_RIDE")
        time.sleep(3)
        launch()
        if args.mode=="qa":
            wait_until(lambda: logs().count("SAKURA_QA_APP_FOREGROUND")>foreground_count,45,"Godot did not receive application resume")
        pause,pause_target = wait_menu("04-pause",centered=True)
        # Confirm the first real tap after foreground resumes the game.
        print("DIAGNOSTIC pause button",pause_target,"screen",pause.size)
        print("DIAGNOSTIC display",adb("shell","wm","size").strip())
        for line in adb("shell","dumpsys","window").splitlines():
            if "mCurrentFocus" in line or "mFocusedApp" in line:
                print("DIAGNOSTIC focus",line.strip())
        xy=[str(round(pause.width*pause_target[0])),str(round(pause.height*pause_target[1]))]
        # Normal deliberate first touch (180ms), not a retry.
        raw_touch(pause,*pause_target)
        time.sleep(5)
        if "SAKURA_QA_RESUME_RIDE" not in logs():
            print("DIAGNOSTIC first sustained touchscreen press not handled")
            for line in adb("shell","dumpsys","input").splitlines():
                if "FocusedWindow" in line or "TouchState" in line or "sakurapost" in line:
                    print("DIAGNOSTIC input",line.strip()[:500])
            raise AssertionError("Stationary first touchscreen press failed after foreground")
        marker("SAKURA_QA_RESUME_RIDE")
        end = time.monotonic()+100
        resumed = False
        while time.monotonic()<end:
            raw = adb("exec-out","screencap","-p",binary=True)
            im = Image.open(BytesIO(raw)).convert("RGB")
            if im.width>im.height and primary_button(im,True) is None and max(ImageStat.Stat(im.resize((80,45))).stddev)>12:
                im.save(out/"04-resume.png")
                resumed = True
                break
            time.sleep(2)
        require(resumed and alive(), "Game failed to resume visible ride")
        adb("shell", "am", "force-stop", pkg)
        launch()
        wait_menu("05-relaunch")
        require(alive(), "Game failed after process restart")
        records = logs()
        # GDScript errors are game errors even when process does not crash.
        require(not re.search(r"(?i)SCRIPT ERROR:|Parse Error:", records), "Game script error in logcat")
        require(not re.search(r"(?m)FATAL EXCEPTION:[^\n]*\n[^\n]*Process:\s*"+re.escape(pkg)+r"\b", records),
                "Game AndroidRuntime exception")
        print(json.dumps({"package":pkg, "api":adb("shell","getprop","ro.build.version.sdk").strip(),
                          "device_abi":adb("shell","getprop","ro.product.cpu.abi").strip(),
                          "page_size":adb("shell","getconf","PAGESIZE").strip(),
                          "apk_sha256":h.hexdigest(),
                          "mode":args.mode,"real_touch_markers":args.mode=="qa",
                          "screenshots":6,"hardware_gpu":False}, indent=2))
    finally:
        try:
            records = logs()
            (out / "logcat.txt").write_text(records, encoding="utf-8")
            print("APP_QA_EVENTS:")
            for line in records.splitlines():
                if "SAKURA_QA_" in line:
                    print(line)
        except subprocess.SubprocessError:
            pass


if __name__ == "__main__":
    p = argparse.ArgumentParser()
    p.add_argument("apk")
    p.add_argument("--package", required=True)
    p.add_argument("--mode", required=True, choices=["qa", "release"])
    p.add_argument("--output", required=True)
    main(p.parse_args())
