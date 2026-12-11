import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common

// The notifications kept, one line per app. Several of the same app unfold on request.
ColumnLayout {
    id: list
    property string unfolded: ""   // the app whose notifications show
    signal chosen()

    spacing: 0

    Repeater {
        id: repeater
        model: ScriptModel { values: [...new Set(Notices.all.map(n => n.key))] }   // keeps the rows that stay

        ColumnLayout {
            id: app
            required property string modelData
            required property int index
            readonly property var mine: Notices.all.filter(n => n.key === modelData)

            // Those still moving above carry this one along.
            readonly property var previous: index > 0 ? repeater.itemAt(index - 1) : null
            readonly property real shift: previous ? previous.shift + previous.unfoldOffset : 0
            readonly property real unfoldOffset: lines.offset
            transform: Translate { y: app.shift }

            Layout.fillWidth: true
            spacing: 0

            MenuRow {
                visible: app.mine.length > 1
                text: app.mine[0]?.app ?? ""
                status: app.mine.length
                arrow: true
                turned: lines.open
                onChosen: list.unfolded = lines.open ? "" : app.modelData
            }
            Unfold {
                id: lines
                open: app.mine.length === 1 || list.unfolded === app.modelData
                contentHeight: column.implicitHeight

                ColumnLayout {
                    id: column
                    x: 8 + (app.mine.length > 1 ? 12 : 0)
                    width: parent.width - x - 8
                    spacing: 0
                    Repeater {
                        model: ScriptModel { values: app.mine }
                        Line {}
                    }
                }
            }
        }
    }

    component Line: Item {
        id: line
        required property var modelData
        readonly property bool today: modelData.time.toDateString() === new Date().toDateString()

        Layout.fillWidth: true
        implicitHeight: body.visible ? 42 : Theme.menuRowHeight

        HoverHandler { id: hover; margin: 8 }
        Rectangle {
            anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
            radius: 7
            color: Theme.highlight
            opacity: glow.value
            Spring { id: glow; target: hover.hovered ? 1 : 0 }
        }
        MouseArea {
            anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
            acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
            onClicked: e => {
                if (e.button !== Qt.LeftButton) { line.modelData.dismiss(); return; }
                line.modelData.open();
                list.chosen();
            }
        }
        ColumnLayout {
            anchors { fill: parent; rightMargin: 2; topMargin: 4; bottomMargin: 4 }
            spacing: 0
            RowLayout {
                spacing: 10
                Label {
                    Layout.fillWidth: true
                    text: line.modelData.title
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
                Label {
                    text: line.today ? Qt.formatTime(line.modelData.time, "HH:mm") : Qt.formatDate(line.modelData.time, "dd/MM")
                    color: Theme.dimmed
                }
            }
            Label {
                id: body
                Layout.fillWidth: true
                visible: text !== ""
                text: line.modelData.body.replace(/\s+/g, " ")
                color: Theme.dimmed
                elide: Text.ElideRight
                maximumLineCount: 1
            }
        }
    }
}
