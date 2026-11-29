"""Dawn hardware: keep drivers matched to the machine, including machines installed before v2.

    dawn_hardware.py detect   (root, every boot)  scan; on new hardware rewrite /etc/nixos/facter.json
    dawn_hardware.py apply    (root, started by detect)  rebuild for the next boot
    dawn_hardware.py notify   (user, at login and when apply finishes)  offer a restart; Broadcom notice
"""
import json
import os
import subprocess
import sys
import tempfile
from pathlib import Path

FACTER_JSON = Path("/etc/nixos/facter.json")
PENDING = Path("/var/lib/dawn/hardware-rebuild-pending")
RESTART_FLAG = Path("/run/dawn/restart-needed")
SYSTEM_PROFILE = "/nix/var/nix/profiles/system"
QDBUS = "qdbus"  # replaced with an absolute store path at build time
FACTER = "nixos-facter"
# Classes whose devices change which drivers Dawn needs. Bridges, USB gadgets, disks and memory are left
# out on purpose: plugging in a mouse or a USB stick must never rebuild the system.
WATCHED = ("graphics_card", "network_controller", "storage_controller", "multimedia", "sound")


def device_set(report):
    out = set()
    for cls in WATCHED:
        for d in report.get("hardware", {}).get(cls, []) or []:
            if (d.get("bus_type") or {}).get("name") != "PCI":
                continue
            try:
                out.add(f"{d['vendor']['value']:04x}:{d['device']['value']:04x}")
            except (KeyError, TypeError):
                continue
    return out


def needs_update(new, old):
    return old is None or device_set(new) != device_set(old)


def _load(path):
    try:
        return json.loads(path.read_text())
    except (OSError, ValueError):
        return None


def _write_atomic(path, text):
    path.parent.mkdir(parents=True, exist_ok=True)
    fd, tmp = tempfile.mkstemp(dir=path.parent, prefix=".facter-")
    with os.fdopen(fd, "w") as f:
        f.write(text)
    os.chmod(tmp, 0o644)
    os.replace(tmp, path)


def detect(scan, facter_json=FACTER_JSON, pending=PENDING):
    """True when a rebuild should run: new hardware now, or one that failed on an earlier boot."""
    try:
        new = scan()
    except Exception as e:  # a broken scan must never touch the working report
        print(f"dawn-hardware: scan failed, keeping the current report: {e}", file=sys.stderr)
        return pending.exists()
    if needs_update(new, _load(facter_json)):
        _write_atomic(facter_json, json.dumps(new, indent=2) + "\n")
        pending.parent.mkdir(parents=True, exist_ok=True)
        pending.touch()
    return pending.exists()


def apply(runner, pending=PENDING, restart_flag=RESTART_FLAG,
          new_system=lambda: os.path.realpath(SYSTEM_PROFILE),
          booted=None):
    booted = booted or os.path.realpath("/run/booted-system")
    r = runner(["nixos-rebuild", "boot", "--flake", "/etc/nixos#dawn", "--no-write-lock-file"])
    if r.returncode != 0:
        return False  # stays pending; detect retries next boot
    pending.unlink(missing_ok=True)
    if new_system() != booted:
        restart_flag.parent.mkdir(parents=True, exist_ok=True)
        restart_flag.touch()
    return True


def should_offer_restart(flag, shown):
    return flag.exists() and not shown.exists()


def should_warn_wl(wl_enabled, seen):
    return wl_enabled and not seen.exists()


def _scan():
    with tempfile.TemporaryDirectory() as d:
        out = Path(d) / "facter.json"
        subprocess.run([FACTER, "-o", str(out)], check=True, capture_output=True, timeout=300)
        return json.loads(out.read_text())


def _run(cmd):
    return subprocess.run(cmd)


def _ask(title, body, action, label):
    r = subprocess.run(["notify-send", "-a", "Dawn", "-i", "computer", "-A", f"{action}={label}", "-w",
                        title, body], capture_output=True, text=True)
    return r.stdout.strip() == action


def main_detect():
    if detect(_scan):
        subprocess.run(["systemctl", "start", "--no-block", "dawn-hardware-apply.service"])


def main_apply():
    sys.exit(0 if apply(_run) else 1)


def main_notify():
    state = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "dawn"
    runtime = Path(os.environ.get("XDG_RUNTIME_DIR", "/tmp"))
    wl_seen = state / "wl-notice-shown"
    if should_warn_wl(os.environ.get("DAWN_BROADCOM_WL") == "1", wl_seen):
        wl_seen.parent.mkdir(parents=True, exist_ok=True)
        wl_seen.touch()
        subprocess.run(["notify-send", "-a", "Dawn", "-i", "network-wireless", "-u", "normal",
                        "Your Wi-Fi uses an older driver",
                        "Broadcom's driver for this Wi-Fi card is no longer updated and has known security "
                        "holes. It works, but a USB Wi-Fi adapter is safer if you can get one."])
    shown = runtime / "dawn-restart-offered"
    if should_offer_restart(RESTART_FLAG, shown):
        shown.touch()
        if _ask("Restart to finish setting up", "Dawn set up the right drivers for this computer.",
                "restart", "Restart now"):
            subprocess.run([QDBUS, "org.kde.Shutdown", "/Shutdown", "logoutAndReboot"])


if __name__ == "__main__":
    {"detect": main_detect, "apply": main_apply, "notify": main_notify}[sys.argv[1]]()
