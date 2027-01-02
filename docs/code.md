# How the code is laid out

- `shell.qml`: entry point
- `modules/`: what is on the screen, a folder for each part: `bar/`, `menus/` (what opens from the bar), `launcher/`, `dock/` (and the window
  switcher), `notices/`, `screenshot/`, `widgets/`, `settings/` and `edit/` ("Edit bar & widgets")
- `common/`: the look: the theme, the spring, text and icons
- `common/options/`: what the user chose, and how it is saved and applied
- `common/state/`: what the shell is showing: the open menu, the launcher, the notifications
- `services/`: what the system tells and does: sound, screens, Bluetooth, weather
- `pieces/`: what the windows share: the glass, buttons, sliders
- `scripts/`: what runs outside the shell: the `sula` command, screenshots, the weather
- `tests/`: the tests, one program each
- `system/`: what other programs use: `lock/` (the configs of hyprlock and hypridle, and the PAM rules for the finger), `sddm/` (the login screen), `apps/` (sula's colours in GTK, Qt and Zathura)
- `assets/`: what is not code: `sounds/`, `names/` (of emoji and units), `licenses/`
- `native/`: what is compiled: the Bluetooth program and a small plugin for the pointer
