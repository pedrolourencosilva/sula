import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    Item {   // the one thing here that opens something of its own: the white of "Done"
        width: parent.width
        height: Theme.settingsAction
        Rectangle {
            anchors.centerIn: parent
            width: caption.width + 56
            height: parent.height
            radius: height / 2
            color: Theme.text
            scale: 1 - (1 - Theme.pressScale) * 0.4 * press.value
            PressSpring { id: press; held: over.pressed }
            MouseArea {
                id: over
                anchors.fill: parent
                hoverEnabled: true
                onContainsMouseChanged: if (containsMouse) Arrange.expect(page.Screen.name); else rest.restart()
                Component.onDestruction: Arrange.unexpect()
                // Edit is made once the page is there, not as the pointer comes: that is just before the click. For a while,
                // then only with the pointer.
                Timer { running: true; interval: 150; onTriggered: { Arrange.expect(page.Screen.name); rest.restart(); } }
                Timer { id: rest; interval: 10000; onTriggered: if (!over.containsMouse) Arrange.unexpect() }
                onPressed: Arrange.aim()
                onReleased: if (!containsMouse) Arrange.unaim()
                onCanceled: Arrange.unaim()
                onClicked: { Cove.tap(); Arrange.ask(page.Screen.name); }
            }
            Row {
                id: caption
                anchors.centerIn: parent
                spacing: 8
                Icon { anchors.verticalCenter: parent.verticalCenter; size: Theme.smallIconSize; path: Icons.tune; color: Theme.inverse }
                Label { anchors.verticalCenter: parent.verticalCenter; text: "Edit desktop"; font.weight: Theme.strongWeight; color: Theme.inverse }
            }
        }
        SettingFound { view: page.view; name: "Edit desktop" }
    }
    SettingSection {
        title: "Bar"
        SideChoice {
            width: parent.width
            shows: "bar"
            value: Options.barSide
            onChosen: side => Options.setSides(side, Options.dockSide === side ? Options.barSide : Options.dockSide)
            SettingFound { view: page.view; name: "Bar position" }
        }
    }
    SettingSection {
        title: "Dock"
        Column {   // with no spacing: it would go all at once at the end
            width: parent.width
            SettingRows {
                SettingToggle {
                    view: page.view
                    text: "Enable Dock"
                    note: "Quick access to pinned and open apps."
                    icon: Icons.apps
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
                            id: alwaysOpen
                            view: page.view
                            text: "Always show the Dock"
                            note: "When off, it hides while a window is over it."
                            icon: Icons.pin
                            on: Options.dockAlwaysOpen
                            onToggled: value => Options.setDockAlwaysOpen(value)
                        }
                        SettingAppear {   // what staying open allows: a part of it, under its name, as what unfolds
                            shown: page.view.support.available("Keep windows clear of the Dock")
                            SettingToggle {
                                x: alwaysOpen.indent
                                width: parent.width - x
                                view: page.view
                                text: "Keep windows clear of the Dock"
                                note: "Tiled and maximised windows end where the Dock begins."
                                icon: Icons.makeRoom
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
