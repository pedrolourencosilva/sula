import QtQuick
import qs.common

// Keep the section heading closer to its controls than to the page title.
Column {
    id: section
    property string title: ""
    property string note: ""
    property string icon: ""   // in the margin of the page, so that the title starts where the lines do
    default property alias content: body.data

    width: parent?.width ?? 0
    spacing: body.children[0] instanceof SettingRows ? Theme.settingsMargin : Theme.settingsLinePad

    Column {
        visible: section.title !== ""
        width: parent.width
        Label {
            text: section.title
            font.pixelSize: Theme.largeFontSize
            font.weight: Theme.strongWeight
            Icon {
                x: -width - Theme.settingsLinePad
                anchors.verticalCenter: parent.verticalCenter
                path: section.icon
                color: Theme.dimmed
            }
        }
        SettingNote { gap: 2; text: section.note }
    }
    Column {
        id: body
        width: parent.width
        spacing: Theme.settingsMargin
    }
}
