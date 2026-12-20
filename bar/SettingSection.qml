import QtQuick
import qs.common

// Keep the section heading closer to its controls than to the page title.
Column {
    id: section
    property string title: ""
    property string note: ""
    default property alias content: body.data

    width: parent?.width ?? 0
    spacing: Theme.settingsMargin

    Column {
        visible: section.title !== ""
        width: parent.width
        spacing: 2
        Label { text: section.title; font.weight: Theme.strongWeight }
        Label { visible: text !== ""; width: parent.width; text: section.note; color: Theme.dimmed; wrapMode: Text.Wrap }
    }
    Column {
        id: body
        width: parent.width
        spacing: Theme.settingsMargin
    }
}
