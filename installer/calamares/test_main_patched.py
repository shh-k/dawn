"""Runs the *built* main.py (DAWN_MAIN) with a stand-in libcalamares, to prove the Dawn patch:
offline -> friendly stop before anything is written; online -> flake.nix written and
nixos-install called with dawn_install.install_command."""
import importlib.util
import os
import subprocess
import sys
import types

import pytest

MAIN = os.environ.get("DAWN_MAIN")
pytestmark = pytest.mark.skipif(not MAIN, reason="DAWN_MAIN not set (runs in the package build)")


class GS:
    def __init__(self, values):
        self.values = values

    def value(self, key):
        return self.values.get(key)


def load_main(tmp_path, monkeypatch):
    root = tmp_path / "root"
    (root / "etc/nixos").mkdir(parents=True)
    (root / "etc/nixos/hardware-configuration.nix").write_text("{ ... }: { }\n")
    writes, progress, modes, root_cmds, warnings = {}, [], {}, [], []

    # Same signature as Calamares 3.3's binding: input must be a str (None raises TypeError there),
    # and it returns the exit code.
    def host_env_process_output(argv, callback=None, data="", timeout=0):
        if not isinstance(argv, list) or not isinstance(data, str) or not isinstance(timeout, int):
            raise TypeError("host_env_process_output(): incompatible function arguments")
        if argv[0] == "pkexec":  # commands run as root (the hardware scan)
            root_cmds.append(argv)
            fail = getattr(main, "_scan_fails", None)
            if fail == "raise":
                raise subprocess.CalledProcessError(1, argv)
            if fail == "other":
                raise RuntimeError("binding blew up")
            return 1 if fail == "code" else 0
        if argv[:2] == ["cp", "/dev/stdin"]:
            writes[argv[2]] = data
        else:  # Dawn's own files are written readable: install -m 0644 /dev/stdin <path>
            assert argv[:4] == ["install", "-m", "0644", "/dev/stdin"], argv
            writes[argv[4]] = data
            modes[argv[4]] = argv[2]
        return 0

    utils = types.SimpleNamespace(
        gettext_path=lambda: None, gettext_languages=lambda: None,
        warning=lambda *a: warnings.append(a), debug=lambda *a: None, error=lambda *a: None,
        host_env_process_output=host_env_process_output,
    )
    gs = GS({
        "rootMountPoint": str(root), "firmwareType": "efi",
        "partitions": [{"mountPoint": "/", "fs": "ext4", "fsName": "ext4", "claimed": True,
                        "device": "/dev/vda2", "uuid": "1234"}],
        "hostname": "kitchen", "username": "ann", "fullname": "Ann",
        "autoLoginUser": "ann", "locationRegion": "Australia", "locationZone": "Sydney",
    })
    lc = types.ModuleType("libcalamares")
    lc.utils = utils
    lc.globalstorage = gs
    lc.job = types.SimpleNamespace(setprogress=progress.append)
    monkeypatch.setitem(sys.modules, "libcalamares", lc)

    spec = importlib.util.spec_from_file_location("dawn_main_under_test", MAIN)
    main = importlib.util.module_from_spec(spec)
    spec.loader.exec_module(main)
    main._test_modes = modes
    main._root_cmds = root_cmds
    main._warnings = warnings
    return main, root, writes, progress


def test_offline_stops_with_plain_words(tmp_path, monkeypatch):
    main, root, writes, progress = load_main(tmp_path, monkeypatch)
    monkeypatch.setattr(main.dawn_install, "check_network", lambda: main.dawn_install.NO_INTERNET)
    calls = []
    monkeypatch.setattr(main.subprocess, "check_output", lambda *a, **k: calls.append(a))
    title, msg = main.run()
    assert title == "No internet"
    assert msg.startswith("Connect to the internet to install Dawn.")
    assert writes == {} and calls == [] and progress == []


def test_online_writes_flake_and_installs_from_iso_copy(tmp_path, monkeypatch):
    main, root, writes, _ = load_main(tmp_path, monkeypatch)
    monkeypatch.setattr(main.dawn_install, "check_network", lambda: None)
    monkeypatch.setattr(main.subprocess, "check_output", lambda *a, **k: b"")
    monkeypatch.setattr(main.subprocess, "getoutput", lambda *a, **k: "26.05.1234")
    launched = []

    class Proc:
        stdout = types.SimpleNamespace(readline=lambda: b"")

        def wait(self):
            return 0

    def popen(argv, **kw):
        launched.append(argv)
        return Proc()

    monkeypatch.setattr(main.subprocess, "Popen", popen)
    assert main.run() is None

    flake = writes[os.path.join(str(root), "etc/nixos/flake.nix")]
    assert flake == main.dawn_install.render_flake(main.DAWN_URL)
    assert 'dawn.url = "github:shh-k/dawn/release";' in flake
    # cp /dev/stdin would copy the pipe's 0600; the flake has no secrets and should be readable.
    assert main._test_modes[os.path.join(str(root), "etc/nixos/flake.nix")] == "0644"

    cfg = writes[os.path.join(str(root), "etc/nixos/configuration.nix")]
    assert "services.displayManager.autoLogin.user = \"ann\";" in cfg
    assert "getty.autologinUser" not in cfg
    assert "programs.firefox" not in cfg
    assert "desktopManager" not in cfg

    (argv,) = launched
    expected = main.dawn_install.install_command(str(root), main.DAWN_SRC)
    i = argv.index("nixos-install")
    assert argv[0] == "pkexec"
    assert argv[i:i + len(expected)] == expected
    assert argv[i + len(expected):][:2] == ["--log-format", "internal-json"]
    assert main.DAWN_SRC.startswith("/nix/store/")

    # The hardware report is written before nixos-install, so the first build has the right drivers.
    assert main._root_cmds == [main.dawn_install.hardware_report_command(str(root), main.DAWN_FACTER)]
    assert main.DAWN_FACTER.startswith("/nix/store/") and main.DAWN_FACTER.endswith("/bin/nixos-facter")


@pytest.mark.parametrize("how", ["raise", "code", "other"])
def test_failed_hardware_scan_still_installs(tmp_path, monkeypatch, how):
    """The scan is never fatal, however it fails: installed systems rescan at every boot."""
    main, root, writes, _ = load_main(tmp_path, monkeypatch)
    main._scan_fails = how
    monkeypatch.setattr(main.dawn_install, "check_network", lambda: None)
    monkeypatch.setattr(main.subprocess, "check_output", lambda *a, **k: b"")
    monkeypatch.setattr(main.subprocess, "getoutput", lambda *a, **k: "26.05.1234")
    launched = []

    class Proc:
        stdout = types.SimpleNamespace(readline=lambda: b"")

        def wait(self):
            return 0

    monkeypatch.setattr(main.subprocess, "Popen", lambda argv, **kw: launched.append(argv) or Proc())
    assert main.run() is None
    assert len(main._root_cmds) == 1 and len(launched) == 1
    assert any("hardware scan failed" in str(w) for w in main._warnings)


def test_progress_text_says_dawn_not_nixos():
    """Every status line the installer shows names Dawn (upstream says "Installing NixOS")."""
    import re
    src = open(MAIN).read()
    assert re.findall(r'_\("[^"]*NixOS[^"]*"\)', src) == []
    assert '_("Installing Dawn.")' in src and '_("Installing Dawn")' in src
