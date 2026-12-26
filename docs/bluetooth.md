# Bluetooth pairing

Sula pairs devices from its menu, including phones and keyboards that need a code. A small program answers BlueZ and hands the codes to Sula. It sleeps until it is called.

Without it, Sula leaves phones, computers and keyboards out of the list. Headphones, speakers and mice can then be paired by another agent, such as `bt-agent --capability=NoInputNoOutput` from bluez-tools.

With it, other devices can find this computer while the list of devices is open.

## Set it up by hand

`sula install` offers this. Otherwise, build it from the folder of Sula. It needs a C compiler, pkg-config and libsystemd:

```sh
mkdir -p native/build
cc -O2 -o native/build/sula-bluetooth native/sula-bluetooth.c $(pkg-config --cflags --libs libsystemd)
```

Only one agent answers at a time. Turn off any other, such as `bt-agent` or the one of Blueman:

```sh
systemctl --user disable --now bt-agent
```

Then start it with your session:

```sh
mkdir -p ~/.config/systemd/user
cp system/units/sula-bluetooth.service ~/.config/systemd/user/
systemctl --user daemon-reload
systemctl --user enable --now sula-bluetooth
```
