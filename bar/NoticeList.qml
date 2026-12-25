import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common

// The notifications kept, one line per app. Several of the same app unfold on request.
ColumnLayout {
    id: list
    property var asked: null       // the one whose menu is open
    property string unfolded: ""   // the app whose notifications show
    signal chosen()
    signal rightClicked(var notice, real x, real y, var clear)   // from here; `clear` puts away what was clicked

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
                    more: true
                    active: !lines.open && app.mine.length > 1 && list.asked === app.mine[0]
                    onChosen: list.unfolded = lines.open ? "" : app.modelData
                    onRightClicked: (x, y) => {
                        const p = mapToItem(list, x, y);
                        list.rightClicked(app.mine[0], p.x, p.y, () => app?.mine.forEach(n => n.dismiss()));
                    }
                }
                Badge {
                    anchors { verticalCenter: parent.verticalCenter; alignWhenCentered: false }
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
        readonly property bool asked: list.asked === modelData
        property bool settled: true   // what is below has closed the gap
        required property var modelData
        readonly property bool today: modelData.time.toDateString() === new Date().toDateString()

        Layout.fillWidth: true
        implicitHeight: (body.visible ? 42 : Theme.menuRowHeight) * Math.max(0, size.value)

        // For the arrows (MenuKeys)
        property bool picked: false
        readonly property bool takesKeys: !closing
        readonly property bool more: true
        function press() {
            Cove.tap();
            list.chosen();   // first: opening takes the line away
            modelData.open();
        }
        function offer(x = dots.mapToItem(line, dots.width / 2, 0).x, y = height) {
            const p = mapToItem(list, x, y);
            list.rightClicked(modelData, p.x, p.y, () => line && swipe.throwOut());
        }

        // Thrown out, the others close the gap, and only then it goes.
        property bool closing: false
        Spring { id: size; moves: true; target: line.closing ? 0 : 1 }
        readonly property bool done: closing && size.value < 0.005 && settled
        onDoneChanged: if (done) Qt.callLater(modelData.dismiss)

        HoverHandler { id: hover; margin: 8; readonly property bool inside: hovered && point.position.y >= 0 && point.position.y < line.height }   // as MenuRow
        Item {
            anchors.fill: parent
            transform: Translate { x: swipe.offset }
            opacity: swipe.fade
            Rectangle {
                anchors { fill: parent; leftMargin: line.alone ? -8 : Theme.menuIndent - 8; rightMargin: -8 }
                radius: 7
                color: Theme.highlight
                opacity: glow.value
                QuickSpring { id: glow; target: hover.inside && !Menus.keyed || line.picked || line.asked ? 1 : 0; onTargetChanged: quick = Menus.keyed }
            }
            MouseArea {
                anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: e => {
                    if (e.button === Qt.LeftButton) line.press();
                    else if (e.button === Qt.MiddleButton) swipe.throwOut();
                    else line.offer(e.x - 8, e.y);
                }
            }
            Loader {
                y: words.y + title.parent.y + title.y + (title.height - Theme.iconSize) / 2   // the middle of the title
                active: line.alone
                sourceComponent: Badge { notice: line.modelData }
            }
            ColumnLayout {
                id: words
                anchors { fill: parent; leftMargin: Theme.menuIndent; rightMargin: 2; topMargin: 4; bottomMargin: 4 }
                spacing: 0
                RowLayout {
                    spacing: 10
                    Label {
                        id: title
                        Layout.fillWidth: true
                        text: line.modelData.title
                        elide: Text.ElideRight
                        maximumLineCount: 1
                    }
                    Item {   // the time, or "more" and the cross under the pointer
                        implicitWidth: Math.max(time.implicitWidth, 2 * Theme.iconSize + 13)
                        implicitHeight: time.implicitHeight
                        Label {
                            id: time
                            anchors.right: parent.right
                            opacity: 1 - dots.opacity
                            text: line.today ? Qt.formatTime(line.modelData.time, "HH:mm") : Qt.formatDate(line.modelData.time, "dd/MM")
                            color: BarTone.lit(glow.value)
                        }
                        MoreButton {
                            id: dots
                            anchors { right: parent.right; rightMargin: aside.value * (Theme.iconSize + 8); verticalCenter: parent.verticalCenter }
                            Spring { id: aside; moves: true; target: line.picked && !cross.shown ? 0 : 1 }   // with the keys there is no cross
                            shown: (hover.inside && !Menus.keyed || line.picked || line.asked) && !swipe.out
                            onClicked: line.offer()
                        }
                        CloseButton {
                            id: cross
                            anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
                            shown: hover.inside && !swipe.out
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
