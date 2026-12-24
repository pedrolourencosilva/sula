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
        title: "Popup position"
        PictureChoice {
            width: parent.width
            pictureHeight: Theme.settingsChoice
            options: [{ value: "left", name: "Left", art: atLeft }, { value: "center", name: "Centre", art: atCentre }, { value: "right", name: "Right", art: atRight }]
            value: Notices.popupPosition
            onChosen: value => Notices.setPopupPosition(value)
            Component { id: atLeft; ScreenSketch { at: 0 } }
            Component { id: atCentre; ScreenSketch { at: 0.5 } }
            Component { id: atRight; ScreenSketch { at: 1 } }
            SettingFound { view: page.view; name: "Popup position" }
        }
    }
    SettingSection {
        title: "Popups"
        SettingRows {
            SettingChoice {
                view: page.view
                text: "Show popups on"
                visible: Quickshell.screens.length > 1
                icon: Icons.computer
                options: ["Active display"].concat(page.screens.map(s => s.label))
                value: page.screens.find(s => s.name === Notices.popupScreen)?.label ?? "Active display"
                onDecided: label => Notices.setPopupScreen(page.screens.find(s => s.label === label)?.name ?? "")
            }
            SettingChoice {
                view: page.view
                text: "Hide popups after"
                icon: Icons.clock
                options: ["3 s", "5 s", "10 s"]
                value: Notices.popupDuration + " s"
                onDecided: name => Notices.setPopupDuration(parseInt(name))
            }
            SettingToggle {
                view: page.view
                text: "Hide notification content"
                note: "Show only the app name in popups."
                icon: Icons.eyeOff
                on: Notices.popupHideText
                onToggled: value => Notices.setPopupHideText(value)
            }
        }
    }
    SettingSection {
        title: "Interruptions"
        SettingRows {
            SettingToggle {
                view: page.view
                text: "Do not disturb"
                note: "Only urgent notifications pop up. The others wait in the list."
                icon: Icons.bellOff
                on: Notices.quiet
                onToggled: value => Notices.setQuiet(value)
            }
            SettingToggle {
                view: page.view
                visible: Notices.sharingAvailable   // hidden where it cannot be told
                text: "Do not disturb while screen sharing"
                note: "Turns on by itself while an app captures the screen."
                icon: Icons.screenShare
                on: Notices.quietWhileSharing
                onToggled: value => Notices.setQuietWhileSharing(value)
            }
            SettingLine {
                id: byApp
                view: page.view
                text: "App notifications"
                icon: Icons.apps
                unfolds: true
                readonly property bool out: view.unfolded === key
                onChosen: { Cove.tap(); view.unfolded = out ? "" : key; }
                below: SettingUnfold {
                    view: page.view
                    out: byApp.out
                    x: byApp.indent
                    width: byApp.width - x
                    content: Column {
                        CardNote {
                            text: Notices.notificationApps.length === 0 ? "Apps appear here once they send a notification." : ""
                            topPadding: 8
                        }
                        CardList {
                            Repeater {
                                model: Notices.notificationApps
                                SettingToggle {
                                    required property var modelData
                                    view: page.view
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
                text: "Update notifications"
                note: "Tell you when there is a new version of Sula."
                icon: Icons.update
                on: Updates.enabled
                onToggled: value => Updates.setEnabled(value)
            }
        }
    }
}
