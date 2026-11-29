from dawn_undo import previous_generation, should_notify

LISTING = """\
   1   2026-11-01 10:00:00
   2   2026-11-08 10:00:00
   3   2026-11-15 10:00:00   (current)
"""


def test_previous_generation_is_the_one_before_current():
    assert previous_generation(LISTING) == 2


def test_no_previous_generation_when_current_is_first():
    assert previous_generation("   1   2026-11-01 10:00:00   (current)\n") is None


def test_empty_listing_has_no_previous_generation():
    assert previous_generation("") is None


def test_notify_when_booted_system_changed():
    assert should_notify("/nix/store/b", "/nix/store/a") is True


def test_no_notify_when_booted_system_unchanged():
    assert should_notify("/nix/store/a", "/nix/store/a") is False


def test_first_boot_ever_does_not_notify():
    assert should_notify("/nix/store/a", None) is False


from dawn_undo import update_title


def test_title_names_the_new_dawn_version():
    assert update_title("2.0", "1.0") == "Dawn updated to 2.0"


def test_title_is_plain_when_version_unchanged_or_unknown():
    assert update_title("2.0", "2.0") == "Your computer updated"
    assert update_title("2.0", None) == "Your computer updated"
    assert update_title(None, "1.0") == "Your computer updated"
