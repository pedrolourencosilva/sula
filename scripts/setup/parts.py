"""The programs sula uses and can do without: what each is for, the commands that say it is here, and the
packages that bring them. One place for `sula check` and the installer."""

import system as s

# what it is for, commands (all of them), Arch packages
PROGRAMS = [
    ("Updates", ["git"], ["git"]),
    ("Update notifications", ["notify-send"], ["libnotify"]),
    ("Screenshots and colour picker", ["grim", "wl-copy"], ["grim", "wl-clipboard"]),
    ("Clipboard history", ["cliphist", "wl-paste"], ["cliphist", "wl-clipboard"]),
    ("Screen lock", ["hyprlock"], ["hyprlock"]),
    ("Automatic lock and sleep", ["hypridle"], ["hypridle"]),
    ("Night light", ["hyprsunset"], ["hyprsunset"]),
    ("Colours from the wallpaper", ["magick"], ["imagemagick"]),
    ("Opening links", ["xdg-open"], ["xdg-utils"]),
    ("Sounds", ["pw-play"], ["pipewire-audio"]),
]


def programs():
    """Git only looks for versions: a package does not need it."""
    return [p for p in PROGRAMS if p[0] != "Updates" or not s.packaged()]


LAPTOP = [("Dimming before the lock", ["brightnessctl"], ["brightnessctl"])]

# service, what it is for, whether it is the person's own. Never installed: they could fight what is there
SERVICES = [
    ("NetworkManager", "Network", False),
    ("upower", "Battery", False),
    ("bluetooth", "Bluetooth", False),
    ("pipewire", "Volume", True),
]
