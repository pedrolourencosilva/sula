"""Qt and KDE programs. Only colours, except the widget style (Pedro, 2026-12-22): Kvantum where it is
installed with the KvLibadwaita theme, and Fusion, which every Qt has, elsewhere.

Qt programs get the colours through qt5ct and qt6ct, when the session uses them. KDE programs choose a
colour scheme by themselves outside Plasma, and follow the one named in kdeglobals; one set in a
program's own file wins, as the person's choice. All of them read it when they open.

In each file only sula's keys change: fonts and the rest stay. The icons are the person's too, in the light or
the dark version of the same theme, or they would not show on the other ground."""
from pathlib import Path
import re
import shutil

from palette import INKS, mix, readable, rgb
from undo import data_folders, write


NAME = "Qt and KDE"
OURS = "sula-apps"
PLUGINS = {5: ("/usr/lib/qt/plugins", "/usr/lib/qt5/plugins", "/usr/lib64/qt5/plugins", "/usr/lib/*/qt5/plugins"),
           6: ("/usr/lib/qt6/plugins", "/usr/lib64/qt6/plugins", "/usr/lib/*/qt6/plugins")}


def plugin(version, name):
    return any(next(Path("/").glob(f"{folder}/{name}"[1:]), None) for folder in PLUGINS[version])


def available():
    """Something that will show it: a way for Qt programs to take the colours, or the KDE ones."""
    return any(plugin(version, f"platformthemes/libqt{version}ct.so") for version in PLUGINS) or any(
        next(Path("/").glob(f"{folder}/libKF6ColorScheme.so*"), None) for folder in ("usr/lib", "usr/lib64", "usr/lib/*"))


def kvantum_base(folders, light):
    name = "KvLibadwaita" + ("" if light else "Dark")
    for folder in folders:
        found = [folder / "Kvantum/KvLibadwaita" / (name + end) for end in (".svg", ".kvconfig")]
        if all(file.is_file() for file in found):
            return found
    return None


def icons(theme, light, folders):
    """The light or dark version of an icon theme, where it has both, or None to leave it."""
    name = re.fullmatch(r"(.+)-(dark|light)", theme, re.I)
    if not name or (name[2].lower() == "light") == light:
        return theme if name else None
    ends = ("Light", "light") if light else ("Dark", "dark")
    others = [f"{name[1]}-{end}" for end in ends] + [name[1]]   # breeze-dark is the dark version of breeze
    return next((other for other in others if any((folder / "icons" / other / "index.theme").is_file() for folder in folders)), None)


def faded(p):
    return mix(p.text, p.content, .55)   # what cannot be used now


# KDE

def kde_scheme(p):
    def numbers(color):
        return ",".join(str(round(255 * part)) for part in rgb(color))
    red, green, yellow = (readable(ink, p) for ink in INKS[p.light][:3])
    text = ""
    for name, ground, other in (
            ("Window", p.bars, p.content), ("View", p.content, mix(p.content, p.bars, .5)), ("Button", p.raised, p.bars),
            ("Header", p.bars, p.content), ("Header][Inactive", p.bars, p.content), ("Tooltip", p.raised, p.bars),
            ("Complementary", p.bars, p.content), ("Selection", p.selected, p.selected)):
        colors = {"BackgroundNormal": ground, "BackgroundAlternate": other, "DecorationFocus": p.accent,
                  "DecorationHover": p.accent, "ForegroundNormal": p.text, "ForegroundInactive": p.dimmed,
                  "ForegroundActive": p.text, "ForegroundLink": p.accent, "ForegroundVisited": p.dimmed,
                  "ForegroundNegative": red, "ForegroundNeutral": yellow, "ForegroundPositive": green}
        text += f"[Colors:{name}]\n" + "".join(f"{key}={numbers(color)}\n" for key, color in colors.items()) + "\n"
    return text + f"""[ColorEffects:Disabled]
ColorAmount=0
ColorEffect=0
ContrastAmount=0.65
ContrastEffect=1
IntensityAmount=0
IntensityEffect=0

[ColorEffects:Inactive]
Enable=false

[WM]
activeBackground={numbers(p.bars)}
activeForeground={numbers(p.text)}
inactiveBackground={numbers(p.bars)}
inactiveForeground={numbers(p.dimmed)}

[KDE]
contrast=4

[General]
ColorScheme={OURS}
Name=Sula
"""


# qt5ct and qt6ct

def qtct_palette(p, version):
    def lighter(share):
        return mix(p.bars, "#ffffff", share)

    def darker(share):
        return mix(p.bars, "#000000", share)

    def roles(text):   # in the order of QPalette::ColorRole
        found = [text, p.raised, lighter(.2), lighter(.1), darker(.35), darker(.2), text, "#ffffff", text, p.content,
                 p.bars, "#000000", p.selected, p.text, p.accent, p.dimmed, mix(p.content, p.bars, .5), "#000000",
                 p.raised, p.text]
        found = ["#ff" + color[1:] for color in found] + ["#80" + p.text[1:]]
        return ", ".join(found + (["#ff" + p.accent[1:]] if version == 6 else []))
    return (f"[ColorScheme]\nactive_colors={roles(p.text)}\ninactive_colors={roles(p.text)}\n"
            f"disabled_colors={roles(faded(p))}\n")


# Kvantum: the greys of KvLibadwaita moved onto the palette, its blue onto the accent

