import QtQuick
import qs.common
import qs.common.options
import qs.services
import qs.common.state

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    BarDockScene { width: parent.width; rasterDensity: page.view.density }
    PillButton {   // the one thing here that opens something of its own: the white of "Done"
        id: edit
        text: "Edit bar & widgets"
        icon: Icons.tune
        onChosen: { Cove.tap(); Arrange.ask(page.Screen.name); }
        Connections {
            target: edit.pointer
            function onContainsMouseChanged() { if (edit.pointer.containsMouse) Arrange.expect(page.Screen.name); else rest.restart(); }
            function onPressed() { Arrange.aim(); }
            function onReleased() { if (!edit.pointer.containsMouse) Arrange.unaim(); }
            function onCanceled() { Arrange.unaim(); }
        }
        Component.onDestruction: Arrange.unexpect()
        // Edit is made once the page is there, not as the pointer comes: that is just before the click. For a while,
        // then only with the pointer.
        Timer { running: true; interval: 150; onTriggered: { Arrange.expect(page.Screen.name); rest.restart(); } }
        Timer { id: rest; interval: 10000; onTriggered: if (!edit.pointer.containsMouse) Arrange.unexpect() }
        SettingFound { view: page.view; name: "Edit bar & widgets" }
    }
    SettingSection {
        title: "Bar"
        icon: Icons.barTop
        SettingRows {
            SettingSide {
                view: page.view
                key: "Bar position"
                current: Options.barSide
                onDecided: side => Options.setSides(side, Options.dockSide === side ? Options.barSide : Options.dockSide)
            }
        }
        PictureChoice {
            width: parent.width
            pictureHeight: Theme.settingsChoice
            options: [
                { value: "connected", name: "Connected", art: connected },
                { value: "detached", name: "Detached", art: detached },
                { value: "floating", name: "Floating", art: floating }
            ]
            value: Options.barStyle
            onChosen: style => Options.set("barStyle", style)
            Component { id: connected; ScreenSketch { shows: "menu" } }
            Component { id: detached; BarStyleSample {} }
            Component { id: floating; BarStyleSample { plate: false } }
            SettingFound { view: page.view; name: "Bar style" }
        }
    }
    SettingSection {
        title: "Dock"
        icon: Icons.apps
        Column {   // with no spacing: it would go all at once at the end
            width: parent.width
            SettingRows {
                SettingToggle {
                    view: page.view
                    text: "Enable Dock"
                    on: Options.dockEnabled
                    onToggled: value => Options.set("dockEnabled", value)
                }
            }
            SettingAppear {
                shown: Options.dockEnabled
                Item { width: 1; height: Theme.settingsMargin }   // inside, so that it grows and shrinks too
                Column {
                    width: parent.width
                    spacing: Theme.settingsMargin
                    SettingRows {
                        SettingSide {
                            view: page.view
                            key: "Dock position"
                            current: Options.dockSide
                            onDecided: side => Options.setSides(Options.barSide === side ? Options.dockSide : Options.barSide, side)
                        }
                    }
                    AppBackground {
                        width: parent.width
                        pictureHeight: Theme.settingsChoice
                        switcher: false
                        value: Options.dockChosen
                        onChosen: value => Options.set("dock", value)
                        SettingFound { view: page.view; name: "Dock background" }
                    }
                    SettingRows {
                        SettingToggle {
                            view: page.view
                            text: "Show Search in the Dock"
                            on: Dock.pinned.includes(Dock.finder)
                            onToggled: value => Dock.pin(Dock.finder, value, true)
                        }
                        SettingToggle {
                            view: page.view
                            text: "Show window previews on hover"
                            on: Options.dockPreviews
                            onToggled: value => Options.set("dockPreviews", value)
                        }
                        SettingToggle {
                            id: alwaysOpen
                            view: page.view
                            text: "Always show the Dock"
                            on: Options.dockAlwaysOpen
                            onToggled: value => Options.setDockAlwaysOpen(value)
                        }
                        SettingAppear {   // what staying open allows: a part of it, under its name, as what unfolds
                            shown: page.view.support.available("Make room for the Dock")
                            SettingToggle {
                                x: alwaysOpen.nest
                                width: parent.width - x
                                view: page.view
                                text: "Make room for the Dock"
                                on: Options.dockMakeRoom
                                onToggled: value => Options.set("dockMakeRoom", value)
                            }
                        }
                    }
                }
            }
        }
    }
    SettingSection {
        title: "Window switcher"
        icon: Icons.copy
        SwitcherPreviewChoice {
            width: parent.width
            pictureHeight: Theme.settingsChoice
            value: Options.switcherPreview
            onChosen: value => Options.set("switcherPreview", value)
            SettingFound { view: page.view; name: "Switcher preview" }
        }
        AppBackground {
            width: parent.width
            pictureHeight: Theme.settingsChoice
            switcher: true
            value: Options.switcherChosen
            onChosen: value => Options.set("switcher", value)
            SettingFound { view: page.view; name: "Switcher background" }
        }
    }
}
