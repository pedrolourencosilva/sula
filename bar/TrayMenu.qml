import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Widgets
import qs.common

// The menu of a tray icon.
PopupWindow {
    id: menu

    property Item anchorIcon: null   // icon with its menu open (null = closed)
    readonly property bool hovered: hover.hovered
    signal chosen()

    property Item lastIcon: null   // keeps the menu drawn while it fades out
    property var submenus: []   // path into nested menus, outermost first
    onAnchorIconChanged: if (anchorIcon) { lastIcon = anchorIcon; submenus = []; }

    property real reveal: anchorIcon ? 1 : 0   // 0 = hidden, 1 = open
    Behavior on reveal { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }

    visible: reveal > 0 && lastIcon !== null
    color: "transparent"
    anchor.item: lastIcon
    anchor.edges: Edges.Bottom
    anchor.gravity: Edges.Bottom
    implicitWidth: box.width
    implicitHeight: box.height + 6

    QsMenuOpener {
        id: entries
        menu: menu.submenus.length > 0 ? menu.submenus[menu.submenus.length - 1]
                                       : (menu.lastIcon?.modelData?.menu ?? null)
    }

    HoverHandler { id: hover; target: null; parent: hoverArea }
    Item { id: hoverArea; anchors.fill: parent }

    Rectangle {
        id: box
        y: 6
        width: Math.max(160, list.implicitWidth + 12)
        height: list.implicitHeight + 12
        radius: 12
        color: Theme.panel
        border { width: 1; color: Theme.outline }
        opacity: menu.reveal
        scale: 0.96 + 0.04 * menu.reveal
        transformOrigin: Item.Top

        ColumnLayout {
            id: list
            x: 6; y: 6
            width: parent.width - 12
            spacing: 0

            MenuRow {
                visible: menu.submenus.length > 0
                text: "‹  Back"
                onChosen: menu.submenus = menu.submenus.slice(0, -1)
            }

            Repeater {
                model: entries.children
                MenuRow {
                    required property var modelData
                    text: modelData.text
                    separator: modelData.isSeparator
                    active: modelData.enabled
                    iconSource: modelData.icon
                    checked: modelData.checkState === Qt.Checked
                    hasSubmenu: modelData.hasChildren
                    onChosen: {
                        if (modelData.hasChildren) {
                            menu.submenus = [...menu.submenus, modelData];
                        } else {
                            modelData.triggered();
                            menu.chosen();
                        }
                    }
                }
            }
        }
    }

    component MenuRow: Item {
        id: row
        property string text: ""
        property string iconSource: ""
        property bool separator: false
        property bool active: true
        property bool checked: false
        property bool hasSubmenu: false
        signal chosen()

        Layout.fillWidth: true
        implicitHeight: separator ? 11 : 26
        implicitWidth: separator ? 0 : rowLayout.implicitWidth + 20

        Rectangle {
            visible: row.separator
            anchors.centerIn: parent
            width: parent.width - 16; height: 1
            color: Theme.outline
        }
        Rectangle {
            anchors.fill: parent
            radius: 7
            color: Theme.highlight
            visible: !row.separator && row.active && rowMouse.containsMouse
        }
        RowLayout {
            id: rowLayout
            visible: !row.separator
            anchors { fill: parent; leftMargin: 10; rightMargin: 10 }
            spacing: 8
            IconImage { visible: row.iconSource !== ""; implicitSize: 14; source: row.iconSource }
            Label { text: row.text; color: row.active ? Theme.text : Theme.disabled; Layout.fillWidth: true }
            Label { visible: row.checked; text: "✓" }
            Label { visible: row.hasSubmenu; text: "›"; color: Theme.dimmed }
        }
        MouseArea {
            id: rowMouse
            anchors.fill: parent
            hoverEnabled: true
            enabled: !row.separator && row.active
            onClicked: row.chosen()
        }
    }
}
