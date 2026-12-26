import QtQuick
import Quickshell
import qs.common
import qs.services
import qs.common.state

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
        title: "Interruptions"
        icon: Icons.bellOff
        SettingRows {
            SettingToggle {
                view: page.view
                text: "Do not disturb"
                note: "Only urgent notifications pop up."
                on: Notices.quiet
                onToggled: value => Notices.setQuiet(value)
            }
            SettingToggle {
                view: page.view
                visible: Notices.sharingAvailable   // hidden where it cannot be told
                text: "Do not disturb while screen sharing"
                on: Notices.quietWhileSharing
                onToggled: value => Notices.setQuietWhileSharing(value)
            }
            SettingLine {
                id: byApp
                view: page.view
                text: "App notifications"
                unfolds: true
                readonly property bool out: view.unfolded === key
                onChosen: { Cove.tap(); view.unfolded = out ? "" : key; }
                below: SettingUnfold {
                    view: page.view
                    pad: 0
                    out: byApp.out
                    x: byApp.nest
                    width: byApp.width - x
                    content: Column {
                        CardNote {
                            text: Notices.notificationApps.length === 0 ? "Apps appear here after they send a notification." : ""
                        }
                        CardList {
                            Repeater {
                                model: Notices.notificationApps
                                SettingToggle {
                                    required property var modelData
                                    view: page.view
                                    text: modelData.name
                                    key: "app " + modelData.id
                                    app: true
                                    readonly property string name: modelData.id.replace(/^(desktop|name):/, "")
                                    image: Launch.iconOf(AppNames.entryOf(name)?.icon || name)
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
        title: "Popups"
        icon: Icons.bubble
        SettingRows {
            SettingChoice {
                view: page.view
                text: "Show popups on"
                visible: Quickshell.screens.length > 1
                options: ["Active display"].concat(page.screens.map(s => s.label))
                value: page.screens.find(s => s.name === Notices.popupScreen)?.label ?? "Active display"
                onDecided: label => Notices.setPopupScreen(page.screens.find(s => s.label === label)?.name ?? "")
            }
            SettingChoice {
                view: page.view
                text: "Hide popups after"
                options: ["3 s", "5 s", "10 s"]
                value: Notices.popupDuration + " s"
                onDecided: name => Notices.setPopupDuration(parseInt(name))
            }
            SettingToggle {
                view: page.view
                text: "Hide notification previews"
                on: Notices.popupHideText
                onToggled: value => Notices.setPopupHideText(value)
            }
        }
    }
    SettingSection {
        title: "Popup position"
        icon: Icons.place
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
        title: "Sula"
        icon: Icons.update
        SettingRows {
            SettingToggle {
                view: page.view
                text: "Update notifications"
                on: Updates.enabled
                onToggled: value => Updates.setEnabled(value)
            }
        }
    }
}
