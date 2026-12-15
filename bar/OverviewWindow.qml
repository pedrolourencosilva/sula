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
    // Start the shared spring once the first set of pictures is on hand. A missing
    // capture must never hold the overview open or delay later workspace changes.
    property int pending: 0
    property bool prepared: false
    readonly property bool requested: Overview.open && Overview.ready
    function startIfReady() {
        if (requested && pending === 0) prepared = true;
    }
    onRequestedChanged: {
        if (!requested) prepared = false;
        else if (reveal.value > 0) prepared = true;
        else Qt.callLater(startIfReady);
    }
    onPendingChanged: if (!pending && !prepared) Qt.callLater(startIfReady)
    Timer {
        running: root.requested && !root.prepared
        interval: 500
        onTriggered: root.prepared = true
    }
    Spring { id: reveal; target: root.requested && root.prepared ? 1 : 0 }

    LazyLoader {
        active: root.requested || reveal.value > 0.005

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
                readonly property var plan: arrange(workspaces.filter(w => w.windows.length > 0))
                readonly property int firstFree: workspaces.find(w => !w.windows.length && !Overview.occupied.includes(w.id))?.id ?? 0

                Component.onCompleted: Overview.addTarget(panel)
                Component.onDestruction: Overview.removeTarget(panel)

                function land(address, rect) {
                    for (let i = 0; i < thumbnails.count; i++) {
                        const item = thumbnails.itemAt(i);
                        if (item?.client.address === address) {
                            item.land(rect);
                            return;
                        }
                    }
                }

                function dropAt(point) {
                    const x = point.x - origin.x, y = point.y - origin.y;
                    if (x < 0 || y < Theme.barHeight || x >= width || y >= height) return null;
                    const hit = plan.windows.find(item => x >= item.x && x < item.x + item.w
                        && y >= item.y && y < item.y + item.h);
                    if (!hit) return { workspaceId: firstFree, client: null };
                    if (hit.address === Overview.dragged.address) {
                        // Pulling a tile clear of its neighbours can still leave the
                        // pointer over its old footprint, especially on a small screen.
                        const dx = point.x - Overview.home.x - Overview.grip.x;
                        const dy = point.y - Overview.home.y - Overview.grip.y;
                        const detach = hit.grouped && Math.hypot(dx, dy) >= Theme.overviewGap;
                        return { workspaceId: detach ? firstFree : 0, client: null };
                    }
                    return { workspaceId: hit.client.workspace.id, client: hit.client, width: hit.w, height: hit.h };
                }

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

                // Divide the free space locally, first between workspaces, then between
                // their windows. Each branch can split in a different direction.
                function distribute(items, area, gap, place) {
                    if (!items.length) return;
                    if (items.length === 1) {
                        place(items[0], area);
                        return;
                    }
                    const weight = items.reduce((sum, item) => sum + item.weight, 0);
                    let cut = 1, left = items[0].weight;
                    while (cut < items.length - 1 && left + items[cut].weight / 2 < weight / 2)
                        left += items[cut++].weight;

                    const aspect = items.reduce((sum, item) => sum + item.aspect * item.weight, 0) / weight;
                    const across = area.w / area.h >= aspect;
                    const length = across ? area.w : area.h;
                    const gutter = Math.min(gap, length / items.length);
                    const first = (length - gutter) * left / weight;
                    const second = length - gutter - first;
                    const a = Object.assign({}, area), b = Object.assign({}, area);
                    if (across) {
                        a.w = first;
                        b.x += first + gutter;
                        b.w = second;
                    } else {
                        a.h = first;
                        b.y += first + gutter;
                        b.h = second;
                    }
                    distribute(items.slice(0, cut), a, gap, place);
                    distribute(items.slice(cut), b, gap, place);
                }

                function arrange(groups) {
                    const gap = Theme.overviewGap;
                    const spread = Theme.overviewSpread;
                    const label = Theme.menuRowHeight;
                    const width = Math.max(1, panel.width - 2 * gap);
                    const top = Theme.barHeight + gap;
                    const height = Math.max(1, panel.height - top - gap);
                    const boxes = groups.map(group => {
                        const items = group.windows.map(client => {
                            const w = Math.max(1, client.size[0]), h = Math.max(1, client.size[1]);
                            return { client, aspect: w / h, weight: Math.sqrt(w * h) };
                        }).sort((a, b) => a.client.at[0] - b.client.at[0] || a.client.at[1] - b.client.at[1]);
                        const weight = items.reduce((sum, item) => sum + item.weight, 0);
                        const aspect = items.reduce((sum, item) => sum + item.aspect * item.weight, 0) / weight;
                        return { group, items, weight, aspect };
                    });
                    const total = boxes.reduce((sum, box) => sum + box.weight, 0);
                    const clusters = [], windows = [];
                    const free = { x: gap, y: top, w: width, h: height };
                    distribute(boxes, free, gap, (box, room) => {
                        const group = box.group;
                        const workspace = { x: room.x, y: room.y, w: room.w, h: Math.max(1, room.h - label) };
                        const members = [];
                        distribute(box.items, workspace, 2 * spread, (item, cell) => {
                            const area = width * height * Theme.overviewCoverage * item.weight / total;
                            const w = Math.min(cell.w, cell.h * item.aspect, Math.sqrt(area * item.aspect));
                            const h = w / item.aspect;
                            // Stable offsets in the unused space break up shared edges.
                            const seed = group.id + members.length;
                            const drift = boxes.length + box.items.length > 2;
                            const dx = drift ? Math.sin(seed * Math.SQRT2) : 0;
                            const dy = drift ? Math.cos(seed * Math.SQRT2) : 0;
                            members.push({
                                address: item.client.address, grouped: box.items.length > 1,
                                client: item.client, inView: group.id === panel.shown, w, h,
                                x: cell.x + (cell.w - w) * (1 + dx) / 2,
                                y: cell.y + (cell.h - h) * (1 + dy) / 2
                            });
                        });
                        windows.push(...members);
                        const x = Math.min(...members.map(item => item.x));
                        const y = Math.min(...members.map(item => item.y));
                        clusters.push({
                            id: group.id, label: group.label, active: group.id === panel.shown, x, y,
                            w: Math.max(...members.map(item => item.x + item.w)) - x,
                            h: Math.max(...members.map(item => item.y + item.h)) - y + label
                        });
                    });
                    return { clusters, windows };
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
                        if (Overview.dragged) Overview.returnHome();
                        else Overview.close();
                    }

                    Repeater {
                        model: ScriptModel { values: panel.plan.clusters; objectProp: "id" }
                        Label {
                            required property var modelData
                            Spring { id: labelX; target: modelData.x + (modelData.w - width) / 2 }
                            Spring { id: labelY; target: modelData.y + modelData.h - height }
                            x: labelX.value
                            y: labelY.value
                            height: Theme.menuRowHeight
                            opacity: reveal.value
                            verticalAlignment: Text.AlignVCenter
                            text: modelData.label
                            font.weight: Theme.strongWeight
                            color: modelData.active || hover.containsMouse ? Theme.text : Theme.dimmed
                            MouseArea {
                                id: hover
                                anchors.fill: parent
                                hoverEnabled: true
                                onClicked: Overview.chooseWorkspace(modelData.id)
                            }
                        }
                    }

                    Repeater {
                        id: thumbnails
                        model: ScriptModel { values: panel.plan.windows; objectProp: "address" }
                        Thumbnail {}
                    }
                }

                // A Wayland surface clips at its monitor. Only load a second still
                // while the dragged window crosses onto another screen.
                Loader {
                    readonly property rect flight: Overview.flight
                    x: flight.x - panel.origin.x
                    y: flight.y - panel.origin.y
                    active: Overview.dragged !== null && Overview.sourceScreen !== panel.screen.name
                        && x < panel.width && y < panel.height && x + flight.width > 0 && y + flight.height > 0
                    scale: flight.width / Math.max(1, Overview.home.width)
                    transformOrigin: Item.TopLeft
                    sourceComponent: Preview {
                        client: Overview.dragged
                        width: Overview.home.width
                        height: Overview.home.height
                    }
                }

                component Preview: Item {
                    id: preview
                    required property var client
                    property real light: 0
                    property real strength: 1
                    readonly property bool ready: capture.hasContent
                    readonly property bool available: !!capture.captureSource
                    RectangularShadow {
                        anchors.fill: parent
                        radius: Theme.tileRadius
                        blur: Theme.shadowReach
                        offset: Qt.vector2d(0, Theme.shadowDrop)
                        color: Qt.rgba(Theme.inverse.r, Theme.inverse.g, Theme.inverse.b, Theme.shadowStrength)
                        opacity: preview.strength
                    }
                    Item {
                        id: picture
                        anchors.fill: parent
                        layer.enabled: true
                        layer.effect: ShaderEffect {
                            property var source
                            property real radius: Math.min(Theme.tileRadius, width / 2, height / 2)
                            property size size: Qt.size(width, height)
                            fragmentShader: Qt.resolvedUrl("../common/overview.frag.qsb")
                        }
                        Rectangle {
                            anchors.fill: parent
                            visible: !capture.hasContent
                            color: Theme.panel
                            Label {
                                anchors.centerIn: parent
                                width: Math.min(implicitWidth, parent.width)
                                elide: Text.ElideRight
                                text: preview.client ? Switcher.nameOf(preview.client) : ""
                            }
                        }
                        ScreencopyView {
                            id: capture
                            anchors.fill: parent
                            live: false
                            captureSource: Hyprland.toplevels.values.find(w => "0x" + w.address === preview.client?.address)?.wayland ?? null
                            constraintSize: Qt.size(Math.ceil(preview.width * panel.screen.devicePixelRatio),
                                                    Math.ceil(preview.height * panel.screen.devicePixelRatio))
                        }
                    }
                    Rectangle {   // the edge, lit when it can be clicked
                        anchors.fill: parent
                        radius: Theme.tileRadius
                        color: "transparent"
                        border.color: Qt.rgba(Theme.text.r, Theme.text.g, Theme.text.b, Theme.outline.a + (Theme.dimmed.a - Theme.outline.a) * preview.light)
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
                    property bool waiting: false
                    function finishPicture() {
                        if (!waiting) return;
                        waiting = false;
                        root.pending--;
                    }
                    Component.onCompleted: {
                        if (!root.prepared && !still.ready && still.available) {
                            waiting = true;
                            root.pending++;
                        }
                    }
                    Component.onDestruction: finishPicture()
                    // Out of view: from a little smaller, in place. In view: from the real window.
                    readonly property real fromScale: modelData.inView
                        ? client.size[0] / Math.max(1, modelData.w) : Theme.pressScale
                    readonly property real fromX: modelData.inView ? client.at[0] - panel.origin.x
                        : modelData.x + modelData.w * (1 - Theme.pressScale) / 2
                    readonly property real fromY: modelData.inView ? client.at[1] - panel.origin.y
                        : modelData.y + modelData.h * (1 - Theme.pressScale) / 2

                    HoverHandler { id: hoverWindow }
                    readonly property bool hovered: hoverWindow.hovered && !Overview.dragged && Overview.open
                    readonly property bool receiving: Overview.destination?.client?.address === client.address
                    Spring { id: lift; target: thumb.hovered || thumb.receiving ? 1 : 0 }
                    PressSpring {
                        id: push
                        held: windowMouse.pressed && !Overview.dragged
                        contentSize: Math.max(thumb.width, thumb.height)
                    }
                    readonly property real growth: (1 + Theme.dockLift * lift.value / Math.max(1, width, height)) * push.factor
                    // Keep the capture at its final resolution throughout the spring.
                    // Only the transform changes each frame, never the texture size.
                    Spring { id: left; target: thumb.modelData.x }
                    Spring { id: top; target: thumb.modelData.y }
                    Spring { id: wide; target: thumb.modelData.w }
                    Spring { id: tall; target: thumb.modelData.h }

                    function land(rect) {
                        function resume(spring, value) {
                            spring.value = value;
                            spring.velocity = 0;
                            spring.span = Math.abs(spring.target - value);
                            spring.start();
                        }
                        resume(left, rect.x - panel.origin.x);
                        resume(top, rect.y - panel.origin.y);
                        resume(wide, rect.width);
                        resume(tall, rect.height);
                    }

                    x: left.value
                    y: top.value
                    width: modelData.w
                    height: modelData.h
                    z: moving ? 3 : hovered ? 2 : client.floating ? 1 : 0
                    Item {
                        width: thumb.width
                        height: thumb.height
                        x: moving ? Overview.flight.x - panel.origin.x - thumb.x : (fromX - thumb.x) * (1 - t) - width * (growth - 1) / 2
                        y: moving ? Overview.flight.y - panel.origin.y - thumb.y : (fromY - thumb.y) * (1 - t) - height * (growth - 1) / 2
                        transform: Scale {
                            xScale: moving ? Overview.flight.width / thumb.width
                                : (fromScale * (1 - t) + wide.value / thumb.width * t) * growth
                            yScale: moving ? Overview.flight.height / thumb.height
                                : (fromScale * (1 - t) + tall.value / thumb.height * t) * growth
                        }
                        opacity: modelData.inView && still.ready ? 1 : t

                        Preview {
                            id: still
                            anchors.fill: parent
                            client: thumb.client
                            light: lift.value
                            strength: thumb.t
                            onReadyChanged: if (ready) thumb.finishPicture()
                        }

                        PopupGlass {
                            anchors.bottom: parent.bottom
                            anchors.bottomMargin: Theme.dockPadding
                            anchors.horizontalCenter: parent.horizontalCenter
                            width: Math.min(appName.implicitWidth + 2 * Theme.dockPadding, thumb.width)
                            height: Theme.menuRowHeight
                            opacity: Overview.dragged || thumb.canSeparate ? 0 : lift.value
                            visible: opacity > 0 && height + anchors.bottomMargin <= thumb.height && still.ready
                            Label {
                                id: appName
                                anchors.centerIn: parent
                                width: Math.max(0, parent.width - 2 * Theme.dockPadding)
                                elide: Text.ElideRight
                                text: parent.visible ? Switcher.nameOf(thumb.client) : ""
                            }
                        }
                    }

                    readonly property bool canSeparate: modelData.grouped && panel.firstFree > 0
                    PopupGlass {
                        id: separate
                        anchors.horizontalCenter: parent.horizontalCenter
                        anchors.bottom: parent.bottom
                        anchors.bottomMargin: Theme.dockPadding
                        width: separateLabel.implicitWidth + 2 * Theme.dockPadding
                        height: Theme.menuRowHeight
                        opacity: thumb.canSeparate && !Overview.dragged ? lift.value : 0
                        visible: opacity > 0 && width <= thumb.width && height + anchors.bottomMargin <= thumb.height
                        z: 1
                        scale: press.factor
                        PressSpring { id: press; held: splitMouse.pressed; contentSize: separate.width }
                        Label {
                            id: separateLabel
                            anchors.centerIn: parent
                            text: "Separate"
                            color: splitMouse.containsMouse ? Theme.text : Theme.dimmed
                        }
                        MouseArea {
                            id: splitMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: Overview.separate(thumb.client, panel.firstFree)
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
                            const point = panel.desktopPoint(windowMouse, mouse.x, mouse.y);
                            if (!draggedOnce) {
                                if (Overview.dragged) return;
                                draggedOnce = true;
                                Overview.beginDrag(thumb.client, panel.screen.name,
                                    Qt.rect(panel.origin.x + thumb.modelData.x, panel.origin.y + thumb.modelData.y,
                                            thumb.width, thumb.height), start);
                            }
                            if (thumb.moving) Overview.movePointer(point);
                        }
                        onReleased: mouse => {
                            if (!draggedOnce || !thumb.moving) return;
                            Overview.movePointer(panel.desktopPoint(windowMouse, mouse.x, mouse.y));
                            Overview.drop();
                        }
                        onCanceled: if (thumb.moving) Overview.returnHome()
                        onClicked: {
                            if (!draggedOnce && !Overview.dragged) Overview.chooseWindow(thumb.client.address);
                        }
                    }
                }
            }
        }
    }
}
