import subprocess

from dawn_welcome.backend import (apply_look, connect_wifi, install_apps, is_done, is_online, mark_done,
                                  set_color_scheme, wifi_networks)
from dawn_welcome.bundles import BUNDLES, INCLUDED, POPULAR


class FakeRunner:
    """Records commands; fails any command mentioning `fail_on`; can raise instead."""

    def __init__(self, stdout="", fail_on=None, raises=None):
        self.calls, self.stdout, self.fail_on, self.raises = [], stdout, fail_on, raises

    def __call__(self, cmd):
        self.calls.append(cmd)
        if self.raises:
            raise self.raises
        rc = 1 if self.fail_on is not None and self.fail_on in cmd else 0
        return subprocess.CompletedProcess(cmd, rc, self.stdout, "")


def test_one_failed_app_does_not_stop_the_rest():
    events = []
    result = install_apps(["a", "b"], FakeRunner(fail_on="a"), lambda s, i: events.append((s, i)))
    assert result == {"a": False, "b": True}
    assert events == [("queued", "a"), ("queued", "b"),
                      ("installing", "a"), ("failed", "a"),
                      ("installing", "b"), ("done", "b")]


def test_installs_one_flatpak_per_app_from_flathub():
    r = FakeRunner()
    install_apps(["org.x.App"], r, lambda s, i: None)
    assert r.calls == [["flatpak", "install", "--system", "-y", "--noninteractive", "--or-update",
                        "flathub", "org.x.App"]]


def test_missing_flatpak_reports_all_failed_without_raising():
    result = install_apps(["a", "b"], FakeRunner(raises=FileNotFoundError("flatpak")), lambda s, i: None)
    assert result == {"a": False, "b": False}


def test_unknown_look_is_rejected_without_running_anything():
    r = FakeRunner()
    assert apply_look("org.evil", r) is False
    assert r.calls == []


def test_mac_look_is_applied_with_reset_layout():
    r = FakeRunner()
    assert apply_look("org.dawn.mac", r) is True
    assert r.calls == [["plasma-apply-lookandfeel", "-a", "org.dawn.mac", "--resetLayout"]]


def test_online_when_connectivity_is_full():
    assert is_online(FakeRunner(stdout="full\n")) is True


def test_offline_when_connectivity_is_limited():
    assert is_online(FakeRunner(stdout="limited\n")) is False


def test_offline_when_nmcli_is_missing():
    assert is_online(FakeRunner(raises=FileNotFoundError("nmcli"))) is False


def test_done_marker_round_trip(tmp_path):
    state = tmp_path / "dawn"
    assert is_done(state) is False
    mark_done(state)
    assert is_done(state) is True


def test_bundles_and_app_lists_match_the_spec():
    assert set(BUNDLES) == {"everyday", "work", "gaming", "creative", "kids"}
    assert INCLUDED == ["org.mozilla.firefox", "org.videolan.VLC"]
    assert [a[0] for a in POPULAR] == [
        "us.zoom.Zoom", "com.spotify.Client", "org.libreoffice.LibreOffice", "com.google.Chrome",
        "com.discordapp.Discord", "io.github.mimbrero.WhatsAppDesktop", "com.valvesoftware.Steam",
        "com.usebottles.bottles"]


def test_wifi_list_dedupes_unescapes_and_sorts_strongest_first():
    out = "Home:40:WPA2\nCafe\\:Free:90:\nHome:70:WPA2\n:55:WPA2\n"
    assert wifi_networks(FakeRunner(stdout=out)) == [
        {"ssid": "Cafe:Free", "signal": 90, "secure": False},
        {"ssid": "Home", "signal": 70, "secure": True},
    ]


def test_wifi_connect_passes_password_only_when_given():
    r = FakeRunner()
    connect_wifi("Home", "pw", r)
    connect_wifi("Cafe", "", r)
    assert r.calls == [["nmcli", "device", "wifi", "connect", "Home", "password", "pw"],
                       ["nmcli", "device", "wifi", "connect", "Cafe"]]


def test_dark_switch_uses_breeze_schemes():
    r = FakeRunner()
    set_color_scheme(True, r)
    set_color_scheme(False, r)
    assert [c[-1] for c in r.calls] == ["BreezeDark", "BreezeLight"]


# ---- reading the current look back (reopened Welcome must show what the desktop really is) ----
from dawn_welcome.backend import current_settings  # noqa: E402


def _kdeglobals(path, text):
    path.mkdir(parents=True, exist_ok=True)
    (path / "kdeglobals").write_text(text)
    return path


def test_fresh_account_reads_the_system_default(tmp_path):
    system = _kdeglobals(tmp_path / "etc", "[KDE]\nLookAndFeelPackage=org.dawn.windows\n")
    assert current_settings([tmp_path / "home", system]) == {"look": "org.dawn.windows", "dark": False,
                                                            "textSize": 10}


def test_user_choice_wins_over_the_system_default(tmp_path):
    user = _kdeglobals(tmp_path / "home", "[General]\nColorScheme=BreezeDark\n"
                       "font=Noto Sans,14,-1,5,400,0,0,0,0,0,0,0,0,0,0,1\n\n[KDE]\nLookAndFeelPackage=org.dawn.mac\n")
    system = _kdeglobals(tmp_path / "etc", "[KDE]\nLookAndFeelPackage=org.dawn.windows\n")
    assert current_settings([user, system]) == {"look": "org.dawn.mac", "dark": True, "textSize": 14}


def test_unknown_values_fall_back_to_defaults(tmp_path):
    user = _kdeglobals(tmp_path / "home", "[General]\nColorScheme=Oxygen\nfont=Weird\n\n"
                       "[KDE]\nLookAndFeelPackage=org.kde.breeze.desktop\n")
    assert current_settings([user]) == {"look": "org.dawn.windows", "dark": False, "textSize": 10}


def test_key_in_wrong_group_is_ignored(tmp_path):
    user = _kdeglobals(tmp_path / "home", "[Icons]\nLookAndFeelPackage=org.dawn.mac\nColorScheme=BreezeDark\n")
    assert current_settings([user])["look"] == "org.dawn.windows"
    assert current_settings([user])["dark"] is False
