import QtQuick
import qs.common
import qs.pieces
import qs.services

// Something of sula's own among the notifications, which stays until it is closed (WelcomeCard, UsageCard): a symbol, a title with a
// line under it, and what each one adds. It goes up while a menu needs its place, over a full screen window and while the desktop is edited.
Item {
    id: card
    property bool shown: true
    property bool low: false   // the glass comes from the bottom of the screen
    property string icon: ""
    property string title: ""
    property string note: ""
    default property alias inner: content.data
    signal closed()   // its ×
    signal gone()

    readonly property real seen: Math.max(0, Math.min(1, presence.value))
    readonly property real full: content.implicitHeight + Theme.noticeGap
    height: Math.max(0, presence.grown() * full)
    clip: true

    readonly property real since: Date.now()   // the second click of a double one, on the card before, is not for this one
    property bool arrived: false
    Component.onCompleted: Qt.callLater(() => card.arrived = true)
    Spring { id: presence; target: card.arrived && card.shown ? 1 : 0; onRunningChanged: if (!running && target === 0 && card.arrived) Qt.callLater(card.gone) }

    Column {
        id: content
        x: 16
        y: (card.low ? 0 : card.height - card.full) + Theme.noticeGap / 2   // comes down with the glass
        width: parent.width - 32
        opacity: Math.max(0, Math.min(1, presence.value * 1.6 - 0.6))

        Item {
            width: parent.width
            height: words.height + 8
            Icon { path: card.icon }
            Column {
                id: words
                x: Theme.menuIndent
                width: parent.width - x
                spacing: 2
                Label { width: parent.width - cross.width - 15; text: card.title; font.weight: Theme.strongWeight; elide: Text.ElideRight }
                Label { width: parent.width; text: card.note; color: Theme.dimmed; wrapMode: Text.Wrap }
            }
            CloseButton { id: cross; anchors { right: parent.right; rightMargin: 5 }   // as on what arrives above it
                shown: card.shown; onClicked: { if (Date.now() - card.since > 500) { Cove.tap(); card.closed(); } } }
        }
    }
}
