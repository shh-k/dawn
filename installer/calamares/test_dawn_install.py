import os
import subprocess

import pytest

import dawn_install

HERE = os.path.dirname(os.path.abspath(__file__))
TEMPLATE = os.path.join(HERE, "..", "..", "templates", "installed", "flake.nix")
NO_NET = (
    "Connect to the internet to install Dawn. Click the network icon at the bottom right, "
    "choose your Wi-Fi, then try again."
)


def test_render_flake_points_at_dawn():
    out = dawn_install.render_flake("github:x/y/release")
    assert 'dawn.url = "github:x/y/release";' in out
    assert "./configuration.nix" in out
    assert "./hardware-configuration.nix" in out
    assert "nixosConfigurations.dawn = dawn.lib.mkSystem" in out


def test_render_flake_matches_template():
    with open(TEMPLATE) as f:
        template = f.read()
    url = "github:x/y/release"
    assert dawn_install.render_flake(url) == template.replace("@DAWN_URL@", url)


def test_install_command_exact():
    assert dawn_install.install_command("/mnt", "/nix/store/abc-source") == [
        "nixos-install", "--root", "/mnt", "--no-root-passwd",
        "--flake", "/mnt/etc/nixos#dawn",
        "--override-input", "dawn", "path:/nix/store/abc-source",
        "--no-write-lock-file",
    ]


def test_hardware_report_command_writes_beside_the_flake_as_root():
    assert dawn_install.hardware_report_command("/mnt", "/nix/store/f/bin/nixos-facter") == [
        "pkexec", "/nix/store/f/bin/nixos-facter", "-o", "/mnt/etc/nixos/facter.json",
    ]


def runner_saying(text, rc=0):
    calls = []

    def run(argv):
        calls.append(argv)
        return subprocess.CompletedProcess(argv, rc, stdout=text, stderr="")

    run.calls = calls
    return run


def test_check_network_full_is_ok():
    run = runner_saying("full\n")
    assert dawn_install.check_network(run) is None
    assert run.calls == [["nmcli", "networking", "connectivity", "check"]]


@pytest.mark.parametrize("state", ["none\n", "limited\n", "portal\n", "unknown\n", ""])
def test_check_network_not_full_gives_copy(state):
    assert dawn_install.check_network(runner_saying(state)) == NO_NET


def test_check_network_nmcli_missing_gives_copy():
    def run(argv):
        raise FileNotFoundError(argv[0])

    assert dawn_install.check_network(run) == NO_NET
