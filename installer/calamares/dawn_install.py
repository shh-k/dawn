"""Dawn's additions to the Calamares NixOS job: the installed flake, the install
command, and a friendly stop when there is no internet."""
import os
import subprocess

NO_INTERNET = (
    "Connect to the internet to install Dawn. Click the network icon at the bottom right, "
    "choose your Wi-Fi, then try again."
)

_HERE = os.path.dirname(os.path.abspath(__file__))
# On the ISO the template is copied beside this file; in the repo it lives in templates/.
_TEMPLATES = [
    os.path.join(_HERE, "installed-flake.nix"),
    os.path.join(_HERE, "..", "..", "templates", "installed", "flake.nix"),
]


def _template():
    for path in _TEMPLATES:
        if os.path.exists(path):
            with open(path) as f:
                return f.read()
    raise FileNotFoundError("installed flake template not found")


def render_flake(dawn_url: str) -> str:
    """The installed /etc/nixos/flake.nix, following dawn_url."""
    return _template().replace("@DAWN_URL@", dawn_url)


def install_command(root: str, dawn_src: str) -> list[str]:
    """nixos-install from the ISO's own copy of Dawn, so the installed system is
    exactly what was tested, while flake.nix keeps following the release branch."""
    return [
        "nixos-install", "--root", root, "--no-root-passwd",
        "--flake", f"{root}/etc/nixos#dawn",
        "--override-input", "dawn", f"path:{dawn_src}",
        "--no-write-lock-file",
    ]


def hardware_report_command(root: str, facter: str) -> list[str]:
    """Scan this computer into the new system's /etc/nixos/facter.json (as root, like nixos-install).
    Dawn's flake reads it to pick drivers the first boot needs: NVIDIA, Broadcom Wi-Fi, Mac keyboards."""
    return ["pkexec", facter, "-o", os.path.join(root, "etc/nixos/facter.json")]


def _run(argv):
    return subprocess.run(argv, capture_output=True, text=True, timeout=30)


def check_network(runner=_run):
    """None when NetworkManager reports full connectivity, else the message to show."""
    try:
        result = runner(["nmcli", "networking", "connectivity", "check"])
    except (OSError, subprocess.SubprocessError):
        return NO_INTERNET
    if result.returncode == 0 and result.stdout.strip() == "full":
        return None
    return NO_INTERNET
