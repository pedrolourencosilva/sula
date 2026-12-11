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
    // Taller than the bar looks. At a scale like 1.8, Hyprland sometimes forgets to draw the
    // last row of pixels of a window: that showed as a line where a menu meets the bar.
    implicitHeight: Theme.barHeight + 8
    exclusiveZone: Theme.barHeight
    color: "transparent"
    mask: Region { item: strip }
    WlrLayershell.namespace: "kyma-bar"

    Component.onCompleted: {
        Menus.bars = [...Menus.bars, bar];
        ChargeLimit.refresh();   // applies what was chosen
    }
    Component.onDestruction: Menus.bars = Menus.bars.filter(b => b !== bar)

    MenuHost { id: menuHost; window: bar }
    IdleInhibitor { window: bar; enabled: Awake.on }

    Rectangle {
        id: strip
        anchors { top: parent.top; left: parent.left; right: parent.right }
        height: Theme.barHeight
        color: Theme.background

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
            Tray { id: tray; menus: menuHost; Layout.leftMargin: 13 }
            Media { menus: menuHost; Layout.leftMargin: tray.visible ? 3 : 8 }
        }

        Clock { menus: menuHost; anchors.centerIn: parent }

        RowLayout {   // right
            anchors { right: parent.right; rightMargin: 8; top: parent.top; bottom: parent.bottom }
            spacing: 0

            SystemStats { menus: menuHost }
            Status { menus: menuHost }
        }

        // Clicking anywhere else on a bar closes the menu. On release and not on press:
        // closing ends the focus grab, and the item under the pointer would lose its click.
        Item {
            id: cover
            anchors.fill: parent
            PointHandler {
                acceptedButtons: Qt.AllButtons
                property point pressed
                onActiveChanged: {
                    if (active) { pressed = point.pressPosition; return; }
                    if (Menus.host !== menuHost) { Menus.host?.close(); return; }   // on another screen
                    if (!menuHost.open) return;
                    const p = menuHost.openItem.mapFromItem(cover, pressed.x, pressed.y);
                    if (!menuHost.openItem.contains(p)) menuHost.close();
                }
            }
        }
    }
}
