import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common

// The overview (Super+O): on each monitor, the windows of all its workspaces, loose, in groups by
// workspace and in their order, over the darkened screen. The windows of the workspace in view fly
// out of their real places and go back into them. One picture of each window, taken when it opens.
Scope {
    id: root
    Spring { id: reveal; target: Overview.open && Overview.ready ? 1 : 0 }

    LazyLoader {
        active: (Overview.open && Overview.ready) || reveal.value > 0.005

        Variants {
            model: Quickshell.screens

            PanelWindow {
                id: panel
                required property var modelData
                readonly property var monitor: Hyprland.monitorFor(screen)
                readonly property var monitorData: monitor?.lastIpcObject
                readonly property point origin: Qt.point(monitorData?.x ?? 0, monitorData?.y ?? 0)
                readonly property int shown: monitor?.activeWorkspace?.id ?? -1
                readonly property var workspaces: Overview.workspacesFor(monitor)
                readonly property var plan: arrange(workspaces.filter(w => w.windows.length > 0),
                                                    workspaces.filter(w => w.windows.length === 0))

                screen: modelData
                visible: true
                anchors { top: true; bottom: true; left: true; right: true }
                color: "transparent"
                exclusionMode: ExclusionMode.Ignore
                WlrLayershell.layer: WlrLayer.Overlay
                WlrLayershell.namespace: "kyma-overview"
                WlrLayershell.keyboardFocus: Overview.open && screen.name === Overview.keyboardScreen
                    ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None

                function desktopPoint(item, x, y) {
                    const point = item.mapToItem(panel.contentItem, x, y);
                    return Qt.point(origin.x + point.x, origin.y + point.y);
                }

                // Keep tiles in place. If windows overlap, lay them out side by side
                // in reading order so every window has a visible click and drag target.
                function bounds(group) {
                    const items = group.windows.map(client => ({
                        client, x: client.at[0], y: client.at[1], w: client.size[0], h: client.size[1]
                    }));
                    const overlaps = items.some((a, i) => items.some((b, j) => j < i
                        && a.x < b.x + b.w && b.x < a.x + a.w && a.y < b.y + b.h && b.y < a.y + a.h));
                    if (overlaps) {
                        items.sort((a, b) => a.y - b.y || a.x - b.x);
                        const limit = Math.sqrt(items.reduce((sum, item) => sum + item.w * item.h, 0)
                                                * panel.width / Math.max(1, panel.height));
                        let x = 0, y = 0, bottom = 0;
                        for (const item of items) {
                            if (x && x + item.w > limit) { x = 0; y = bottom; }
                            item.x = x;
                            item.y = y;
                            x += item.w;
                            bottom = Math.max(bottom, y + item.h);
                        }
                    }
                    const left = Math.min(...items.map(item => item.x));
                    const top = Math.min(...items.map(item => item.y));
                    return { group, items, left, top,
                             w: Math.max(...items.map(item => item.x + item.w)) - left,
                             h: Math.max(...items.map(item => item.y + item.h)) - top };
                }

                // A common zoom preserves relative sizes. Reserve the stagger before fitting
                // the rows, so neighbouring groups and drop targets never run into each other.
                function arrange(groups, empties) {
                    const gap = Theme.overviewGap;
                    const label = Theme.menuRowHeight;
                    const slot = Math.max(1, Math.min(Theme.tileHeight, (panel.width - 2 * gap) / Math.max(1, empties.length)));
                    const top = Theme.barHeight + gap;
                    const width = panel.width - 2 * gap;
                    const height = panel.height - top - gap - (empties.length ? slot + gap : 0);
                    const boxes = groups.map(group => bounds(group));
                    const stagger = groups.length > 1 ? gap : 0;
                    const rowSpace = label + 2 * stagger;
                    const rowsAt = zoom => {
                        const rows = [];
                        for (const box of boxes) {
                            const row = rows[rows.length - 1];
                            if (row && row.w + gap + box.w * zoom <= width) {
                                row.items.push(box); row.w += gap + box.w * zoom;
                                row.h = Math.max(row.h, box.h * zoom);
                            } else rows.push({ items: [box], w: box.w * zoom, h: box.h * zoom });
                        }
                        return rows;
                    };
                    const fits = zoom => {
                        const rows = rowsAt(zoom);
                        return rows.every(row => row.w <= width)
                            && rows.reduce((sum, row) => sum + row.h + rowSpace, 0) + gap * (rows.length - 1) <= height;
                    };
                    let low = 0, high = Theme.overviewZoom;
                    if (fits(high)) low = high;
                    else for (let i = 0; i < 20; i++) {
                        const mid = (low + high) / 2;
                        if (fits(mid)) low = mid; else high = mid;
                    }
                    const zoom = low;
                    const rows = rowsAt(zoom);
                    const total = rows.reduce((sum, row) => sum + row.h + rowSpace, 0) + gap * (rows.length - 1);
                    const spread = Theme.overviewSpread;
                    const clusters = [], windows = [];
                    let y = top + (height - total) / 2;
                    for (const row of rows) {
                        let x = gap + (width - row.w) / 2;
                        for (const box of row.items) {
                            const bw = box.w * zoom, bh = box.h * zoom;
                            const offset = row.items.length > 1 ? (box.group.id % 3 - 1) * stagger : 0;
                            const by = y + stagger + offset + (row.h - bh) / 2;
                            clusters.push({ id: box.group.id, label: box.group.label, active: box.group.id === panel.shown,
                                            x, y: by, w: bw, h: bh + label });
                            for (const item of box.items) {
                                // Inset uniformly on both axes to preserve the capture's aspect ratio.
                                const scale = Math.max(zoom / 2, zoom - 2 * spread / Math.max(item.w, item.h));
                                windows.push({
                                    client: item.client,
                                    inView: box.group.id === panel.shown,
                                    x: x + (item.x - box.left) * zoom + item.w * (zoom - scale) / 2,
                                    y: by + (item.y - box.top) * zoom + item.h * (zoom - scale) / 2,
                                    w: item.w * scale,
                                    h: item.h * scale
                                });
                            }
                            x += bw + gap;
                        }
                        y += row.h + rowSpace + gap;
                    }
                    const slots = [];
                    const pitch = Math.min(slot + 2 * spread, (width - slot) / Math.max(1, empties.length - 1));
                    const across = slot + (empties.length - 1) * pitch;
                    empties.forEach((group, i) => slots.push({
                        id: group.id, label: group.label,
                        x: (panel.width - across) / 2 + i * pitch,
                        y: panel.height - gap - slot, w: slot, h: slot
                    }));
                    return { clusters, windows, slots };
                }

                ClickGuard {}

                // The screen, darkened: the windows stay behind, out of the way
                Rectangle {
                    anchors.fill: parent
                    anchors.topMargin: Theme.barHeight
                    color: Theme.overviewShade
                    opacity: reveal.value
                }

                MouseArea {
                    anchors.fill: parent
                    enabled: Overview.open
                    onClicked: Overview.close()
                }

                Item {
                    id: stage
                    anchors.fill: parent
                    focus: true
                    enabled: Overview.open
                    Keys.onEscapePressed: {
                        if (Overview.dragged) Overview.cancelDrag();
                        else Overview.close();
                    }

                    // A group is a place to drop a window and to click into its workspace
                    Repeater {
                        model: panel.plan.clusters
                        Target {
                            required property var modelData
                            workspaceId: modelData.id
                            x: modelData.x - Theme.overviewSpread
                            y: modelData.y - Theme.overviewSpread
                            width: modelData.w + 2 * Theme.overviewSpread
                            height: modelData.h + Theme.overviewSpread
                            radius: Theme.menuRadius
                            opacity: reveal.value

                            Label {
                                anchors.bottom: parent.bottom
                                anchors.horizontalCenter: parent.horizontalCenter
                                height: Theme.menuRowHeight
                                verticalAlignment: Text.AlignVCenter
                                text: modelData.label
                                font.weight: Theme.strongWeight
                                color: modelData.active || parent.lit ? Theme.text : Theme.dimmed
                            }
                        }
                    }

                    Repeater {
                        model: panel.plan.slots
                        Target {
                            required property var modelData
                            workspaceId: modelData.id
                            x: modelData.x; y: modelData.y
                            width: modelData.w; height: modelData.h
                            radius: Theme.tileRadius
                            border.color: lit ? Theme.outline : Theme.hairline
                            opacity: reveal.value
                            scale: Theme.pressScale + (1 - Theme.pressScale) * reveal.value

                            Label {
                                anchors.centerIn: parent
                                text: modelData.label
                                color: parent.lit ? Theme.text : Theme.dimmed
                            }
                        }
                    }

                    Repeater {
                        model: panel.plan.windows
                        Thumbnail {}
                    }
                }

                // What is being dragged, by the pointer, on whichever monitor it is
                Rectangle {
                    readonly property real cursorX: Overview.pointer.x - panel.origin.x
                    readonly property real cursorY: Overview.pointer.y - panel.origin.y
                    visible: Overview.dragged !== null && cursorX >= 0 && cursorY >= 0
                             && cursorX < panel.width && cursorY < panel.height
                    x: Math.min(cursorX + Theme.dockPadding, panel.width - width)
                    y: Math.min(cursorY + Theme.dockPadding, panel.height - height)
                    width: Math.min(carriedName.implicitWidth + 2 * Theme.dockPadding + Theme.iconSize + Theme.dockPadding,
                                    Theme.trayMenuWidth)
                    height: Theme.menuRowHeight
                    radius: Theme.tileRadius
                    color: Theme.panel
                    border.color: Theme.outline
                    Row {
                        anchors.fill: parent
                        anchors.leftMargin: Theme.dockPadding
                        anchors.rightMargin: Theme.dockPadding
                        spacing: Theme.dockPadding
                        Image {
                            anchors.verticalCenter: parent.verticalCenter
                            width: Theme.iconSize; height: width
                            source: Overview.dragged ? Switcher.iconOf(Overview.dragged) : ""
                        }
                        Label {
                            id: carriedName
                            height: parent.height
                            width: parent.width - Theme.iconSize - parent.spacing
                            verticalAlignment: Text.AlignVCenter
                            elide: Text.ElideRight
                            text: Overview.dragged ? Switcher.nameOf(Overview.dragged) : ""
                        }
                    }
                }

                component Target: Rectangle {
                    id: target
                    property int workspaceId
                    readonly property bool lit: Overview.destination === target || (hover.containsMouse && !Overview.dragged)
                    Spring { id: glow; target: Overview.destination === target ? 1 : 0 }
                    color: Qt.rgba(Theme.highlight.r, Theme.highlight.g, Theme.highlight.b, Theme.highlight.a * glow.value)

                    function containsDesktopPoint(point) {
                        const inside = mapFromItem(panel.contentItem, point.x - panel.origin.x, point.y - panel.origin.y);
                        return point.x >= panel.origin.x && point.y >= panel.origin.y
                            && point.x < panel.origin.x + panel.width && point.y < panel.origin.y + panel.height
                            && contains(inside);
                    }

                    Component.onCompleted: Overview.addTarget(target)
                    Component.onDestruction: Overview.removeTarget(target)

                    MouseArea {
                        id: hover
                        anchors.fill: parent
                        hoverEnabled: true
                        onClicked: Overview.chooseWorkspace(target.workspaceId)
                    }
                }

                // A window: a picture of it, with round corners, that flies between its real place
                // (or, for a workspace out of view, its own place, small and clear) and the overview.
                component Thumbnail: Item {
                    id: thumb
                    required property var modelData
                    readonly property var client: modelData.client
                    readonly property bool moving: Overview.dragged?.address === client.address
                    readonly property real t: reveal.value
                    // Out of view: from a little smaller, in place. In view: from the real window.
                    readonly property real fromScale: modelData.inView
                        ? client.size[0] / Math.max(1, modelData.w) : Theme.pressScale
                    readonly property real fromX: modelData.inView ? client.at[0] - panel.origin.x
                        : modelData.x + modelData.w * (1 - Theme.pressScale) / 2
                    readonly property real fromY: modelData.inView ? client.at[1] - panel.origin.y
                        : modelData.y + modelData.h * (1 - Theme.pressScale) / 2

                    readonly property bool hovered: windowMouse.containsMouse && !Overview.dragged && Overview.open
                    Spring { id: lift; target: thumb.hovered ? 1 : 0 }
                    PressSpring {
                        id: push
                        held: windowMouse.pressed && !Overview.dragged
                        contentSize: Math.max(thumb.width, thumb.height)
                    }
                    readonly property real growth: (1 + Theme.dockLift * lift.value / Math.max(1, width, height)) * push.factor
                    x: fromX + (modelData.x - fromX) * t - width * (growth - 1) / 2
                    y: fromY + (modelData.y - fromY) * t - height * (growth - 1) / 2
                    width: modelData.w
                    height: modelData.h
                    transformOrigin: Item.TopLeft
                    scale: (fromScale + (1 - fromScale) * t) * growth
                    z: hovered ? 2 : client.floating ? 1 : 0
                    opacity: (modelData.inView ? 1 : t) * (moving ? Theme.disabled.a : 1)

                    RectangularShadow {
                        anchors.fill: parent
                        radius: Theme.tileRadius
                        blur: Theme.shadowReach
                        offset: Qt.vector2d(0, Theme.shadowDrop)
                        color: Qt.rgba(Theme.inverse.r, Theme.inverse.g, Theme.inverse.b, Theme.shadowStrength)
                        opacity: thumb.t
                    }
                    Item {
                        id: picture
                        anchors.fill: parent
                        layer.enabled: true
                        layer.effect: MultiEffect {
                            maskEnabled: true
                            maskSource: corners
                            maskThresholdMin: 0.5
                            maskSpreadAtMin: 1
                        }
                        Rectangle {
                            anchors.fill: parent
                            visible: !capture.hasContent
                            color: Theme.panel
                            Label {
                                anchors.centerIn: parent
                                width: Math.min(implicitWidth, parent.width)
                                elide: Text.ElideRight
                                text: Switcher.nameOf(thumb.client)
                            }
                        }
                        ScreencopyView {
                            id: capture
                            anchors.fill: parent
                            live: false
                            captureSource: Hyprland.toplevels.values.find(w => "0x" + w.address === thumb.client.address)?.wayland ?? null
                            constraintSize: Qt.size(Math.ceil(thumb.width * panel.screen.devicePixelRatio),
                                                    Math.ceil(thumb.height * panel.screen.devicePixelRatio))
                        }
                    }
                    Rectangle {
                        id: corners
                        anchors.fill: parent
                        radius: Theme.tileRadius
                        visible: false
                        layer.enabled: true
                    }
                    Rectangle {   // the edge, lit when it can be clicked
                        anchors.fill: parent
                        radius: Theme.tileRadius
                        color: "transparent"
                        border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, Theme.outline.a + (Theme.dimmed.a - Theme.outline.a) * lift.value)
                    }

                    PopupGlass {
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Theme.dockPadding
                        anchors.horizontalCenter: parent.horizontalCenter
                        width: Math.min(appName.implicitWidth + 2 * Theme.dockPadding, thumb.width)
                        height: Theme.menuRowHeight
                        opacity: lift.value
                        visible: opacity > 0 && height + anchors.bottomMargin <= thumb.height && capture.hasContent
                        Label {
                            id: appName
                            anchors.centerIn: parent
                            width: Math.max(0, parent.width - 2 * Theme.dockPadding)
                            elide: Text.ElideRight
                            text: parent.visible ? Switcher.nameOf(thumb.client) : ""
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
                            Overview.movePointer(thumb.client, panel.desktopPoint(windowMouse, mouse.x, mouse.y));
                        }
                        onReleased: mouse => {
                            if (!Overview.dragged) return;
                            Overview.movePointer(thumb.client, panel.desktopPoint(windowMouse, mouse.x, mouse.y));
                            Overview.drop();
                        }
                        onCanceled: Overview.cancelDrag()
                        onClicked: {
                            if (!draggedOnce) Overview.chooseWindow(thumb.client.address);
                        }
                    }
                }
            }
        }
    }
}
