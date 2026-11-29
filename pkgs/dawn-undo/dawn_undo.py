"""Dawn undo: roll the system back one update, and the login notifier that offers it.

    dawn_undo.py undo     (root, via pkexec) previous generation becomes the boot default
    dawn_undo.py notify   (user, at login)   "Your computer updated" with an Undo button
"""
import os
import re
import subprocess
import sys
from pathlib import Path

PROFILE = "/nix/var/nix/profiles/system"
PKEXEC = "/run/wrappers/bin/pkexec"
UNDO_BIN = "/run/current-system/sw/bin/dawn-undo"
QDBUS = "qdbus"  # replaced with an absolute store path at build time


def previous_generation(listing):
    """Generation just before the `(current)` one in `nix-env --list-generations` output."""
    gens, current = [], None
    for line in listing.splitlines():
        m = re.match(r"\s*(\d+)\s", line)
        if not m:
            continue
        n = int(m.group(1))
        gens.append(n)
        if "(current)" in line:
            current = n
    if current is None:
        return None
    older = [g for g in gens if g < current]
    return max(older) if older else None


def should_notify(booted, last_seen):
    """Booted into a different system than last login; never on the very first login."""
    return last_seen is not None and booted != last_seen


def undo():
    if os.geteuid() != 0:
        sys.exit("dawn-undo must run as root (try: pkexec dawn-undo)")
    listing = subprocess.run(["nix-env", "-p", PROFILE, "--list-generations"],
                             check=True, capture_output=True, text=True).stdout
    prev = previous_generation(listing)
    if prev is None:
        sys.exit("Nothing to undo: this is the oldest version on this computer.")
    subprocess.run(["nix-env", "-p", PROFILE, "--switch-generation", str(prev)], check=True)
    subprocess.run([f"{PROFILE}/bin/switch-to-configuration", "boot"], check=True)
    print(f"Done. Restart to go back to version {prev}.")


def ask(title, body, action, label):
    r = subprocess.run(["notify-send", "-a", "Dawn", "-A", f"{action}={label}", "-w", title, body],
                       capture_output=True, text=True)
    return r.stdout.strip() == action


def notify():
    state = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "dawn/last-system"
    booted = os.path.realpath("/run/booted-system")
    last_seen = state.read_text().strip() if state.exists() else None
    state.parent.mkdir(parents=True, exist_ok=True)
    state.write_text(booted + "\n")  # record first, so a crash below never re-nags
    if not should_notify(booted, last_seen):
        return
    if not ask("Your computer updated", "Everything should work as before. Something wrong?",
               "undo", "Undo update"):
        return
    if subprocess.run([PKEXEC, UNDO_BIN]).returncode != 0:
        return
    if ask("Restart to finish undoing", "Your computer will start the previous version.",
           "restart", "Restart now"):
        subprocess.run([QDBUS, "org.kde.Shutdown", "/Shutdown", "logoutAndReboot"])


if __name__ == "__main__":
    {"undo": undo, "notify": notify}[sys.argv[1]]()
