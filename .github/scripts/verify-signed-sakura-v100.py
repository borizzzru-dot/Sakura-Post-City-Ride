"""Branch-only exact signed release smoke (no debug markers or user data)."""
import argparse
import hashlib
import json
import math
import re
import subprocess
import time
from io import BytesIO
from pathlib import Path
from xml.etree import ElementTree as ET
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

    def capture():
        raw = adb("exec-out", "screencap", "-p", binary=True)
        return Image.open(BytesIO(raw)).convert("RGB")

    def screenshot(name, im=None):
        im = capture() if im is None else im
        require(im.width >= 640 and im.height >= 360 and im.width > im.height,
                f"Game not rendered in landscape: {im.size}")
        sample = im.resize((80, 45))
        require(max(ImageStat.Stat(sample).stddev) > 12, "Blank/uniform screenshot")
        im.save(out / f"{name}.png")
        return im

    def dismiss_immersive_hint():
        # Android's ordinary one-time fullscreen onboarding is not a security
        # control. Dismiss only the exact observed system-owned "Got it".
        try:
            adb("shell", "uiautomator", "dump", "/sdcard/sakura-diagnostic-window.xml", timeout=18)
            raw = adb("exec-out", "cat", "/sdcard/sakura-diagnostic-window.xml", timeout=8)
            for node in ET.fromstring(raw).iter("node"):
                if node.get("text") != "Got it" or node.get("package") not in {"com.android.systemui", "android"}:
                    continue
                bounds = re.fullmatch(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", node.get("bounds", ""))
                if bounds:
                    x1,y1,x2,y2=map(int,bounds.groups())
                    adb("shell","input","tap",str((x1+x2)//2),str((y1+y2)//2))
                    print("Dismissed observed Android fullscreen tutorial")
                    return True
        except (subprocess.SubprocessError, ET.ParseError):
            pass
        return False

    def menu_start(im):
        # The actual Start button is a broad filled gold rectangle #ffd17c
        # in the left menu, unlike the splash or world. Find a band of rows
        # with broad gold coverage (text/icons alone do not qualify).
        if im.width < 640 or im.height < 360 or im.width <= im.height:
            return None
        small = im.resize((320, 144))
        pixels = small.load()
        groups=[]
        band=[]
        for y in range(42,124):
            cols=[x for x in range(8,134) if
                  abs(pixels[x,y][0]-255)<=22 and abs(pixels[x,y][1]-209)<=24
                  and abs(pixels[x,y][2]-124)<=24]
            if len(cols)>=35:
                band.append((y,cols))
            elif band:
                groups.append(band);band=[]
        if band: groups.append(band)
        matches=[g for g in groups if len(g)>=4 and len(g)<=20]
        if not matches:
            return None
        group=max(matches,key=lambda g:sum(len(v) for _,v in g))
        xs=[x for _,cols in group for x in cols]
        return ((min(xs)+max(xs)+1)/640,(group[0][0]+group[-1][0]+1)/288)

    def wait_for_menu(label):
        started=time.monotonic()
        next_hint=started
        last=None
        while time.monotonic()-started<150:
            if not alive():
                raise AssertionError("Game exited during actual menu startup")
            try:
                last=capture()
                button=menu_start(last)
                if button is not None:
                    print(f"Detected actual gold Start UI at {button}; ready after {time.monotonic()-started:.1f}s")
                    return screenshot(label,last),button
            except (subprocess.SubprocessError, OSError):
                pass
            if time.monotonic()>=next_hint:
                dismissed = dismiss_immersive_hint()
                # Evidence from exact API36 attempt: system splash/tutorial
                # panel RGB 238/237/244 and blue Got it RGB 71/93/146, with
                # black dimmed Godot splash outside. If this exact layout is
                # still present and UIAutomator could not access it, tap only
                # the observed Got it location; no OS security dialog handling.
                if not dismissed and last is not None and last.width>last.height:
                    def near(x,y,rgb,tol=7):
                        c=last.getpixel((round(x*last.width),round(y*last.height)))
                        return max(abs(a-b) for a,b in zip(c,rgb))<=tol
                    if all(near(x,y,(238,237,244)) for x,y in [(.30,.10),(.70,.10),(.30,.50)]) and all(near(x,y,(71,93,146)) for x,y in [(.69,.46),(.70,.43),(.73,.44)]) and all(near(x,y,(18,18,18)) for x,y in [(.15,.10),(.85,.10),(.50,.80)]):
                        touch(last,.71,.46)
                        print("Dismissed exact observed fullscreen onboarding layout")
                next_hint=time.monotonic()+12
            time.sleep(2)
        if last is not None:
            last.save(out/"startup-timeout.png")
        raise AssertionError("Actual gold Start button not rendered before 150s timeout")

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
        menu,button=wait_for_menu("01-menu")
        touch(menu,*button)
        marker("SAKURA_QA_START_RIDE")
        game=None
        end=time.monotonic()+45
        while time.monotonic()<end:
            time.sleep(2)
            probe=capture()
            if menu_start(probe) is None:
                delta=ImageStat.Stat(ImageChops.difference(menu.resize((90,50)),probe.resize((90,50)))).mean
                if sum(delta)/3 > 3:
                    game=screenshot("02-ride",probe)
                    break
        require(game is not None, "Actual Start button did not transition to ride within 45s")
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
        def speed_number(im):
            w,h=im.size
            c=im.convert("L").crop((int(w*.45),int(h*.89),int(w*.55),int(h*.935)))
            c=c.point(lambda x:0 if x>145 else 255).resize((c.width*3,c.height*3))
            b=BytesIO();c.save(b,format="PNG")
            o=subprocess.run(["tesseract","stdin","stdout","--psm","7","-c","tessedit_char_whitelist=0123456789"],
                             input=b.getvalue(),capture_output=True,timeout=10,check=True).stdout.decode().strip()
            require(re.fullmatch(r"\d{1,2}",o) is not None, "Could not read actual speed HUD: "+o)
            return int(o)
        def heading(im):
            w,h=im.size;pts=[]
            # Actual teal courier arrow in the north-up minimap, not gold target.
            for y in range(int(h*.108),int(h*.33)):
                for x in range(int(w*.875),int(w*.99)):
                    r,g,b=im.getpixel((x,y))
                    if abs(r-101)<=25 and abs(g-217)<=25 and abs(b-194)<=25:
                        pts.append((x,y))
            require(len(pts)>=20, "Courier minimap marker not visible")
            cx=sum(x for x,y in pts)/len(pts);cy=sum(y for x,y in pts)/len(pts)
            xx=sum((x-cx)**2 for x,y in pts);yy=sum((y-cy)**2 for x,y in pts)
            xy=sum((x-cx)*(y-cy) for x,y in pts)
            return .5*math.atan2(2*xy,xx-yy)
        speed_before=speed_number(game)
        touch(game, .93, .85, end=(.93, .85), ms=3500)
        marker("SAKURA_QA_THROTTLE")
        moved = screenshot("03-after-throttle")
        throttle_delta = world_delta(game,moved)
        speed_after=speed_number(moved)
        require(speed_after>speed_before, f"Speed HUD did not increase: {speed_before}→{speed_after}")
        heading_before=heading(moved)
        print(f"Actual speed HUD: {speed_before} → {speed_after} km/h")
        touch(moved, .10, .84, end=(.15, .84), ms=3500)
        marker("SAKURA_QA_STEER")
        steered = screenshot("04-after-steer")
        steer_delta = world_delta(moved,steered)
        heading_after=heading(steered)
        heading_change=abs((heading_after-heading_before+math.pi/2)%math.pi-math.pi/2)
        require(heading_change > .035, f"Minimap arrow heading did not respond to steering ({heading_change:.4f} rad)")
        print(f"Actual minimap heading changed {heading_change:.3f} rad after steering; world-region pixel change throttle={throttle_delta:.2f}, steer={steer_delta:.2f}")
        require(alive(), "Game stopped after controls")
        adb("shell", "input", "keyevent", "KEYCODE_HOME")
        time.sleep(3)
        launch()
        time.sleep(3)
        screenshot("05-resume")
        require(alive(), "Game stopped on lifecycle resume")
        adb("shell", "am", "force-stop", pkg)
        launch()
        wait_for_menu("06-relaunch")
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
                          "screenshots":6, "speed_before":speed_before,"speed_after":speed_after,"minimap_heading_change_rad":heading_change,"world_delta_throttle":throttle_delta,"world_delta_steer":steer_delta,"shader_link_errors":records.count("SceneShaderGLES3: Program linking failed"),"hardware_gpu":False}, indent=2))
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
