import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common

// The window of a tooltip (Tip) of something in a layer: the bar, its menus, the screenshot editor.
PanelWindow {
    id: plane
    property var tip: Tips.shown   // the one that is made: it keeps it
    Component.onCompleted: tip = plane.tip
    readonly property point at: tip.placeOf(implicitWidth, implicitHeight)
    screen: tip.host.screen
    color: "transparent"
    anchors { top: true; left: true }
    margins { left: at.x; top: at.y }
    implicitWidth: face.implicitWidth
    implicitHeight: face.implicitHeight
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.layer: WlrLayer.Overlay   // over the menu it is of, wherever that one is
    WlrLayershell.namespace: "sula-menu"    // to share its blur rule, and no motion of Hyprland's
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region {}   // the pointer goes through: over it, it is still over what is under it
    TipFace { id: face; tip: plane.tip; anchors.fill: parent; on: plane.at }
}
