# Login screen

A theme for [SDDM](https://github.com/sddm/sddm) with the look of the [lock screen](lock-screen.md), so logging in and unlocking feel the same.

It shows the time, the last person to log in, the password field, and buttons to restart or turn off the computer. Click the name to choose another person. It starts the last session used. With more than one installed (Hyprland and KDE Plasma, say), its name is beside the power button: click it to choose another, or press Left or Right.

## Set it up by hand

`sula install` offers this. Otherwise, run these as root from the folder of Sula, with your user name for `$USER`:

```sh
install -d /usr/share/sddm/themes/sula
cp -r system/sddm/. /usr/share/sddm/themes/sula/
install -d -o "$USER" -m 755 "/var/lib/sula/$USER"
```

Then put this in a file in `/etc/sddm.conf.d/`, and restart:

```ini
[Theme]
Current=sula
```

SDDM reads every file in that folder, backups too.

## Try it without logging out

```sh
sddm-greeter-qt6 --test-mode --theme system/sddm
```

## Your wallpaper

The login screen cannot read your home. When you choose a wallpaper, Sula writes a small, blurred copy to `/var/lib/sula/<your user>`, if that folder exists and is yours. Each person has their own.
