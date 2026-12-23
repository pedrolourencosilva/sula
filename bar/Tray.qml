import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.SystemTray
import qs.common

// The tray. A click opens the menu; a middle click opens the app.
Grid {   // one line, or one column on an upright bar
    columns: Place.upright ? 1 : 1000
    id: tray
    required property MenuHost menus

    visible: SystemTray.items.values.length > 0

    function press(x, y) {   // on one of them, with the right button
        const icon = childAt(x, y);
        icon?.ask?.(false);
    }

    property var shown: null   // tray item whose menu was last opened

    // How large a picture each app sends (scripts/tray-icon-sizes). An app that sends only a small
    // one (ChatGPT: 32 px) is drawn with the icon theme's tray symbol, if the theme has one.
    property var sizes: ({})
    Process {
        id: sizer
        running: true
        command: [Quickshell.shellDir + "/scripts/tray-icon-sizes"]
        stdout: StdioCollector { onStreamFinished: tray.sizes = JSON.parse(text || "{}") }
    }
    Connections {
        target: SystemTray.items
        function onObjectInsertedPost() { sizer.running = true; }
    }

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
            width: Place.upright ? Theme.barHeight : 26
            height: Place.upright ? 26 : Theme.barHeight

            Rectangle {
                readonly property int across: Place.upright ? 4 : 0
                anchors { fill: parent; topMargin: 4 - across; bottomMargin: 4 - across; leftMargin: across; rightMargin: across }
                radius: 7
                color: BarTone.hover(tray.parent?.barInk ?? Theme.text)
                opacity: highlight.value
                Spring { id: highlight; target: mouse.containsMouse || tray.menus.openItem === icon ? 1 : 0 }
            }
            function ask(app) {
                if (app || !modelData.hasMenu) {
                    Cove.tap();
                    tray.menus.close();
                    modelData.activate();
                } else {
                    tray.shown = modelData;
                    tray.menus.toggle(icon, trayMenu);
                }
            }
            readonly property string name: (icon.modelData.tooltipTitle || icon.modelData.title || "").toLowerCase()
            readonly property string symbol: name && (tray.sizes[name] ?? 64) <= 32
                ? Quickshell.iconPath("indicator-" + name, true) : ""
            PressSpring { id: push; held: mouse.pressed; contentSize: Theme.iconSize }
            MonoIcon {
                scale: push.factor
                anchors.centerIn: parent
                color: tray.parent?.barInk ?? Theme.text
                source: icon.symbol || icon.modelData.icon
            }
            MouseArea {
                id: mouse
                anchors.fill: parent
                hoverEnabled: true
                acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                onPressed: tip.press(null)
                onClicked: e => { const app = e.button === Qt.MiddleButton; tip.then(() => icon.ask(app)); }
                onContainsMouseChanged: tip.hover(containsMouse && tray.menus.openItem !== icon)
            }
            // The app it is of. Some (Electron) have nothing but a made up id, which tells nothing
            Tip { id: tip; item: icon; text: icon.modelData.tooltipTitle || AppNames.of(icon.modelData.title || (/status_icon/.test(icon.modelData.id) ? "" : icon.modelData.id)) }
        }
    }
}
