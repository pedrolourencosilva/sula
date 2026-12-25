import QtQuick
import QtQuick.Layouts
import qs.common
import qs.menus
import qs.pieces
import qs.state

// What a line looks like, for one notification or for all of an app.
Item {
    id: entry
    property var notice: null
    property bool badge: false
    property string title: ""
    property string lead: ""
    property string joint: " · "
    property string said: ""
    property string end: ""
    property bool closes: false    // has a cross
    property bool folds: false     // there is more of it, and an arrow for that
    property bool turned: false
    property bool asked: false
    property bool usable: true
    readonly property bool two: lead !== "" || said !== ""   // lines
    readonly property bool cut: heading.truncated || body.truncated
    signal chosen()
    signal fold()
    signal ran(var action)
    signal thrown()
    signal offered(real x, real y)
    function throwOut() { swipe.throwOut(); }

    implicitHeight: two || turned ? Math.max(42, words.implicitHeight + 8) : Theme.menuRowHeight

    // For the arrows (MenuKeys)
    property bool picked: false
    property Item opener: null
    readonly property bool takesKeys: usable
    readonly property bool pointed: hover.inside && !Menus.keyed || picked
    readonly property bool more: true
    readonly property var inner: buttons.item ? [buttons.item] : []
    function press() { chosen(); }
    function offer() { offered(dots.mapToItem(entry, dots.width / 2, 0).x, dots.mapToItem(entry, 0, dots.height).y + 8); }

    HoverHandler { id: hover; margin: 8; readonly property bool inside: hovered && point.position.y >= 0 && point.position.y < entry.height }   // as MenuRow
    Item {
        anchors.fill: parent
        transform: Translate { x: swipe.offset }
        opacity: swipe.fade
        Rectangle {
            anchors { fill: parent; leftMargin: entry.badge ? -8 : Theme.menuIndent - 8; rightMargin: -8 }
            radius: 7
            color: Theme.highlight
            opacity: glow.value
            QuickSpring { id: glow; quick: true; target: entry.pointed || entry.asked ? 1 : 0 }
        }
        MouseArea {
            anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
            enabled: entry.usable
            acceptedButtons: entry.closes ? Qt.LeftButton | Qt.RightButton | Qt.MiddleButton : Qt.LeftButton | Qt.RightButton
            onClicked: e => {
                if (e.button === Qt.LeftButton) entry.press();
                else if (e.button === Qt.MiddleButton) swipe.throwOut();
                else entry.offered(e.x - 8, e.y);
            }
        }
        Badge {
            y: words.y + heading.parent.y + heading.y + (heading.lineTall - Theme.iconSize) / 2   // the middle of the title
            opacity: Math.max(0, Math.min(1, marked.value))
            visible: opacity > 0.01
            notice: entry.notice
            Spring { id: marked; target: entry.badge ? 1 : 0 }
        }
        ColumnLayout {
            id: words
            anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: Theme.menuIndent; rightMargin: 2 }
            anchors.topMargin: entry.two || entry.turned ? 4 : (Theme.menuRowHeight - heading.lineTall) / 2
            spacing: 0
            RowLayout {
                spacing: 10
                Label {
                    id: heading
                    readonly property real lineTall: implicitHeight / Math.max(1, lineCount)
                    Layout.fillWidth: true
                    text: entry.title
                    elide: Text.ElideRight
                    wrapMode: entry.turned ? Text.Wrap : Text.NoWrap
                    maximumLineCount: entry.turned ? 4 : 1
                }
                Item {   // the time or how many, or under the pointer what can be done with it
                    id: tail
                    Layout.alignment: Qt.AlignTop
                    readonly property bool lit: (entry.pointed || entry.asked) && !swipe.out
                    readonly property int step: Theme.iconSize + 3
                    readonly property real reach: 5 + Theme.iconSize + (entry.closes ? step : 0) + (entry.folds ? step : 0)
                    Spring { id: room; moves: true; target: tail.lit ? 1 : 0 }
                    implicitWidth: rest.width + Math.max(0, reach - rest.width) * Math.max(0, room.value)
                    implicitHeight: heading.lineTall
                    Row {
                        id: rest
                        anchors.right: parent.right
                        spacing: 10
                        Label {
                            opacity: 1 - dots.opacity
                            text: entry.end
                            color: BarTone.lit(glow.value)
                        }
                        Label {   // of an app it always shows, as in the other menus
                            visible: entry.folds && !entry.closes
                            text: "›"
                            color: BarTone.lit(glow.value)
                            rotation: turn.value
                        }
                    }
                    Spring { id: turn; moves: true; target: entry.turned ? 90 : 0 }
                    Spring { id: aside; moves: true; target: entry.picked && !cross.shown ? 0 : 1 }   // with the keys there is no cross
                    CloseButton {   // the rest of the text and the buttons of the app (Pedro, 2026-12-25)
                        symbol: Icons.chevronRight
                        anchors { right: dots.left; rightMargin: 3; verticalCenter: parent.verticalCenter }
                        rotation: turn.value
                        shown: entry.folds && entry.closes && tail.lit
                        onClicked: entry.fold()
                    }
                    MoreButton {
                        id: dots
                        anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                        anchors.rightMargin: entry.closes ? aside.value * (Theme.iconSize + 8) : 10 + 5
                        shown: tail.lit
                        onClicked: entry.offer()
                    }
                    CloseButton {
                        id: cross
                        anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
                        shown: entry.closes && hover.inside && !Menus.keyed && !swipe.out
                        onClicked: swipe.throwOut()
                    }
                }
            }
            NoticeWords {
                id: body
                Layout.fillWidth: true
                visible: entry.two
                lead: entry.lead
                joint: entry.joint
                room: words.width
                said: entry.said
                color: BarTone.lit(glow.value)
                wrapMode: entry.turned && entry.closes ? Text.Wrap : Text.NoWrap
                maximumLineCount: entry.turned && entry.closes ? 40 : 1
            }
            Loader {
                id: buttons
                active: entry.closes && entry.turned && entry.notice.actions.length > 0
                visible: active
                Layout.fillWidth: true
                Layout.topMargin: 6
                Layout.bottomMargin: 4
                sourceComponent: NoticeActions {
                    actions: entry.notice.actions
                    usable: entry.usable
                    onChosen: action => entry.ran(action)
                }
            }
        }
    }
    Swipe {
        id: swipe
        enabled: entry.closes
        anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
        onThrown: entry.thrown()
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
}
