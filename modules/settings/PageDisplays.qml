import QtQuick
import qs.common
import qs.services
import "../../services/displayGeometry.js" as Geometry

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    readonly property var output: map.output
    readonly property var panel: Displays.outputs.find(o => o.internal && o.enabled) ?? null
    readonly property bool live: !!output && output.enabled && Displays.ready && !Displays.busy
        && !Displays.layoutBusy && !Displays.error
    // Another screen keeps a picture of its own, so this one may go off or show another's.
    readonly property bool spare: Displays.outputs.some(o => o.enabled && !o.mirrorOf && o.id !== output?.id)
    readonly property var mode: output?.geometry ? ({ width: output.geometry.width, height: output.geometry.height,
        rate: output.currentRate, scale: output.geometry.scale, transform: output.geometry.transform }) : null
    function pick(connector) { map.picked = connector; }
    readonly property bool known: Displays.ready && !!output   // until then, what is found is just there
    function offers(key) { return view.support.display(key, output); }
    readonly property var group: view.support.resolutions(output) ?? null
    function hertz(rate) { return Math.round(rate * 100) / 100 + " Hz"; }
    function percent(scale) { return Math.round(scale * 100) + "%"; }
    readonly property var scales: view.support.scales(output)

    // Sends the screens as they are, with `patch` on the one picked. They are moved as little as it
    // takes for all to keep touching, none over another.
    function change(patch) {
        const rows = Displays.snapshot();
        const row = rows.find(r => r.id === output.id);
        Object.assign(row, patch);
        const after = Displays.outputs.map(o => {
            const r = rows.find(item => item.id === o.id);
            if (!r.enabled) return Object.assign({}, o, { enabled: false });
            return Object.assign({}, o, { enabled: true, mirrorOf: r.mirror, currentRate: r.rate,
                geometry: { x: r.x, y: r.y, width: r.width, height: r.height, scale: r.scale, transform: r.transform } });
        });
        const still = after.filter(o => o.enabled && !o.mirrorOf);
        const anchor = still.find(o => o.id === output.id) ?? still[0];
        const placed = anchor && Geometry.arrangement(after, anchor.id, anchor.geometry.x, anchor.geometry.y, 0, null);
        for (const rect of placed ?? []) {
            const r = rows.find(item => item.id === rect.id);
            r.x = rect.x;
            r.y = rect.y;
        }
        Displays.applyLayout(rows, Displays.revision);
    }
    // A screen that comes on: its largest picture, at the right of the others.
    function wake() {
        const r = output.resolutions[0];
        const right = Displays.snapshot().filter(o => o.enabled).map(o => {
            const out = Displays.outputs.find(item => item.id === o.id);
            return { x: o.x + map.sizeOf(out).width, y: o.y };
        }).sort((a, b) => b.x - a.x)[0];
        change({ enabled: true, width: r.width, height: r.height, rate: Math.max(...r.rates),
            scale: r.scales[0], transform: 0, mirror: "", x: Math.round(right?.x ?? 0), y: right?.y ?? 0 });
    }

    readonly property var shade: output ? DisplayBrightness.external(output.id) : null
    // Only where it can be changed: a monitor that refuses a change loses the line.
    readonly property bool lit: offers("Brightness")
    property var release: null
    Component.onDestruction: release?.()
    Component.onCompleted: {
        release = DisplayBrightness.acquire();
        Displays.refresh();
        DisplayBrightness.refresh();
        NightLight.refresh();
    }

    ScreenMap { id: map; visible: Displays.outputs.length > 0 }
    CardNote { x: 0; text: Displays.error ? "Could not detect displays. Reopen settings to try again." : "" }
    CardNote { x: 0; text: Displays.layoutError ? "Could not arrange the displays. Try again." : "" }
    Column {   // with no spacing: what a display does not offer goes with its gap
        width: parent.width
        SettingAppear {
            ready: page.known
            bleed: Theme.iconSize + Theme.settingsLinePad
            shown: page.offers("Enable display") || page.offers("Mirror built-in display")
            SettingSection {
                title: "Arrangement"
                icon: Icons.devices
                SettingRows {
                    SettingAppear {
                        ready: page.known
                        shown: page.offers("Mirror built-in display")
                        SettingToggle {
                            view: page.view
                            text: "Mirror built-in display"
                            usable: page.live
                            on: !!page.output?.mirrorOf
                            onToggled: value => page.change({ mirror: value ? page.panel.id : "" })
                        }
                    }
                    SettingAppear {
                        ready: page.known
                        shown: page.offers("Enable display")
                        SettingToggle {
                            view: page.view
                            text: "Enable display"
                            usable: !!page.output && !Displays.busy && !Displays.layoutBusy && (!page.output.enabled || page.spare)
                            on: !!page.output?.enabled
                            onToggled: value => value ? page.wake() : page.change({ enabled: false })
                        }
                    }
                }
            }
            Item { width: 1; height: Theme.settingsGap }
        }
        SettingAppear {
            ready: page.known
            bleed: Theme.iconSize + Theme.settingsLinePad
            shown: page.lit || page.offers("Resolution") || page.offers("Refresh rate") || page.offers("Scale")
            SettingSection {
                title: "Selected display"
                icon: Icons.brightness
                SettingRows {
                    SettingAppear {   // a monitor takes a moment to tell its brightness: the line opens when it does
                        shown: page.lit
                        SettingLevel {
                            property real dragged: -1
                            view: page.view
                            text: "Brightness"
                            level_: dragged >= 0 ? dragged : page.shade ? page.shade.level
                                : page.lit ? DisplayBrightness.level : 0
                            onMoved: at => {
                                dragged = at;
                                // The screen follows the finger. A monitor takes some half a second a change, and
                                // gets the latest one each time it is free.
                                DisplayBrightness.set(page.output.id, at);
                            }
                            onSettled: at => {
                                DisplayBrightness.set(page.output.id, at);
                                dragged = -1;
                            }
                        }
                    }
                    SettingAppear {
                        ready: page.known
                        shown: page.offers("Resolution")
                        SettingChoice {
                            view: page.view
                            text: "Resolution"
                            searchable: false
                            usable: page.live && !!page.group
                            options: (page.output?.resolutions ?? []).map(r => ({ value: r.width + "x" + r.height, name: r.width + " × " + r.height }))
                            current: page.mode ? page.mode.width + "x" + page.mode.height : ""
                            value: page.mode && page.output.enabled ? page.mode.width + " × " + page.mode.height : ""
                            onDecided: size => {
                                const r = page.output.resolutions.find(item => item.width + "x" + item.height === size);
                                page.change({ width: r.width, height: r.height,
                                    rate: r.rates.includes(page.mode.rate) ? page.mode.rate : Math.max(...r.rates),
                                    scale: r.scales.includes(page.mode.scale) ? page.mode.scale : r.scales[0] });
                            }
                        }
                    }
                    SettingAppear {
                        ready: page.known
                        shown: page.offers("Refresh rate")
                        SettingChoice {
                            view: page.view
                            text: "Refresh rate"
                            searchable: false
                            usable: page.live && !!page.group
                            options: (page.group?.rates ?? []).map(hz => ({ value: hz, name: page.hertz(hz) }))
                            current: page.mode?.rate
                            value: page.group && page.mode?.rate ? page.hertz(page.mode.rate) : ""
                            onDecided: rate => page.change({ rate: rate })
                        }
                    }
                    SettingAppear {
                        ready: page.known
                        shown: page.offers("Scale")
                        SettingChoice {
                            view: page.view
                            text: "Scale"
                            usable: page.live && page.scales.length > 0
                            options: page.scales.map(page.percent)
                            value: page.mode ? page.percent(page.mode.scale) : ""
                            onDecided: name => page.change({ scale: page.scales.find(s => page.percent(s) === name) })
                        }
                    }
                }
            }
            Item { width: 1; height: Theme.settingsGap }
        }
        SettingAppear {
            ready: page.known
            bleed: Theme.iconSize + Theme.settingsLinePad
            shown: page.offers("Rotation")
            SettingSection {
                title: "Rotation"
                icon: Icons.renew
                PictureChoice {
                    width: parent.width
                    pictureHeight: Theme.settingsChoice
                    usable: page.live
                    options: [{ value: "0", name: "0°", art: r0 }, { value: "1", name: "90°", art: r1 }, { value: "2", name: "180°", art: r2 }, { value: "3", name: "270°", art: r3 }]
                    value: page.mode ? String(page.mode.transform % 4) : ""
                    onChosen: value => page.change({ transform: (page.mode.transform & 4) + Number(value) })
                    Component { id: r0; TurnedSketch {} }
                    Component { id: r1; TurnedSketch { angle: 90 } }
                    Component { id: r2; TurnedSketch { angle: 180 } }
                    Component { id: r3; TurnedSketch { angle: 270 } }
                    SettingFound { view: page.view; name: "Rotation" }
                }
            }
            Item { width: 1; height: Theme.settingsGap }
        }
        SettingSection {
            title: "Night light"
            icon: Icons.nightLight
            visible: NightLight.available
            SettingRows {
                SettingPick {
                    view: page.view
                    text: "Schedule"
                    key: "Night light"
                    usable: NightLight.available
                    options: ["Off", "At night", "Always"]
                    current: ({ off: "Off", night: "At night", always: "Always" })[NightLight.mode] ?? ""
                    onDecided: name => NightLight.setMode(({ "Off": "off", "At night": "night", "Always": "always" })[name])
                }
                SettingAppear {
                    shown: NightLight.mode !== "off"
                    SettingLevel {   // the fuller, the warmer: 6000 K down to 2500 K. The screen follows it, also by day
                        property real dragged: -1
                        function kelvin(at) { return Math.round((6000 - at * 3500) / 50) * 50; }
                        view: page.view
                        text: "Colour temperature"
                        low: "Cooler"
                        high: "Warmer"
                        usable: NightLight.available
                        level_: dragged >= 0 ? dragged : (6000 - NightLight.temperature) / 3500
                        onMoved: at => {
                            dragged = at;
                            NightLight.shown = kelvin(at);
                        }
                        onSettled: at => {
                            NightLight.setTemperature(kelvin(at));
                            NightLight.shown = 0;
                            dragged = -1;
                        }
                        Component.onDestruction: NightLight.shown = 0
                    }
                }
            }
            CardNote { x: 0; text: NightLight.error === "external" ? "Close the app controlling screen colours to use Night light." : "" }
        }
    }
}
