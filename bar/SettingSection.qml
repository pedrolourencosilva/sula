import QtQuick
import qs.common

// What belongs together on a page, under its title. The space between sections is what tells them
// apart; everything in one starts `settingsMargin` below what is above it.
Column {
    id: section
    property string title: ""
    property string note: ""
    default property alias content: body.data

    width: parent?.width ?? 0
    spacing: Theme.settingsMargin

    Column {
        visible: section.title !== ""
        spacing: 2
        Label { text: section.title; font.pixelSize: Theme.largeFontSize; font.weight: Theme.strongWeight }
        Label { visible: text !== ""; text: section.note; color: Theme.dimmed }
    }
    Column {
        id: body
        width: parent.width
        spacing: Theme.settingsMargin
    }
}
