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

    MenuHost { id: menuHost; window: bar }

    // Bottom line, open where a menu joins the bar.
    Rectangle {
        anchors { left: parent.left; bottom: parent.bottom }
        width: menuHost.joinRight > 0 ? menuHost.joinLeft : parent.width
        height: 1
        color: Theme.hairline
    }
    Rectangle {
        visible: menuHost.joinRight > 0
        anchors { left: parent.left; leftMargin: menuHost.joinRight; right: parent.right; bottom: parent.bottom }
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
        Tray { Layout.leftMargin: 18 }
        Media { menus: menuHost; Layout.leftMargin: 8 }
    }

    Clock { menus: menuHost; anchors.centerIn: parent }

    RowLayout {   // right
        anchors { right: parent.right; rightMargin: 8; top: parent.top; bottom: parent.bottom }
        spacing: 0

        SystemStats {}
        Status { menus: menuHost }
    }

    // Pressing anywhere else on the bar closes the menu.
    Item {
        id: cover
        anchors.fill: parent
        PointHandler {
            acceptedButtons: Qt.AllButtons
            onActiveChanged: {
                if (!active || !menuHost.open) return;
                const p = menuHost.openItem.mapFromItem(cover, point.pressPosition.x, point.pressPosition.y);
                if (!menuHost.openItem.contains(p)) menuHost.close();
            }
        }
    }
}
