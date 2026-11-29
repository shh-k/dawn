import json
from types import SimpleNamespace

import dawn_hardware as dh


def dev(cls_vendor, device, bus="PCI"):
    return {"vendor": {"value": cls_vendor}, "device": {"value": device}, "bus_type": {"name": bus}}


def report(**classes):
    return {"version": 1, "hardware": classes}


NVIDIA_LAPTOP = report(graphics_card=[dev(0x8086, 0x9bc4), dev(0x10de, 0x1f95)],
                       network_controller=[dev(0x8086, 0x06f0)])


def test_device_set_lists_watched_pci_devices():
    assert dh.device_set(NVIDIA_LAPTOP) == {"8086:9bc4", "10de:1f95", "8086:06f0"}


def test_usb_devices_and_unwatched_classes_are_ignored():
    r = report(graphics_card=[dev(0x10de, 0x1f95)], keyboard=[dev(0x046d, 0xc31c, "USB")],
               network_controller=[dev(0x0bda, 0x8179, "USB")], bridge=[dev(0x8086, 0x1234)])
    assert dh.device_set(r) == {"10de:1f95"}


def test_new_machine_without_report_needs_update():
    assert dh.needs_update(NVIDIA_LAPTOP, None)


def test_same_devices_need_no_update_even_if_other_fields_differ():
    other = json.loads(json.dumps(NVIDIA_LAPTOP))
    other["hardware"]["memory"] = [{"size": 1}]
    assert not dh.needs_update(other, NVIDIA_LAPTOP)


def test_swapped_gpu_needs_update():
    swapped = report(graphics_card=[dev(0x8086, 0x9bc4), dev(0x10de, 0x2520)],
                     network_controller=[dev(0x8086, 0x06f0)])
    assert dh.needs_update(swapped, NVIDIA_LAPTOP)


def test_detect_writes_report_and_marks_pending(tmp_path):
    facter, pending = tmp_path / "facter.json", tmp_path / "pending"
    assert dh.detect(lambda: NVIDIA_LAPTOP, facter, pending) is True
    assert json.loads(facter.read_text()) == NVIDIA_LAPTOP
    assert pending.exists()
    assert oct(facter.stat().st_mode & 0o777) == "0o644"


def test_detect_leaves_unchanged_report_alone(tmp_path):
    facter, pending = tmp_path / "facter.json", tmp_path / "pending"
    facter.write_text(json.dumps(NVIDIA_LAPTOP))
    before = facter.stat().st_mtime_ns
    assert dh.detect(lambda: NVIDIA_LAPTOP, facter, pending) is False
    assert facter.stat().st_mtime_ns == before and not pending.exists()


def test_detect_retries_a_pending_rebuild_from_an_earlier_boot(tmp_path):
    facter, pending = tmp_path / "facter.json", tmp_path / "pending"
    facter.write_text(json.dumps(NVIDIA_LAPTOP))
    pending.touch()
    assert dh.detect(lambda: NVIDIA_LAPTOP, facter, pending) is True


def test_detect_keeps_old_report_when_facter_fails(tmp_path):
    facter, pending = tmp_path / "facter.json", tmp_path / "pending"
    facter.write_text(json.dumps(NVIDIA_LAPTOP))

    def broken():
        raise RuntimeError("facter crashed")
    assert dh.detect(broken, facter, pending) is False
    assert json.loads(facter.read_text()) == NVIDIA_LAPTOP


class Runner:
    def __init__(self, code=0):
        self.code, self.calls = code, []

    def __call__(self, cmd):
        self.calls.append(cmd)
        return SimpleNamespace(returncode=self.code, stdout="", stderr="")


def test_apply_rebuilds_for_next_boot_and_asks_for_restart(tmp_path):
    pending, flag = tmp_path / "pending", tmp_path / "run/restart-needed"
    pending.touch()
    run = Runner()
    assert dh.apply(run, pending, flag, new_system=lambda: "/nix/store/b", booted="/nix/store/a")
    assert run.calls == [["nixos-rebuild", "boot", "--flake", "/etc/nixos#dawn", "--no-write-lock-file"]]
    assert not pending.exists() and flag.exists()


def test_apply_without_a_new_system_asks_for_nothing(tmp_path):
    pending, flag = tmp_path / "pending", tmp_path / "restart-needed"
    pending.touch()
    assert dh.apply(Runner(), pending, flag, new_system=lambda: "/nix/store/a", booted="/nix/store/a")
    assert not flag.exists()


def test_failed_rebuild_stays_pending_for_next_boot(tmp_path):
    pending, flag = tmp_path / "pending", tmp_path / "restart-needed"
    pending.touch()
    assert not dh.apply(Runner(code=1), pending, flag, new_system=lambda: "/x", booted="/y")
    assert pending.exists() and not flag.exists()


def test_restart_notice_once_per_session(tmp_path):
    flag, shown = tmp_path / "restart-needed", tmp_path / "shown"
    assert not dh.should_offer_restart(flag, shown)
    flag.touch()
    assert dh.should_offer_restart(flag, shown)
    shown.touch()
    assert not dh.should_offer_restart(flag, shown)


def test_wl_notice_only_once_ever(tmp_path):
    seen = tmp_path / "state/wl-notice"
    assert dh.should_warn_wl(True, seen)
    seen.parent.mkdir()
    seen.touch()
    assert not dh.should_warn_wl(True, seen)
    assert not dh.should_warn_wl(False, tmp_path / "nope")
