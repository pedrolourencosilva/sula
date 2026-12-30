import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.pieces
import qs.services

// One prompt on every remaining screen. All of them share the same deadline.
PanelWindow {
    id: prompt
    required property var modelData
    required property real progress
    screen: modelData
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "sula-menu"
    color: "transparent"
    implicitWidth: Math.max(Theme.authWidth, title.implicitWidth + 2 * Theme.settingsMargin)
    implicitHeight: body.implicitHeight + 2 * Theme.settingsMargin

    PopupGlass {
        anchors.fill: parent
        opacity: prompt.progress
        enabled: Displays.confirming
        Column {
            id: body
            anchors.centerIn: parent
            width: parent.width - 2 * Theme.settingsMargin
            spacing: Theme.settingsTileGap
            Label {
                id: title
                text: "Keep these display settings?"
                font.pixelSize: Theme.largeFontSize
                font.weight: Theme.strongWeight
            }
            Label { text: "Reverting in " + Displays.secondsLeft + " s"; color: Theme.dimmed }
            Row {
                spacing: Theme.settingsTileGap
                Action { text: "Revert"; onChosen: Displays.revert() }
                Action { text: "Keep changes"; primary: true; onChosen: Displays.keep() }
            }
        }
    }

    component Action: Item {
        id: action
        required property string text
        property bool primary: false
        signal chosen()
        width: (body.width - Theme.settingsTileGap) / 2
        height: Theme.settingsAction
        Rectangle {
            anchors.fill: parent
            radius: Theme.menuRadius
            color: action.primary ? Theme.text : Theme.highlight
            scale: press.factor
            opacity: press.shade
            PressSpring { id: press; held: hit.pressed; contentSize: action.width }
            Label {
                anchors.centerIn: parent
                text: action.text
                font.weight: Theme.strongWeight
                color: action.primary ? Theme.inverse : Theme.text
            }
        }
        MouseArea { id: hit; anchors.fill: parent; onClicked: { Cove.tap(); action.chosen(); } }
    }
}
