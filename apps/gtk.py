"""GTK 3 and GTK 4 programs. Only colours: no sizes, no transparency.

GTK 3 reads a theme again only when its name changes, so sula's gets a new name with each palette and
programs that are open follow. GTK 4 programs read gtk.css once, but keep to light or dark by
themselves: the file has both, and only a new wallpaper colour waits for them to open again.

sula's line goes at the top of gtk.css, so the person's own rules win. They can use @sula_content and
@sula_bars, for instance to keep a window see-through: alpha(@sula_content, 0.6)."""
import hashlib
import os
from pathlib import Path
import shutil

from palette import DARK, LIGHT, contrast, mix

NAME = "GTK"
LINE = '@import url("sula.css");'
INTERFACE = "org.gnome.desktop.interface"
EDITOR = "org.gnome.TextEditor"


def colors(p):
    names = {
        "sula_content": p.content, "sula_bars": p.bars,
        "accent_bg_color": p.accent, "accent_fg_color": p.on_accent, "accent_color": p.accent,
        "window_bg_color": "@sula_content", "window_fg_color": p.text,
        "view_bg_color": "@sula_content", "view_fg_color": p.text,
        "dialog_bg_color": p.content, "dialog_fg_color": p.text,
        "overview_bg_color": p.bars, "overview_fg_color": p.text,
    }
    for bar in ("headerbar", "sidebar", "secondary_sidebar"):
        names |= {bar + "_bg_color": "@sula_bars", bar + "_backdrop_color": "@sula_bars", bar + "_fg_color": p.text}
    names["headerbar_border_color"] = p.text
    for raised in ("card", "popover", "thumbnail"):
        names |= {raised + "_bg_color": p.raised, raised + "_fg_color": p.text}
    return "".join(f"@define-color {name} {color};\n" for name, color in names.items())


def sheet(now, dark):
    """The colours now, then both for the GTK 4 versions (4.20 on) that switch by themselves."""
    return ("/* Written by sula: changes here are lost. */\n" + colors(now)
            + "@media (prefers-color-scheme: light) {\n" + colors(LIGHT) + "}\n"
            + "@media (prefers-color-scheme: dark) {\n" + colors(dark) + "}\n")


# Code in GNOME Text Editor and others with GtkSourceView: its own colours are too faint on these.
INKS = {   # red, green, yellow, blue, purple, teal
    True: "#b32638 #287044 #855700 #145ca5 #813b9e #006967".split(),
    False: "#f48787 #a4d5a2 #e7c787 #8dc4ff #d5a5fa #78d7cb".split(),
}
SCHEMES = ("sula-light", "sula-dark")


def readable(ink, p):
    """The ink, moved towards the text until it reads well on the current line, the hardest place."""
    share = 0
    while contrast(mix(ink, p.text, share), current_line(p)) < 4.5 and share < 1:
        share += .05
    return mix(ink, p.text, share)


def current_line(p):
    return mix(p.content, p.text, .05)


