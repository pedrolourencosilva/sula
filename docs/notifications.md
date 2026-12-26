# Notifications and sounds

Notifications show next to the bar, and wait in their menu until you dismiss them. Open it with `Super + N`.

Only one program can show notifications: the first to start. Do not run another, such as mako or dunst, with Sula.

## Settings

In **Settings → Notifications** you can choose where popups show and for how long, hide their previews, turn on Do Not Disturb, also while you share the screen, and choose what each app may do.

## Sounds

Cove is Sula's own set of sounds, for controls, typing, the launcher, screenshots, notifications, devices and passwords. It plays through PipeWire's `pw-play`. Turn sounds on or off, and set their volume, in **Settings → Sound**.

- **Do Not Disturb** silences notifications, critical ones too.
- **Low battery** has a sound of its own. It plays once at 5% or below, and again only after charging or going above 6%.
- **USB devices** play a sound when you connect them. Those built into the computer do not.
- **Logging in and out** play one too, through `scripts/start` and Log out in the control centre.
- **The lock screen** needs hyprlock's log in the user journal.
- **The login screen** needs Qt Multimedia, and an audio output that SDDM can use.

To turn off every sound in a session, set `SULA_SOUNDS=0` in its environment.
