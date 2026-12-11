"""Start Spotify without showing its window."""
import json
import os
from pathlib import Path
import shlex
import shutil
import subprocess
import sys
import time

RUNTIME = Path(os.environ["XDG_RUNTIME_DIR"]) / "islu-spotify"
WORKSPACE = "special:islu-spotify"
LAUNCHER = "spotify-launcher"


def output(*args):
    result = subprocess.run(args, capture_output=True, text=True)
    return result.stdout.strip() if result.returncode == 0 else ""


def windows():
    return json.loads(output("hyprctl", "clients", "-j") or "[]")


def spotify_window(window):
    return window.get("class", "").lower() == "spotify"


def background():
    if not all(shutil.which(tool) for tool in (LAUNCHER, "hyprctl", "xdotool")):
        return 1
    if any(spotify_window(window) for window in windows()):
        return 1
    hidden = RUNTIME / "hidden"
    if hidden.exists() and valid_hidden_window():
        return 0
    # A manual launch can cancel hiding.
    marker = RUNTIME / "starting"
    if marker.exists() and time.time() - marker.stat().st_mtime < 25:
        return 0
    marker.touch()
    cmd = "exec " + shlex.join([LAUNCHER, "--skip-update"])
    rule = "hl.dispatch(hl.dsp.exec_cmd(%s, {workspace='%s silent', no_initial_focus=true}))"
    if output("hyprctl", "eval", rule % (json.dumps(cmd), WORKSPACE)) != "ok":
        marker.unlink(missing_ok=True)
        return 1
    try:
        for _ in range(200):
            if not marker.exists():
                return 0
            for window in windows():
                if not spotify_window(window) or window["workspace"]["name"] != WORKSPACE:
                    continue
                pid = str(window["pid"])
                ids = output("xdotool", "search", "--all", "--onlyvisible", "--pid", pid,
                             "--class", "^spotify$").splitlines()
                if not ids:
                    continue
                record = RUNTIME / "hidden"
                record.write_text(f"{pid} {ids[0]}")
                if marker.exists():
                    subprocess.run(["xdotool", "windowunmap", ids[0]], check=True)
                return 0
            time.sleep(0.1)
        return 1
    finally:
        marker.unlink(missing_ok=True)


def valid_hidden_window():
    try:
        pid, xid = (RUNTIME / "hidden").read_text().split()
        if pid.isdigit() and xid.isdigit() and output("xdotool", "getwindowpid", xid) == pid:
            return xid
    except (FileNotFoundError, ValueError):
        pass
    return ""


def manual(args):
    (RUNTIME / "starting").unlink(missing_ok=True)
    xid = valid_hidden_window()
    if xid:
        subprocess.run(["xdotool", "windowmap", xid], check=True)
    (RUNTIME / "hidden").unlink(missing_ok=True)
    if xid or any(spotify_window(w) and w["workspace"]["name"] == WORKSPACE for w in windows()):
        target = json.loads(output("hyprctl", "activeworkspace", "-j"))
        for _ in range(25):
            matches = [w for w in windows() if spotify_window(w) and
                       (w["workspace"]["name"] == WORKSPACE or
                        (xid and str(w["pid"]) == output("xdotool", "getwindowpid", xid)))]
            if matches:
                address = "address:" + matches[0]["address"]
                selector = json.dumps(address)
                if matches[0]["workspace"].get("id") != target["id"]:
                    output("hyprctl", "eval", f"hl.dispatch(hl.dsp.window.move({{window={selector}, workspace={target['id']}, follow=false}}))")
                output("hyprctl", "eval", f"hl.dispatch(hl.dsp.focus({{window={selector}}}))")
                if not args:
                    return
                break
            time.sleep(0.05)
    os.execvp(LAUNCHER, [LAUNCHER, *args])


if __name__ == "__main__":
    RUNTIME.mkdir(mode=0o700, exist_ok=True)
    action = sys.argv[1]
    if action == "start":
        sys.exit(background())
    elif action == "manual":
        manual(sys.argv[2:])
