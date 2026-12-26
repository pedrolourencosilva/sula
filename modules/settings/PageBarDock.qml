import QtQuick
import qs.common
import qs.common.options
import qs.pieces
import qs.services
import qs.common.state

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    // The detached and floating styles on the same small screen as the notification position sketches (ScreenSketch: 84 × 50,
    // bar 6, the menu 48 wide from x 18): the bar is a plate with a gap around it, or only its items, and the menu stands apart.
    component BarStyleSample: Item {
        id: sample
        property bool plate: true
        Rectangle {
            anchors.centerIn: parent
            width: 84; height: 50; radius: 6
            color: Theme.settingsTileColor
            Turned {
                id: drawn
                readonly property bool upright: Place.upright
                Rectangle {
                    visible: sample.plate
                    x: 4; y: 3; width: parent.width - 8; height: 6; radius: 3
                    color: Qt.alpha(Theme.text, 0.35)
                }
                Row {
                    x: parent.width - width - 9; y: 4.5
                    spacing: 3
                    Repeater {
                        model: 3
                        Rectangle { width: 3; height: 3; radius: 1.5; color: Qt.alpha(Theme.text, sample.plate ? 0.6 : 0.35) }
                    }
                }
                Rectangle { x: drawn.upright ? 10 : 18; y: 13; width: drawn.upright ? 30 : 48; height: drawn.upright ? 35 : 26; radius: 5; color: Theme.text }
            }
        }
    }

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
        SideChoice {
            width: parent.width
            shows: "bar"
            value: Options.barSide
            onChosen: side => Options.setSides(side, Options.dockSide === side ? Options.barSide : Options.dockSide)
            SettingFound { view: page.view; name: "Bar position" }
        }
    }
    SettingSection {
        title: "Bar style"
        icon: Icons.barMenu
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
                    SideChoice {
                        width: parent.width
                        shows: "dock"
                        value: Options.dockSide
                        onChosen: side => Options.setSides(Options.barSide === side ? Options.dockSide : Options.barSide, side)
                        SettingFound { view: page.view; name: "Dock position" }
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
