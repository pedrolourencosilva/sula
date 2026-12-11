import QtQuick
import QtQuick.Shapes
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import qs.common

// The menus of the bar: glass that flows down from it, under the item clicked.
// Nothing exists while closed.
Scope {
    id: host
    required property var window   // the bar

    property Item openItem: null       // item whose menu is open (null = closed)
    property Component content: null   // what the menu shows
    readonly property bool open: openItem !== null

    // Where the glass meets the bar, so that the bar's bottom line can bend into its outline.
    readonly property bool joined: loader.item !== null
    readonly property real joinLeft: loader.item ? loader.item.left + Theme.menuRadius : 0
    readonly property real joinRight: joinLeft + (loader.item?.glassWidth ?? 0)
    readonly property real joinCorner: loader.item?.corner ?? 0

    property real center: 0

    function toggle(item, component) {
        if (openItem === item) { close(); return; }
        if (open && content !== component) { appear.value = 0; appear.velocity = 0; appear.start(); }   // another menu: its content fades in
        center = item.mapToItem(null, item.width / 2, 0).x;
        content = component;
        openItem = item;
        Menus.opened(host);
    }
    function close() { openItem = null; }

    Connections {   // the item may leave the bar with its menu open
        target: host.openItem
        function onVisibleChanged() { if (!host.openItem.visible) host.close(); }
    }

    Spring { id: reveal; target: host.open ? 1 : 0 }
    Spring { id: appear; target: 1 }

    LazyLoader {
        id: loader
        active: host.open || reveal.value > 0.005

        // A layer and not a popup: only layers can blur just the wallpaper, as the bar
        // does. Otherwise the tone would jump where a window is behind the menu.
        PanelWindow {
            id: panel

            readonly property int curve: Theme.menuRadius
            readonly property int menuWidth: body.item?.implicitWidth ?? 0
            readonly property real corner: Math.min(curve, menuHeight / 2)   // radius of the corners now
            readonly property real menuHeight: Math.max(0, heightSpring.value * reveal.value)
            // Where the glass is drawn. It slides when the menu changes.
            readonly property real left: leftSpring.value
            readonly property real glassWidth: Math.max(0, widthSpring.value)

            // Just opening: the glass takes its place at once instead of sliding there.
            readonly property bool placing: reveal.value < 0.1
            Spring {
                id: leftSpring
                // Even numbers land on whole pixels at 1.5 scale.
                target: {
                    const full = panel.menuWidth + 2 * panel.curve;
                    return 2 * Math.round(Math.max(0, Math.min(host.window.width - full, host.center - full / 2)) / 2);
                }
                onTargetChanged: if (panel.placing) snap()
            }
            Spring {
                id: widthSpring
                target: panel.menuWidth
                onTargetChanged: if (panel.placing) snap()
            }

            visible: true
            color: "transparent"
            implicitHeight: Theme.menuMaxHeight
            screen: host.window.screen
            // As wide as the bar, so that sliding does not move the window, only the drawing.
            anchors { top: true; left: true; right: true }
            exclusionMode: ExclusionMode.Normal   // starts where the bar ends
            exclusiveZone: 0
            WlrLayershell.namespace: "kyma-menu"
            mask: Region { item: area }

            // Takes the keyboard only while the menu has something to type in. Hyprland
            // decides who gets it when the grab starts, so a change needs a new grab.
            readonly property bool typing: body.item?.wantsKeyboard ?? false
            property bool regrabbing: false
            WlrLayershell.keyboardFocus: host.open && typing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            onTypingChanged: { regrabbing = true; regrab.restart(); }
            Timer { id: regrab; interval: 60; onTriggered: panel.regrabbing = false }

            Spring { id: heightSpring; target: body.item?.implicitHeight ?? 0 }

            HyprlandFocusGrab {
                windows: [...Menus.bars, panel, body.item?.popup].filter(w => w)
                active: host.open && !panel.regrabbing
                onCleared: if (!panel.regrabbing) host.close()
            }

            Shape {
                id: glass
                anchors.fill: parent
                // Hard edges on purpose: Hyprland's blur is all or nothing per pixel, so a
                // soft edge would leave bright dots along the corners. The outline hides it.
                preferredRendererType: Shape.GeometryRenderer

                readonly property real c: panel.corner
                readonly property real l: panel.left + panel.curve         // left edge
                readonly property real r: glass.l + panel.glassWidth       // right edge
                readonly property real b: panel.menuHeight                 // bottom edge

                ShapePath {   // starts as the bar's glass, gets denser so text stays readable
                    strokeWidth: -1
                    fillGradient: LinearGradient {
                        x1: 0; y1: 0; x2: 0; y2: Math.max(1, glass.b)
                        GradientStop { position: 0; color: Theme.background }
                        GradientStop { position: 1; color: Theme.menuGlass }
                    }
                    startX: glass.l - glass.c; startY: 0
                    PathQuad { controlX: glass.l; controlY: 0; x: glass.l; y: glass.c }
                    PathLine { x: glass.l; y: glass.b - glass.c }
                    PathQuad { controlX: glass.l; controlY: glass.b; x: glass.l + glass.c; y: glass.b }
                    PathLine { x: glass.r - glass.c; y: glass.b }
                    PathQuad { controlX: glass.r; controlY: glass.b; x: glass.r; y: glass.b - glass.c }
                    PathLine { x: glass.r; y: glass.c }
                    PathQuad { controlX: glass.r; controlY: 0; x: glass.r + glass.c; y: 0 }
                }
            }

            Shape {
                anchors.fill: parent
                preferredRendererType: Shape.CurveRenderer

                ShapePath {   // the outline continues the bar's bottom line
                    strokeWidth: 1
                    strokeColor: Theme.hairline
                    fillColor: "transparent"
                    startX: glass.l - glass.c; startY: -0.5
                    PathQuad { controlX: glass.l; controlY: -0.5; x: glass.l; y: glass.c }
                    PathLine { x: glass.l; y: glass.b - glass.c }
                    PathQuad { controlX: glass.l; controlY: glass.b; x: glass.l + glass.c; y: glass.b }
                    PathLine { x: glass.r - glass.c; y: glass.b }
                    PathQuad { controlX: glass.r; controlY: glass.b; x: glass.r; y: glass.b - glass.c }
                    PathLine { x: glass.r; y: glass.c }
                    PathQuad { controlX: glass.r; controlY: -0.5; x: glass.r + glass.c; y: -0.5 }
                }
            }

            Item {
                id: area
                x: panel.left + panel.curve
                width: panel.glassWidth
                height: panel.menuHeight
                clip: true

                Loader {
                    id: body
                    sourceComponent: host.content
                    opacity: Math.max(0, Math.min(1, reveal.value * 1.6 - 0.6)) * Math.max(0, Math.min(1, appear.value))
                }
            }
        }
    }
}
