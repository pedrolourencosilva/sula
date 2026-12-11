import QtQuick
import Quickshell.Services.SystemTray
import Quickshell.Widgets
import qs.common

// The tray. A click opens the menu; a middle click opens the app.
Row {
    id: tray
    required property MenuHost menus

    visible: SystemTray.items.values.length > 0

    property var shown: null   // tray item whose menu was last opened

    Component {
        id: trayMenu
        TrayMenu {
            handle: tray.shown?.menu ?? null
            onChosen: tray.menus.close()
        }
    }

    Repeater {
        model: SystemTray.items

        Item {
            id: icon
            required property var modelData
            width: 26
            height: Theme.barHeight

            Rectangle {
                anchors { fill: parent; topMargin: 4; bottomMargin: 4 }
                radius: 7
                color: Theme.highlight
                opacity: highlight.value
                Spring { id: highlight; target: mouse.containsMouse || tray.menus.openItem === icon ? 1 : 0 }
            }
            IconImage {
                anchors.centerIn: parent
                implicitSize: 16
                source: icon.modelData.icon
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onClicked: e => {
                    if (e.button === Qt.MiddleButton || !icon.modelData.hasMenu) {
                        tray.menus.close();
                        icon.modelData.activate();
                    } else {
                        tray.shown = icon.modelData;
                        tray.menus.toggle(icon, trayMenu);
                    }
                }
            }
        }
    }
}
