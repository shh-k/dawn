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
    writes, progress, modes = {}, [], {}

    def host_env_process_output(argv, _cb, data):
        if argv[:2] == ["cp", "/dev/stdin"]:
            writes[argv[2]] = data
        else:  # Dawn's own files are written readable: install -m 0644 /dev/stdin <path>
            assert argv[:4] == ["install", "-m", "0644", "/dev/stdin"], argv
            writes[argv[4]] = data
            modes[argv[4]] = argv[2]

    utils = types.SimpleNamespace(
        gettext_path=lambda: None, gettext_languages=lambda: None,
        warning=lambda *a: None, debug=lambda *a: None, error=lambda *a: None,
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


def test_progress_text_says_dawn_not_nixos():
    """Every status line the installer shows names Dawn (upstream says "Installing NixOS")."""
    import re
    src = open(MAIN).read()
    assert re.findall(r'_\("[^"]*NixOS[^"]*"\)', src) == []
    assert '_("Installing Dawn.")' in src and '_("Installing Dawn")' in src
