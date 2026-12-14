import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common

Scope {
    id: root
    property bool backdropReady: false
    Spring { id: reveal; target: Overview.open && root.backdropReady ? 1 : 0 }

    LazyLoader {
        active: (Overview.open && Overview.ready) || reveal.value > 0.005

        Variants {
            id: displays
            model: Quickshell.screens
            readonly property bool ready: instances.length > 0 && instances.length === model.length
                && instances.every(display => display.backdropReady)
            onReadyChanged: root.backdropReady = ready
            Component.onCompleted: root.backdropReady = ready
            Component.onDestruction: root.backdropReady = false

            PanelWindow {
                id: panel
                required property var modelData
                readonly property var monitor: Hyprland.monitorFor(screen)
                readonly property var monitorData: monitor?.lastIpcObject
                readonly property point origin: Qt.point(monitorData?.x ?? 0, monitorData?.y ?? 0)
                readonly property var workspaces: Overview.workspacesFor(monitor)
                readonly property var occupied: workspaces.filter(workspace => workspace.windows.length > 0)
                readonly property var empty: workspaces.filter(workspace => workspace.windows.length === 0)
                readonly property int gap: Theme.dockPadding
                readonly property int inset: Theme.stripPadding
                readonly property bool backdropReady: wallpaper.status !== Image.Loading

                screen: modelData
                visible: reveal.value > 0
                anchors { top: true; bottom: true; left: true; right: true }
                color: "transparent"
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "kyma-overview"
                WlrLayershell.keyboardFocus: Overview.open && root.backdropReady && screen.name === Overview.keyboardScreen
                    ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

                function desktopPoint(item, x, y) {
                    const point = item.mapToItem(panel.contentItem, x, y);
                    return Qt.point(origin.x + point.x, origin.y + point.y);
                }

                ClickGuard {}

                Item {
                    anchors.fill: parent
                    anchors.topMargin: Theme.barHeight
                    opacity: reveal.value
                    clip: true

                    // Same framing as the desktop. Decode at logical size and release
                    // the image with the overview, so no extra texture stays at idle.
                    Image {
                        id: wallpaper
                        y: -Theme.barHeight
                        width: parent.width
                        height: panel.height
                        source: WallpaperFile.path ? "file://" + WallpaperFile.path.split("/").map(encodeURIComponent).join("/") : ""
                        sourceSize: Qt.size(panel.screen.width, panel.screen.height)
                        fillMode: Image.PreserveAspectCrop
                        asynchronous: true
                        cache: false
                    }

                    Rectangle {
                        anchors.fill: parent
                        color: Theme.background
                    }
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: Overview.open
                    onClicked: Overview.close()
                }

                Item {
                    anchors.fill: parent
                    focus: true
                    opacity: reveal.value
                    scale: (Theme.pressScale + (1 - Theme.pressScale) * reveal.value)
                    enabled: Overview.open
                    Keys.onEscapePressed: {
                        if (Overview.dragged) Overview.cancelDrag();
                        else Overview.close();
                    }

                    Flickable {
                        id: viewport
                        anchors.fill: parent
                        anchors.topMargin: Theme.barHeight + panel.inset
                        anchors.bottomMargin: panel.inset
                        anchors.leftMargin: panel.inset
                        anchors.rightMargin: panel.inset
                        contentWidth: width
                        contentHeight: layout.height
                        clip: true
                        interactive: false

                        WheelHandler {
                            onWheel: event => {
                                if (Overview.dragged || viewport.contentHeight <= viewport.height) return;
                                const delta = event.pixelDelta.y || event.angleDelta.y;
                                viewport.contentY = Math.max(0, Math.min(viewport.contentHeight - viewport.height,
                                                                        viewport.contentY - delta));
                            }
                        }

                        Column {
                            id: layout
                            width: viewport.width
                            spacing: panel.inset
                            y: Math.max(0, (viewport.height - height) / 2)

                            Flow {
                                id: maps
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: Math.min(parent.width, columns * (Theme.trayMenuWidth + Theme.trayMenuWidth + spacing) - spacing)
                                spacing: panel.gap
                                readonly property int columns: Math.max(1, Math.min(panel.occupied.length,
                                    Math.floor((parent.width + spacing) / (Theme.trayMenuWidth + spacing))))
                                readonly property real cardWidth: (width - (columns - 1) * spacing) / columns
                                readonly property int rows: Math.max(1, Math.ceil(panel.occupied.length / columns))
                                readonly property real preferredBodyHeight: (viewport.height - emptySlots.height
                                    - panel.inset - (rows - 1) * spacing) / rows - Theme.menuRowHeight - 2 * panel.gap

                                Repeater {
                                    model: panel.occupied
                                    WorkspaceCard {
                                        width: maps.cardWidth
                                        bodyHeight: Math.max(Theme.switcherCell,
                                            Math.min(width * (bottomEdge - topEdge) / Math.max(1, rightEdge - leftEdge),
                                                     maps.preferredBodyHeight))
                                    }
                                }
                            }

                            Flow {
                                id: emptySlots
                                anchors.horizontalCenter: parent.horizontalCenter
                                width: Math.max(0, Math.min(parent.width, panel.empty.length * (Theme.tileHeight + spacing) - spacing))
                                visible: panel.empty.length > 0
                                spacing: panel.gap

                                Repeater {
                                    model: panel.empty
                                    WorkspaceCard {
                                        width: Theme.tileHeight
                                        bodyHeight: 0
                                    }
                                }
                            }
                        }
                    }
                }

                Rectangle {
                    id: carried
                    readonly property real cursorX: Overview.pointer.x - panel.origin.x
                    readonly property real cursorY: Overview.pointer.y - panel.origin.y
                    visible: Overview.dragged !== null && cursorX >= 0 && cursorY >= 0
                             && cursorX < panel.width && cursorY < panel.height
                    x: Math.min(cursorX + panel.gap, panel.width - width)
                    y: Math.min(cursorY + panel.gap, panel.height - height)
                    width: Math.min(label.implicitWidth + 2 * panel.gap, Theme.trayMenuWidth)
                    height: Theme.menuRowHeight
                    radius: Theme.tileRadius
                    color: Theme.panel
                    border.color: Theme.text
                    Label {
                        id: label
                        anchors.fill: parent
                        anchors.leftMargin: panel.gap
                        anchors.rightMargin: panel.gap
                        verticalAlignment: Text.AlignVCenter
                        elide: Text.ElideRight
                        text: Overview.dragged ? Switcher.nameOf(Overview.dragged) : ""
                    }
                }

                component WorkspaceCard: Rectangle {
                    id: card
                    required property var modelData
                    required property real bodyHeight
                    readonly property int workspaceId: modelData.id
                    readonly property var windows: modelData.windows
                    readonly property bool dropTarget: Overview.destination === card
                    readonly property real leftEdge: windows.length ? Math.min(...windows.map(window => window.at[0])) : 0
                    readonly property real topEdge: windows.length ? Math.min(...windows.map(window => window.at[1])) : 0
                    readonly property real rightEdge: windows.length ? Math.max(...windows.map(window => window.at[0] + window.size[0])) : 1
                    readonly property real bottomEdge: windows.length ? Math.max(...windows.map(window => window.at[1] + window.size[1])) : 1

                    function containsDesktopPoint(point) {
                        if (point.x < panel.origin.x || point.y < panel.origin.y
                            || point.x >= panel.origin.x + panel.width || point.y >= panel.origin.y + panel.height)
                            return false;
                        const x = point.x - panel.origin.x;
                        const y = point.y - panel.origin.y;
                        const inside = mapFromItem(panel.contentItem, x, y);
                        const inViewport = viewport.mapFromItem(panel.contentItem, x, y);
                        return contains(inside) && viewport.contains(inViewport);
                    }

                    Component.onCompleted: Overview.addTarget(card)
                    Component.onDestruction: Overview.removeTarget(card)
                    height: Theme.menuRowHeight + (bodyHeight ? bodyHeight + panel.gap : 0)
                    radius: Theme.tileRadius
                    color: dropTarget || (hover.containsMouse && !Overview.dragged) ? Theme.menuPopup
                         : bodyHeight ? Theme.background : Theme.panel
                    border.color: dropTarget ? Theme.text : modelData.active ? Theme.dimmed : Theme.hairline

                    MouseArea {
                        id: hover
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: Overview.chooseWorkspace(card.workspaceId)
                    }

                    Label {
                        x: card.bodyHeight ? panel.gap : (card.width - width) / 2
                        height: Theme.menuRowHeight
                        verticalAlignment: Text.AlignVCenter
                        text: card.modelData.label
                        font.weight: Theme.strongWeight
                    }

                    Item {
                        id: map
                        anchors { left: parent.left; right: parent.right; margins: panel.gap }
                        y: Theme.menuRowHeight
                        height: card.bodyHeight
                        clip: true
                        readonly property real zoom: Math.min(width / Math.max(1, card.rightEdge - card.leftEdge),
                                                             height / Math.max(1, card.bottomEdge - card.topEdge))
                        readonly property real paddingX: (width - (card.rightEdge - card.leftEdge) * zoom) / 2
                        readonly property real paddingY: (height - (card.bottomEdge - card.topEdge) * zoom) / 2

                        Repeater {
                            model: card.windows

                            Rectangle {
                                id: tile
                                required property var modelData
                                readonly property bool moving: Overview.dragged?.address === modelData.address
                                x: map.paddingX + (modelData.at[0] - card.leftEdge) * map.zoom
                                y: map.paddingY + (modelData.at[1] - card.topEdge) * map.zoom
                                width: Math.max(1, modelData.size[0] * map.zoom)
                                height: Math.max(1, modelData.size[1] * map.zoom)
                                z: modelData.floating ? 1 : 0
                                opacity: moving ? Theme.disabled.a : 1
                                color: windowMouse.containsMouse ? Theme.menuPopup : Theme.panel
                                radius: Theme.tileRadius
                                border.color: Theme.outline
                                clip: true

                                Row {
                                    anchors.centerIn: parent
                                    spacing: panel.gap
                                    width: Math.min(tile.width - panel.gap, appIcon.width + spacing + name.implicitWidth)
                                    Image {
                                        id: appIcon
                                        width: Theme.iconSize
                                        height: width
                                        source: Switcher.iconOf(tile.modelData)
                                        asynchronous: true
                                    }
                                    Label {
                                        id: name
                                        width: Math.max(0, parent.width - appIcon.width - parent.spacing)
                                        height: appIcon.height
                                        verticalAlignment: Text.AlignVCenter
                                        elide: Text.ElideRight
                                        text: Switcher.nameOf(tile.modelData)
                                    }
                                }

                                MouseArea {
                                    id: windowMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    preventStealing: true
                                    property point start
                                    property bool draggedOnce: false

                                    onPressed: mouse => {
                                        start = Qt.point(mouse.x, mouse.y);
                                        draggedOnce = false;
                                    }
                                    onPositionChanged: mouse => {
                                        if (!pressed) return;
                                        if (!draggedOnce && Math.hypot(mouse.x - start.x, mouse.y - start.y) < drag.threshold) return;
                                        if (draggedOnce && !Overview.dragged) return;
                                        draggedOnce = true;
                                        Overview.movePointer(tile.modelData, panel.desktopPoint(windowMouse, mouse.x, mouse.y));
                                    }
                                    onReleased: mouse => {
                                        if (!Overview.dragged) return;
                                        Overview.movePointer(tile.modelData, panel.desktopPoint(windowMouse, mouse.x, mouse.y));
                                        Overview.drop();
                                    }
                                    onCanceled: Overview.cancelDrag()
                                    onClicked: {
                                        if (!draggedOnce) Overview.chooseWindow(tile.modelData.address);
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }
}