def scheme(p):
    red, green, yellow, blue, purple, teal = (readable(ink, p) for ink in INKS[p.light])
    comment = readable(p.dimmed, p)
    marked = p.selected
    styles = [f'<style name="text" background="{p.content}" foreground="{p.text}"/>',
              f'<style name="selection" background="{marked}" foreground="{p.text}"/>',
              f'<style name="cursor" foreground="{p.text}"/>',
              f'<style name="current-line" background="{current_line(p)}"/>',
              f'<style name="current-line-number" background="{current_line(p)}" foreground="{p.text}"/>',
              f'<style name="line-numbers" foreground="{comment}"/>',   # no background: see-through windows stay whole
              f'<style name="draw-spaces" foreground="{p.dimmed}"/>',
              f'<style name="background-pattern" background="{current_line(p)}"/>',
              f'<style name="map-overlay" background="{p.dimmed}"/>',
              f'<style name="right-margin" background="{p.dimmed}" foreground="{p.dimmed}"/>',
              f'<style name="search-match" background="{marked}" foreground="{p.text}"/>',
              '<style name="bracket-match" bold="true"/>']
    for color, names in ((comment, "comment shebang doc-comment-element"), (teal, "string type heading"),
                         (red, "special-char link-text"), (yellow, "statement preprocessor list-marker"),
                         (blue, "function link-destination net-address"), (green, "identifier"),
                         (purple, "number decimal base-n-integer floating-point boolean constant "
                                  "inline-code preformatted-section")):
        bold = ("statement", "type", "heading", "list-marker")
        styles += [f'<style name="def:{name}" foreground="{color}"{" bold=" + chr(34) + "true" + chr(34) if name in bold else ""}/>'
                   for name in names.split()]
    styles += [f'<style name="def:error" underline="error" underline-color="{red}"/>',
               f'<style name="def:warning" underline="error" underline-color="{yellow}"/>',
               f'<style name="def:note" foreground="{p.text}" background="{marked}" bold="true"/>',
               '<style name="def:deletion" strikethrough="true"/>', '<style name="def:emphasis" italic="true"/>',
               '<style name="def:strong-emphasis" bold="true"/>', '<style name="def:underlined" underline="single"/>']
    own, other = ("light", "dark") if p.light else ("dark", "light")
    return (f'<?xml version="1.0" encoding="UTF-8"?>\n<!-- Written by sula: changes here are lost. -->\n'
            f'<style-scheme id="sula-{own}" name="Sula {own.title()}" version="1.0">\n<author>sula</author>\n'
            f'<metadata><property name="variant">{own}</property>'
            f'<property name="{other}-variant">sula-{other}</property></metadata>\n' + "\n".join(styles) + "\n</style-scheme>\n")


def parent(folders, light):
    """adw-gtk3, the look of GTK 4 for GTK 3, wherever it is installed."""
    name = "adw-gtk3" if light else "adw-gtk3-dark"
    return next((folder / "themes" / name for folder in folders if (folder / "themes" / name / "gtk-3.0/gtk.css").is_file()), None)


def is_ours(theme):
    return theme.startswith("sula-")


def themes(data):
    """The themes sula made, known by the mark it left in them."""
    return [t for t in (data / "themes").glob("sula-*") if (t / ".sula").is_file()]


def apply(p, dark, undo, config, data):
    css = sheet(p, dark)
    from undo import write
    write(config / "gtk-4.0/sula.css", css)
    undo.line(config / "gtk-4.0/gtk.css", LINE)
    for look in (LIGHT, dark):
        write(data / f"gtksourceview-5/styles/sula-{'light' if look.light else 'dark'}.xml", scheme(look))
    folders = [data, *(Path(d) for d in (os.environ.get("XDG_DATA_DIRS") or "/usr/local/share:/usr/share").split(":") if d)]
    base = parent(folders, p.light)
    if base:
        made = [f'@import url("{(base / kind / "gtk.css").as_uri()}");\n' + colors(p) for kind in ("gtk-3.0", "gtk-4.0")]
        theme = data / "themes" / ("sula-" + hashlib.sha1("".join(made).encode()).hexdigest()[:8])
        for kind, text in zip(("gtk-3.0", "gtk-4.0"), made):
            for file in ("gtk.css", "gtk-dark.css"):   # the second is read when the person always prefers dark
                write(theme / kind / file, text)
        write(theme / "index.theme", f"[Desktop Entry]\nType=X-GNOME-Metatheme\nName={theme.name}\n\n[X-GNOME-Metatheme]\nGtkTheme={theme.name}\n")
        write(theme / ".sula", "")
        undo.setting(INTERFACE, "gtk-theme", theme.name, is_ours)
        for old in themes(data):
            if old != theme:
                shutil.rmtree(old)
    undo.setting(EDITOR, "style-scheme", SCHEMES[0] if p.light else SCHEMES[1], SCHEMES.__contains__)


def restore(undo, config, data):
    undo.unset(INTERFACE, "gtk-theme", is_ours)
    undo.unset(EDITOR, "style-scheme", SCHEMES.__contains__)
    undo.unline(config / "gtk-4.0/gtk.css", LINE)
    for file in (config / "gtk-4.0/sula.css", *(data / f"gtksourceview-5/styles/{name}.xml" for name in SCHEMES)):
        file.unlink(missing_ok=True)
    for theme in themes(data):
        shutil.rmtree(theme)
