import QtQuick
import qs.common
import qs.pieces
import qs.common.state

// One thing the launcher found (ResultList): an app, a setting, a file. The selected one shows an arrow when it has lines, the
// windows and actions of an app, which come out under it.
Item {
    id: row
    required property int index
    required property var list   // the ResultList it is in
    readonly property var result: Launch.results[index] ?? null
    readonly property bool unfolded: Launch.unfolded === index
    height: Theme.launcherRow + Math.max(0, fold.value)
    clip: fold.value > 0.5

    QuickSpring { id: chosen; atOnce: true; target: Launch.selected === row.index ? 1 : 0 }   // the box is on it
    MenuSpring { id: fold; moves: true; target: row.unfolded ? list.actionsHeight(row.index) : 0 }
    onResultChanged: fold.snap()   // another one, so nothing to fold

    Loader {
        x: 8
        y: (Theme.launcherRow - height) / 2
        width: Theme.launcherIcon
        height: Theme.launcherIcon
        sourceComponent: (row.result?.icon ?? "") !== "" ? appIcon : glyph
        Component { id: appIcon; AppIcon { source: row.result?.icon ?? "" } }
        Component {
            id: glyph
            Item {
                Icon { anchors.centerIn: parent; path: row.result?.glyph ?? ""; color: BarTone.lit(chosen.value) }
            }
        }
    }
    Label {
        id: title
        x: Theme.launcherIndent - list.gap
        readonly property real beside: (toggle.active ? toggle.width + 12 : 0) + (detail.visible ? 12 + Math.min(detail.implicitWidth, row.width * 0.4) : 0)
        width: Math.min(implicitWidth, row.width - x - beside - slide.value)
        height: Theme.launcherRow
        text: row.result?.title ?? ""
        color: row.result?.kind === "none" ? Theme.dimmed : Theme.text
        elide: Text.ElideRight
    }
    QuickSpring {   // the arrow pushes the text beside it, as the selection moves; 8 to its hover box
        id: slide; moves: true; quick: true
        target: 8 + (arrow.visible ? list.arrowWidth + 4 : 0)
    }
    Label {
        id: detail
        visible: text !== ""
        anchors { left: title.right; leftMargin: 12; right: parent.right; rightMargin: slide.value + (toggle.active ? toggle.width + 12 : 0) }
        height: Theme.launcherRow
        horizontalAlignment: Text.AlignRight
        text: row.result?.detail ?? ""
        color: BarTone.lit(chosen.value)
        elide: row.result?.kind === "file" ? Text.ElideMiddle : Text.ElideRight
    }
    Loader {   // a setting that is on or off
        id: toggle
        active: !!row.result?.toggle
        anchors { right: parent.right; rightMargin: 10 }
        y: (Theme.launcherRow - height) / 2
        sourceComponent: Switch { carried: false; on: row.result?.toggle?.on() ?? false }
    }
    Item {   // it has actions: clicked, they come out, as in the clipboard history
        id: arrow
        visible: Launch.selected === row.index && Launch.canUnfold(row.result)
        readonly property bool hovered: list.onArrow && Launch.selected === row.index
        anchors { right: parent.right; rightMargin: 4 }
        width: list.arrowWidth
        height: Theme.launcherRow
        Rectangle {
            anchors.centerIn: parent
            width: 24
            height: 24
            radius: 7
            color: Theme.highlight
            opacity: Math.max(0, Math.min(1, glow.value))
            QuickSpring { id: glow; quick: true; target: arrow.hovered ? 1 : 0 }
        }
        Label {
            anchors.centerIn: parent
            text: "›"
            color: BarTone.lit(glow.value)
            rotation: turn.value
            scale: push.factor
            opacity: push.shade
            MenuSpring { id: turn; moves: true; target: row.unfolded ? 90 : 0 }
            PressSpring { id: push; held: arrow.hovered && list.pressed; contentSize: Theme.smallIconSize }
        }
    }
    Repeater {
        model: opened ? row.result?.lines ?? [] : []
        readonly property bool opened: fold.value > 0.5 || row.unfolded
        Item {
            id: line
            required property var modelData
            required property int index
            // How much of its line is uncovered: it comes in with the room for it, never cut in half.
            readonly property real out: Math.max(0, Math.min(1, (fold.value - list.lineTop) / list.lineHeight - index))
            x: title.x
            y: Theme.launcherRow + list.lineTop + (index - 0.5 * (1 - out)) * list.lineHeight
            width: row.width - x - 8
            height: list.lineHeight
            opacity: out * out
            Label {
                width: parent.width - (where.text === "" ? 0 : where.width + 12)
                height: parent.height
                text: line.modelData.title
                elide: Text.ElideRight
            }
            Label {   // of a window
                id: where
                anchors.right: parent.right
                width: Math.min(implicitWidth, parent.width * 0.4)
                height: parent.height
                text: line.modelData.detail ?? ""
                color: Theme.dimmed
                elide: Text.ElideRight
            }
        }
    }
}
