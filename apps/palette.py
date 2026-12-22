"""The colours sula gives to other programs, worked out in one place."""
import colorsys
import os
from pathlib import Path
import subprocess
from typing import NamedTuple


class Palette(NamedTuple):
    light: bool
    content: str
    bars: str
    raised: str      # menus, cards
    text: str
    dimmed: str
    accent: str      # switches, main buttons
    on_accent: str
    selected: str


DARK = Palette(False, *"#1b1c1e #232426 #2c2d30 #f2f2f3 #a9abaf #dddddd #1b1c1e #424345".split())
LIGHT = Palette(True, *"#e4e5e7 #d6d8da #eeeff0 #212225 #4b4e54 #3f4247 #ffffff #c1c4c8".split())


def rgb(color):
    return [int(color[i:i + 2], 16) / 255 for i in (1, 3, 5)]


def mix(one, other, share):
    return "#%02x%02x%02x" % tuple(round(255 * (a + (b - a) * share)) for a, b in zip(rgb(one), rgb(other)))


def luminance(color):
    r, g, b = (c / 12.92 if c <= .03928 else ((c + .055) / 1.055) ** 2.4 for c in rgb(color))
    return .2126 * r + .7152 * g + .0722 * b


def contrast(one, other):
    a, b = luminance(one) + .05, luminance(other) + .05
    return max(a, b) / min(a, b)


# Colours with a meaning, for code and for messages
INKS = {   # red, green, yellow, blue, purple, teal
    True: "#b32638 #287044 #855700 #145ca5 #813b9e #006967".split(),
    False: "#f48787 #a4d5a2 #e7c787 #8dc4ff #d5a5fa #78d7cb".split(),
}


def readable(ink, p):
    """The ink, moved towards the text until it reads well on the current line, the hardest place."""
    share = 0
    while contrast(mix(ink, p.text, share), current_line(p)) < 4.5 and share < 1:
        share += .05
    return mix(ink, p.text, share)


def current_line(p):
    return mix(p.content, p.text, .05)


def tinted(hue, saturation):
    """Dark, in the wallpaper's hue. The numbers follow tint() in BarTone.qml and the tint values in
    Theme.qml: the bars are sula's own colour and the content the same one, darker (Pedro, 2026-12-22)."""
    if saturation < .05:   # a grey wallpaper stays grey
        return DARK

    def color(strength, lightness):
        return "#%02x%02x%02x" % tuple(round(255 * c) for c in colorsys.hls_to_rgb(hue, lightness, strength))
    strong = max(.35, min(.6, saturation * 1.3))
    content, raised, dimmed = color(strong, .125), color(strong, .23), color(.2, .71)
    while contrast(dimmed, raised) < 4.5:   # yellows and greens are lighter than they measure
        dimmed = mix(dimmed, DARK.text, .1)
    return DARK._replace(content=content, bars=color(strong, .17), raised=raised, dimmed=dimmed,
                         accent=color(.58, .76), on_accent=content, selected=color(strong, .27))


def from_wallpaper(state):
    image = (state / "wallpaper").read_text().rstrip("\n")
    if not os.path.isabs(image):
        raise ValueError("no wallpaper")
    found = subprocess.check_output(
        ["magick", "-define", "jpeg:size=480x270", image + "[0]", "-resize", "480x270^", "-gravity", "south",
         "-crop", "50%x15%+0+0", "+repage", "-resize", "1x1!", "-format", "%[fx:r] %[fx:g] %[fx:b]", "info:"],
        timeout=12)
    hue, _, saturation = colorsys.rgb_to_hls(*map(float, found.split()))
    return tinted(hue, saturation)


def material(options, chosen=None):
    """The programs' own theme when one is chosen, or else sula's. Liquid has no look of its own in
    them yet (Pedro, 2026-12-22): Dark stands in for it."""
    if chosen in ("dark", "light", "wallpaper"):
        return chosen
    if options.get("liquid") is True:
        return "light" if options.get("light") is True else "dark"
    return "wallpaper" if options.get("tone") == "wallpaper" else "dark"


def palette(name, state: Path):
    return LIGHT if name == "light" else from_wallpaper(state) if name == "wallpaper" else DARK
