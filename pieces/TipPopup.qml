import QtQuick
import Quickshell
import qs.common

// The window of a tooltip (Tip) of something in a window that floats.
PopupWindow {
    id: popup
    property var tip: Tips.shown   // the one that is made: it keeps it
    Component.onCompleted: tip = popup.tip
    visible: true
    color: "transparent"
    anchor.item: tip.item
    readonly property int inwards: ({ bottom: Edges.Top, left: Edges.Right, right: Edges.Left })[tip.side] ?? Edges.Bottom
    anchor.edges: inwards
    anchor.gravity: inwards
    implicitWidth: face.implicitWidth
    implicitHeight: face.implicitHeight
    mask: Region {}   // the pointer goes through
    TipFace { id: face; tip: popup.tip; anchors.fill: parent }
}
