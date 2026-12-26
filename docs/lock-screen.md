# Lock screen

Lock with `Super + L`, or from the control centre. The lock is [hyprlock](https://wiki.hypr.land/Hypr-Ecosystem/hyprlock/), in Sula's look, and [hypridle](https://wiki.hypr.land/Hypr-Ecosystem/hypridle/) starts it.

It shows the time, your wallpaper, blurred, and the password field. With a reader, a fingerprint works too, through fprintd. Its icon needs a Nerd Font.

## When it locks

| After | What happens |
|---|---|
| 2.5 minutes | The laptop's screen dims |
| 5 minutes | The computer locks |
| 7.5 minutes | The screens turn off |
| 10 minutes | The computer sleeps |

Change these in **Settings → Power & lock**. Video, games and music keep the computer awake.

## Set it up by hand

`sula install` does this for you. Otherwise, from the folder of Sula:

```sh
cp system/lock/hyprlock.conf system/lock/hypridle.conf ~/.config/hypr/
systemctl --user enable --now hypridle
```

To lock with a key of your own, go through `loginctl`:

```lua
hl.bind("SUPER + SHIFT + L", hl.dsp.exec_cmd("loginctl lock-session"))
```

## If hyprlock crashes

Set `misc.allow_session_lock_restore = true` in Hyprland. Then you can start hyprlock again and unlock.
