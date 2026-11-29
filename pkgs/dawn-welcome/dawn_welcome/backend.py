"""Everything the welcome app does to the system. Pure functions take an injectable `runner`
so they can be tested without a desktop; `Backend` exposes them to QML."""
import os
import subprocess
from pathlib import Path

LOOKS = {"org.dawn.windows", "org.dawn.mac"}
STATE_DIR = Path(os.environ.get("XDG_STATE_HOME", Path.home() / ".local/state")) / "dawn"


def run(cmd):
    return subprocess.run(cmd, capture_output=True, text=True)


def _ok(cmd, runner):
    try:
        return runner(cmd).returncode == 0
    except OSError:
        return False


def is_online(runner=run):
    try:
        r = runner(["nmcli", "-t", "networking", "connectivity", "check"])
    except OSError:
        return False
    return r.returncode == 0 and r.stdout.strip() == "full"


def apply_look(look_id, runner=run):
    if look_id not in LOOKS:
        return False
    return _ok(["plasma-apply-lookandfeel", "-a", look_id, "--resetLayout"], runner)


def install_apps(ids, runner, on_progress):
    """Install each app in turn; a failure is reported and the rest carry on. Never raises."""
    for i in ids:
        on_progress("queued", i)
    result = {}
    for i in ids:
        on_progress("installing", i)
        result[i] = _ok(["flatpak", "install", "--system", "-y", "--noninteractive", "--or-update",
                         "flathub", i], runner)
        on_progress("done" if result[i] else "failed", i)
    return result


def mark_done(state_dir=STATE_DIR):
    state_dir.mkdir(parents=True, exist_ok=True)
    (state_dir / "welcome-done").touch()


def is_done(state_dir=STATE_DIR):
    return (state_dir / "welcome-done").exists()


def wifi_networks(runner=run):
    """[{ssid, signal, secure}] strongest first, one entry per name."""
    try:
        r = runner(["nmcli", "-t", "-f", "SSID,SIGNAL,SECURITY", "device", "wifi", "list", "--rescan", "yes"])
    except OSError:
        return []
    best = {}
    for line in r.stdout.splitlines():
        parts = line.replace("\\:", "\0").split(":")
        if len(parts) < 3:
            continue
        ssid, signal, security = (p.replace("\0", ":") for p in parts[:3])
        net = {"ssid": ssid, "signal": int(signal or 0), "secure": security not in ("", "--")}
        if ssid and (ssid not in best or net["signal"] > best[ssid]["signal"]):
            best[ssid] = net
    return sorted(best.values(), key=lambda n: -n["signal"])


def connect_wifi(ssid, password, runner=run):
    cmd = ["nmcli", "device", "wifi", "connect", ssid]
    if password:
        cmd += ["password", password]
    return _ok(cmd, runner)


def set_color_scheme(dark, runner=run):
    return _ok(["plasma-apply-colorscheme", "BreezeDark" if dark else "BreezeLight"], runner)


TEXT_SIZES = (10, 12, 14)


def _config_dirs():
    home = Path(os.environ.get("XDG_CONFIG_HOME", Path.home() / ".config"))
    return [home] + [Path(d) for d in os.environ.get("XDG_CONFIG_DIRS", "/etc/xdg").split(":") if d]


def _read_kdeglobals(path):
    """{(group, key): value} from one kdeglobals file; missing file → {}."""
    out, group = {}, None
    try:
        lines = path.read_text(errors="replace").splitlines()
    except OSError:
        return out
    for line in lines:
        line = line.strip()
        if line.startswith("[") and line.endswith("]"):
            group = line[1:-1]
        elif "=" in line and group is not None:
            key, value = line.split("=", 1)
            out.setdefault((group, key.split("[$")[0].strip()), value.strip())
    return out


def current_settings(config_dirs=None):
    """What the desktop looks like now, so a reopened Welcome shows it instead of the defaults.
    The first dir (the user's) wins, like KConfig's cascade."""
    merged = {}
    for d in reversed(config_dirs if config_dirs is not None else _config_dirs()):
        merged.update(_read_kdeglobals(Path(d) / "kdeglobals"))
    look = merged.get(("KDE", "LookAndFeelPackage"))
    try:
        size = int(merged.get(("General", "font"), "").split(",")[1])
    except (IndexError, ValueError):
        size = None
    return {
        "look": look if look in LOOKS else "org.dawn.windows",
        "dark": merged.get(("General", "ColorScheme")) == "BreezeDark",
        "textSize": size if size in TEXT_SIZES else 10,
    }


def set_text_size(points, runner=run):
    font = f"Noto Sans,{int(points)},-1,5,400,0,0,0,0,0,0,0,0,0,0,1"
    return _ok(["kwriteconfig6", "--file", "kdeglobals", "--group", "General", "--key", "font", font], runner)


# ---- QML bridge -------------------------------------------------------------------------------
try:
    from PySide6.QtCore import Property, QObject, QThread, Signal, Slot
except ImportError:  # unit tests of the pure functions don't need Qt
    QObject = None

if QObject is not None:
    from . import bundles

    class _Installer(QThread):
        progress = Signal(str, str)
        finishedAll = Signal(int)

        def __init__(self, ids):
            super().__init__()
            self.ids = ids

        def run(self):
            res = install_apps(self.ids, run, lambda s, i: self.progress.emit(s, i))
            self.finishedAll.emit(sum(1 for ok in res.values() if not ok))

    class Backend(QObject):
        installProgress = Signal(str, str)   # status, app id
        installFinished = Signal(int)        # number that failed

        def __init__(self):
            super().__init__()
            self._installer = None

        @Slot(result="QVariantMap")
        def currentSettings(self):
            return current_settings()

        @Slot(result=bool)
        def online(self):
            return is_online()

        @Slot(str, result=bool)
        def applyLook(self, look_id):
            return apply_look(look_id)

        @Slot(bool, result=bool)
        def setDark(self, dark):
            return set_color_scheme(dark)

        @Slot(int, result=bool)
        def setTextSize(self, points):
            return set_text_size(points)

        @Slot(result="QVariantList")
        def wifiNetworks(self):
            return wifi_networks()

        @Slot(str, str, result=bool)
        def connectWifi(self, ssid, password):
            return connect_wifi(ssid, password)

        @Slot("QVariantList")
        def installApps(self, ids):
            self._installer = _Installer([str(i) for i in ids])
            self._installer.progress.connect(self.installProgress)
            self._installer.finishedAll.connect(self.installFinished)
            self._installer.start()

        @Slot()
        def markDone(self):
            mark_done()

        @Slot(str, result=str)
        def appName(self, app_id):
            return bundles.NAMES.get(app_id, app_id)

        def _included(self):
            return [{"id": i, "name": bundles.NAMES[i]} for i in bundles.INCLUDED]

        def _popular(self):
            return [{"id": i, "name": n, "blurb": b} for i, n, b in bundles.POPULAR]

        def _bundles(self):
            return [{"key": k, "label": bundles.BUNDLE_LABELS[k], "apps": v} for k, v in bundles.BUNDLES.items()]

        def _help_name(self):
            return os.environ.get("DAWN_HELP_NAME", "")

        included = Property("QVariantList", _included, constant=True)
        popular = Property("QVariantList", _popular, constant=True)
        bundleList = Property("QVariantList", _bundles, constant=True)
        helpName = Property(str, _help_name, constant=True)
