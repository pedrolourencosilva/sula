import QtQuick
import Quickshell
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.common

// The tray. Hovering opens the menu; left click opens the app.
Row {
    id: tray
    spacing: 10
    visible: SystemTray.items.values.length > 0

    property Item openIcon: null        // the icon whose menu is open

    Repeater {
        model: SystemTray.items

        Item {
            id: icon
            required property var modelData
            width: 16
            height: Theme.barHeight

            IconImage {
                anchors.centerIn: parent
                implicitSize: 16
                source: icon.modelData.icon
            }
            MouseArea {
                anchors { fill: parent; leftMargin: -5; rightMargin: -5 }
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onEntered: {
                    closeTimer.stop();
                    if (icon.modelData.hasMenu) tray.openIcon = icon;
                }
                onExited: closeTimer.restart()
                onClicked: e => {
                    const i = icon.modelData;
                    if (e.button === Qt.MiddleButton) i.secondaryActivate();
                    else if (e.button === Qt.LeftButton && !i.onlyMenu) { i.activate(); tray.openIcon = null; }
                    else tray.openIcon = tray.openIcon === icon ? null : icon;
                }
            }
        }
    }

    // Gives the pointer time to travel from the icon to the menu.
    Timer { id: closeTimer; interval: 250; onTriggered: if (!menu.hovered) tray.openIcon = null }

    TrayMenu {
        id: menu
        anchorIcon: tray.openIcon
        onHoveredChanged: hovered ? closeTimer.stop() : closeTimer.restart()
        onChosen: tray.openIcon = null
    }
}