def kvantum_theme(p, drawing, config):
    if p.light:
        steps = [(0, "#000000"), (0x44, p.text), (0x98, p.dimmed), (0xc8, mix(p.bars, "#000000", .12)),
                 (0xe6, p.bars), (0xf5, p.bars), (0xfa, p.content), (0xff, p.content)]
    else:
        steps = [(0, "#000000"), (0x1e, mix(p.content, "#000000", .15)), (0x28, p.content), (0x2c, p.content),
                 (0x32, p.bars), (0x3c, p.raised), (0x4d, mix(p.raised, p.text, .1)), (0x98, p.dimmed),
                 (0xdf, p.text), (0xff, "#ffffff")]

    def moved(match):
        color = match[0].lower()
        if color in ("#3584e4", "#4990e7", "#4285f4", "#3c84f7", "#81abdf"):
            return p.accent
        parts = [255 * part for part in rgb(color)]
        if max(parts) - min(parts) > 4:   # a colour with a meaning
            return color
        grey = sum(parts) / 3
        for (low, one), (high, other) in zip(steps, steps[1:]):
            if low <= grey <= high:
                return mix(one, other, (grey - low) / (high - low))
    drawing, config = (re.sub(r"#[0-9a-fA-F]{6}\b", moved, text) for text in (drawing, config))
    # The light theme darkens the tabs that are not chosen, which then look chosen; the dark one does not
    drawing = re.sub(r'<g\b[^>]*\bid="tab-normal[^"]*"[^>]*>', lambda tag: re.sub(r"opacity:1\b", "opacity:0", tag[0]), drawing)
    # Windows and toolbars in the tone of the bars, as in Fusion: sidebars show the window behind them
    for part, color in (("(window|menubar)-normal", p.bars), ("itemview-(toggled|pressed)", p.selected)):
        drawing = re.sub(rf'<[^>]*\bid="{part}[^"]*"[^>]*>', lambda tag: re.sub("fill:#[0-9a-f]{6}", "fill:" + color, tag[0]), drawing)
    for key, value in {
            "window.color": p.bars, "base.color": p.content, "alt.base.color": mix(p.content, p.bars, .5),
            "button.color": p.raised, "highlight.color": p.selected, "inactive.highlight.color": p.selected,
            "highlight.text.color": p.text, "text.color": p.text, "window.text.color": p.text,
            "button.text.color": p.text, "tooltip.text.color": p.text, "progress.indicator.text.color": p.text,
            "disabled.text.color": faded(p), "link.color": p.accent, "link.visited.color": p.dimmed,
            "transparent_dolphin_view": "false"}.items():   # its files on the content, its sidebar on the bars
        config = re.sub(rf"^{re.escape(key)}=.*$", f"{key}={value}", config, flags=re.M)
    # The corners of menus, as the windows' (Pedro, 2026-12-22)
    config = re.sub(r"^\[Menu\]\n(?:(?!\[).*\n)*", lambda menu: re.sub(
        r"^(frame\.(?:top|bottom|left|right))=.*$", r"\1=14", menu[0], flags=re.M), config, flags=re.M)
    return drawing, config


def apply(p, dark, undo, config, data):
    write(data / f"color-schemes/{OURS}.colors", kde_scheme(p))
    undo.option(config / "kdeglobals", "UiSettings", "ColorScheme", OURS)
    base = kvantum_base([config, *data_folders(data)], p.light)
    kvantum = {version: bool(base) and plugin(version, "styles/libkvantum.so") for version in PLUGINS}
    if any(kvantum.values()):
        drawing, settings = kvantum_theme(p, *(file.read_text() for file in base))
        write(config / f"Kvantum/{OURS}/{OURS}.svg", drawing)
        write(config / f"Kvantum/{OURS}/{OURS}.kvconfig", settings)
        undo.option(config / "Kvantum/kvantum.kvconfig", "General", "theme", OURS)
    for version in PLUGINS:
        name = f"qt{version}ct"
        if not plugin(version, f"platformthemes/lib{name}.so"):
            continue
        colors = config / name / "colors" / f"{OURS}.conf"
        write(colors, qtct_palette(p, version))
        for key, value in (("color_scheme_path", str(colors)), ("custom_palette", "true"),
                           ("style", "kvantum" if kvantum[version] else "Fusion")):
            undo.option(config / name / f"{name}.conf", "Appearance", key, value)
        theirs = undo.given(config / name / f"{name}.conf", "Appearance", "icon_theme")
        fitting = theirs and icons(theirs, p.light, data_folders(data))
        if fitting:
            undo.option(config / name / f"{name}.conf", "Appearance", "icon_theme", fitting)


def restore(undo, config, data):
    undo.unoption(config / "kdeglobals", "UiSettings", "ColorScheme")
    undo.unoption(config / "Kvantum/kvantum.kvconfig", "General", "theme")
    for version in PLUGINS:
        name = f"qt{version}ct"
        for key in ("icon_theme", "style", "custom_palette", "color_scheme_path"):
            undo.unoption(config / name / f"{name}.conf", "Appearance", key)
        (config / name / "colors" / f"{OURS}.conf").unlink(missing_ok=True)
    (data / f"color-schemes/{OURS}.colors").unlink(missing_ok=True)
    if (config / f"Kvantum/{OURS}").is_dir():
        shutil.rmtree(config / f"Kvantum/{OURS}")
