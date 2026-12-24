import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common

// The notifications kept, one line per app. Several of the same app unfold on request.
ColumnLayout {
    id: list
    property string unfolded: ""   // the app whose notifications show
    signal chosen()

    // What is still moving, for what is below to follow.
    readonly property var last: repeater.count > 0 ? repeater.itemAt(repeater.count - 1) : null
    readonly property real offset: last ? last.shift + last.unfoldOffset : 0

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

            Item {
                visible: app.mine.length > 1
                Layout.fillWidth: true
                implicitHeight: Theme.menuRowHeight
                MenuRow {
                    anchors.fill: parent
                    status: app.mine.length
                    arrow: true
                    turned: lines.open
                    onChosen: list.unfolded = lines.open ? "" : app.modelData
                }
                Badge {
                    anchors.verticalCenter: parent.verticalCenter
                    notice: app.mine[0] ?? null
                }
                Label {
                    anchors { left: parent.left; leftMargin: Theme.menuIndent; right: parent.right; rightMargin: 50 }
                    height: parent.height
                    text: app.mine[0]?.app ?? ""
                    elide: Text.ElideRight
                }
            }
            Unfold {
                id: lines
                open: app.mine.length === 1 || list.unfolded === app.modelData
                contentHeight: column.implicitHeight

                ColumnLayout {
                    id: column
                    x: 8
                    width: parent.width - x - 8
                    spacing: 0
                    Repeater {
                        model: ScriptModel { values: app.mine }
                        Line {
                            alone: app.mine.length === 1
                            settled: lines.offset < 0.5
                        }
                    }
                }
            }
        }
    }

    // The icon of the app.
    component Badge: Loader {
        id: badge
        property var notice: null
        readonly property string picture: notice?.icon ?? ""   // inside the Loader, these names are its own
        readonly property bool critical: notice?.critical ?? false
        width: Theme.iconSize
        height: Theme.iconSize
        sourceComponent: badge.critical ? symbol : badge.notice?.own ? mark : badge.picture === "" ? symbol : own
        Component { id: mark; Icon { path: Icons.sula } }
        Component { id: own; MonoIcon { size: Theme.iconSize; source: badge.picture } }
        Component {
            id: symbol
            Icon {
                path: badge.critical ? Icons.warning : Icons.bell
                color: badge.critical ? Theme.alert : Theme.text
            }
        }
    }

    component Line: Item {
        id: line
        property bool alone: false   // the only one of its app
        property bool settled: true   // what is below has closed the gap
        required property var modelData
        readonly property bool today: modelData.time.toDateString() === new Date().toDateString()

        Layout.fillWidth: true
        implicitHeight: (body.visible ? 42 : Theme.menuRowHeight) * Math.max(0, size.value)

        // Thrown out, the others close the gap, and only then it goes.
        property bool closing: false
        Spring { id: size; moves: true; target: line.closing ? 0 : 1 }
        readonly property bool done: closing && size.value < 0.005 && settled
        onDoneChanged: if (done) Qt.callLater(modelData.dismiss)

        HoverHandler { id: hover; margin: 8 }
        Item {
            anchors.fill: parent
            transform: Translate { x: swipe.offset }
            opacity: swipe.fade
            Rectangle {
                anchors { fill: parent; leftMargin: line.alone ? -8 : Theme.menuIndent - 8; rightMargin: -8 }
                radius: 7
                color: Theme.highlight
                opacity: glow.value
                Spring { id: glow; target: hover.hovered ? 1 : 0 }
            }
            MouseArea {
                anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: e => {
                    if (e.button !== Qt.LeftButton) { swipe.throwOut(); return; }
                    Cove.tap();
                    list.chosen();   // first: opening takes the line away
                    line.modelData.open();
                }
            }
            Loader {
                y: 6
                active: line.alone
                sourceComponent: Badge { notice: line.modelData }
            }
            ColumnLayout {
                anchors { fill: parent; leftMargin: Theme.menuIndent; rightMargin: 7; topMargin: 4; bottomMargin: 4 }
                spacing: 0
                RowLayout {
                    spacing: 10
                    Label {
                        Layout.fillWidth: true
                        text: line.modelData.title
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }
                    Item {   // the time, or the cross under the pointer
                        implicitWidth: Math.max(time.implicitWidth, Theme.iconSize)
                        implicitHeight: time.implicitHeight
                        Label {
                            id: time
                            anchors.right: parent.right
                            opacity: 1 - cross.opacity
                            text: line.today ? Qt.formatTime(line.modelData.time, "HH:mm") : Qt.formatDate(line.modelData.time, "dd/MM")
                            color: BarTone.lit(glow.value)
                        }
                        CloseButton {
                            id: cross
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            shown: hover.hovered && !swipe.out
                            onClicked: swipe.throwOut()
                        }
                    }
                }
                Label {
                    id: body
                    Layout.fillWidth: true
                    visible: text !== ""
                    text: line.modelData.body.replace(/\s+/g, " ")
                    color: BarTone.lit(glow.value)
                    elide: Text.ElideRight
                    maximumLineCount: 1
                }
            }
        }
        Swipe {
            id: swipe
            anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
            onThrown: line.closing = true
        }
    }
}
