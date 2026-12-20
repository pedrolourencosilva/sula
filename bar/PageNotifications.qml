import QtQuick
import Quickshell
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    // The connected screens by a name to show; two of the same model are told apart by their port.
    readonly property var screens: {
        const all = Quickshell.screens.map(s => ({ name: s.name, label: s.name.startsWith("eDP") ? "Laptop" : s.model }));
        return all.map(s => all.filter(o => o.label === s.label).length > 1 ? { name: s.name, label: s.label + " " + s.name } : s);
    }
    // Whether sharing can be told apart is only known while something listens.
    property var release: null
    Component.onCompleted: release = ScreenSharing.acquire()
    Component.onDestruction: if (release) release()

    SettingSection {
        title: "Where they come out"
        PictureChoice {
            width: parent.width
            pictureHeight: Theme.settingsChoice
            options: [{ value: "left", name: "Left", art: atLeft }, { value: "center", name: "Centre", art: atCentre }, { value: "right", name: "Right", art: atRight }]
            value: Notices.popupPosition
            onChosen: value => Notices.setPopupPosition(value)
            Component { id: atLeft; ScreenSketch { at: 0 } }
            Component { id: atCentre; ScreenSketch { at: 0.5 } }
            Component { id: atRight; ScreenSketch { at: 1 } }
            SettingFound { view: page.view; name: "Where they come out" }
        }
    }
    SettingSection {
        title: "Showing"
        SettingRows {
            SettingChoice {
                view: page.view
                text: "On"
                visible: Quickshell.screens.length > 1
                icon: Icons.computer
                options: ["The screen in use"].concat(page.screens.map(s => s.label))
                value: page.screens.find(s => s.name === Notices.popupScreen)?.label ?? "The screen in use"
                onPicked: label => Notices.setPopupScreen(page.screens.find(s => s.label === label)?.name ?? "")
            }
            SettingChoice {
                view: page.view
                text: "Stay for"
                icon: Icons.coffee
                options: ["3 s", "5 s", "10 s"]
                value: Notices.popupDuration + " s"
                onPicked: name => Notices.setPopupDuration(parseInt(name))
            }
            SettingToggle {
                view: page.view
                text: "Hide the text"
                note: "Only the app's name shows"
                icon: Icons.eyeOff
                on: Notices.popupHideText
                onToggled: value => Notices.setPopupHideText(value)
            }
        }
    }
    SettingSection {
        title: "Quiet"
        SettingRows {
            SettingToggle {
                view: page.view
                text: "Do not disturb"
                note: "Only critical ones show"
                icon: Icons.bellOff
                on: Notices.quiet
                onToggled: value => Notices.setQuiet(value)
            }
            SettingToggle {
                view: page.view
                visible: Notices.sharingAvailable   // hidden where it cannot be told
                text: "While sharing the screen"
                note: "Keeps them to the bell"
                icon: Icons.computer
                on: Notices.quietWhileSharing
                onToggled: value => Notices.setQuietWhileSharing(value)
            }
            SettingLine {
                id: byApp
                view: page.view
                text: "By app"
                icon: Icons.apps
                unfolds: true
                readonly property bool out: view.unfolded === key
                onChosen: { Cove.tap(); view.unfolded = out ? "" : key; }
                below: SettingUnfold {
                    view: page.view
                    out: byApp.out
                    x: byApp.inset + byApp.indent - 10
                    width: byApp.width - x
                    content: SettingCard {
                        CardNote {
                            text: Notices.notificationApps.length === 0 ? "The apps that send one are listed here." : ""
                            topPadding: 8
                        }
                        CardList {
                            Repeater {
                                model: Notices.notificationApps
                                SettingToggle {
                                    required property var modelData
                                    view: page.view
                                    inset: 10
                                    text: modelData.name
                                    key: "app " + modelData.id
                                    icon: Icons.bell
                                    on: !modelData.silenced
                                    onToggled: value => Notices.setAppSilenced(modelData.id, !value)
                                }
                            }
                        }
                    }
                }
            }
        }
    }
    SettingSection {
        title: "Sula"
        SettingRows {
            SettingToggle {
                view: page.view
                text: "Update notices"
                note: "Says when there is a new Sula"
                icon: Icons.bolt
                on: Updates.enabled
                onToggled: value => Updates.setEnabled(value)
            }
        }
    }
}
