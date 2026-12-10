import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common

// The glass strip. The blur comes from a Hyprland layer rule (see README).
PanelWindow {
    id: bar
    required property var modelData
    screen: modelData
    readonly property var monitor: Hyprland.monitorFor(screen)

    anchors { top: true; left: true; right: true }
    implicitHeight: Theme.barHeight
    color: Theme.background
    WlrLayershell.namespace: "kyma-bar"

    Rectangle {
        anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
        height: 1
        color: Theme.hairline
    }

    RowLayout {   // left
        anchors { left: parent.left; leftMargin: 14; top: parent.top; bottom: parent.bottom }
        spacing: 0

        Workspaces { monitor: bar.monitor }
        AppName {
            monitor: bar.monitor
            Layout.leftMargin: 16
            Layout.rightMargin: -2
            Layout.maximumWidth: 320
        }
        SystemStats { Layout.leftMargin: 8 }
    }

    RowLayout {   // right
        anchors { right: parent.right; rightMargin: 8; top: parent.top; bottom: parent.bottom }
        spacing: 0

        Media { Layout.rightMargin: 6 }
        Tray { Layout.leftMargin: 8; Layout.rightMargin: 8 }
        Status {}
        Clock { Layout.leftMargin: 4 }
    }
}
