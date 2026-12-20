import QtQuick
import qs.common

// Keep the section heading closer to its controls than to the page title.
Column {
    id: section
    property string title: ""
    property string note: ""
    default property alias content: body.data

    width: parent?.width ?? 0
    spacing: Theme.settingsInset

    Column {
        visible: section.title !== ""
        spacing: 2
        Label { text: section.title; font.weight: Theme.strongWeight }
        Label { visible: text !== ""; text: section.note; color: Theme.dimmed }
    }
    Column {
        id: body
        width: parent.width
        spacing: Theme.settingsMargin
    }
}
