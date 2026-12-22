# Bluetooth pairing

Pairing Bluetooth devices is answered by a small program in `native/`, asleep until BlueZ calls it. It hands the codes of phones and keyboards to sula, and leaves what needs no code (headphones, speakers, mice) to pair by itself. It needs a C compiler, pkg-config and libsystemd:

From the folder of sula:

```sh
mkdir -p native/build
cc -O2 -o native/build/sula-bluetooth native/sula-bluetooth.c $(pkg-config --cflags --libs libsystemd)
```

Building the whole of `native/` with CMake also makes it. Then add a user unit, `~/.config/systemd/user/sula-bluetooth.service`:

```ini
[Unit]
Description=sula Bluetooth pairing agent
PartOf=graphical-session.target
After=graphical-session.target

[Service]
ExecStart=%h/.config/quickshell/sula/native/build/sula-bluetooth
Slice=session.slice
Restart=on-failure

[Install]
WantedBy=graphical-session.target
```

Only one agent answers at a time: turn off any other (`systemctl --user disable --now bt-agent`, or the one of Blueman).

```sh
systemctl --user enable --now sula-bluetooth
```

Without it, sula leaves phones, computers and keyboards out of the list, and any other agent can pair the rest, such as `bt-agent --capability=NoInputNoOutput` from bluez-tools. With it, other devices can find this computer while the list of devices is open.
