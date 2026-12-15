import QtQuick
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
        Cove.tap();
        if (openItem === item) { close(); return; }
        if (open && content !== component) { appear.value = 0; appear.velocity = 0; appear.start(); }   // another menu: its content fades in
        center = item.mapToItem(null, item.width / 2, 0).x;
        content = component;
        openItem = item;
        Menus.opened(host);
    }
    function close() { openItem = null; }

    // For the shortcuts: opens or closes the menu of `item` when it is called `name` and this
    // bar is on the focused screen, as if it was clicked.
    function answer(asked, name, item, component) {
        if (asked !== name || !item.visible || Hyprland.focusedMonitor !== Hyprland.monitorFor(window.screen)) return;
        toggle(item, component);
    }

    Connections {   // the item may leave the bar with its menu open
        target: host.openItem
        function onVisibleChanged() { if (!host.openItem.visible) host.close(); }
    }

    Spring { id: reveal; target: host.open ? 1 : 0 }
    Spring { id: appear; target: 1 }

    // A click anywhere else on this screen only closes the menu; the other screens go on as usual.
    // Made before the menu, so that it lies under it (Hyprland stacks layers in the order they come).
    LazyLoader {
        id: catcher
        active: host.open || reveal.value > 0   // down to nothing: a tall menu still shows at 0.005

        PanelWindow {
            visible: true
            color: "transparent"
            screen: host.window.screen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Normal   // not over the bar, which closes it by itself
            exclusiveZone: 0
            WlrLayershell.namespace: "kyma-catcher"
            WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
            mask: Region { item: host.open ? cover : null }   // closing, it lets everything through

            ClickGuard {}
            MouseArea {
                id: cover
                anchors.fill: parent
                acceptedButtons: Qt.AllButtons
                onPressed: host.close()
            }
        }
    }

    LazyLoader {
        id: loader
        active: catcher.active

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
            implicitHeight: Theme.menuMaxHeight + Theme.shadowReach + Theme.shadowDrop
            screen: host.window.screen
            // As wide as the bar, so that sliding does not move the window, only the drawing.
            anchors { top: true; left: true; right: true }
            exclusionMode: ExclusionMode.Normal   // starts where the bar ends
            exclusiveZone: 0
            WlrLayershell.namespace: "kyma-menu"
            mask: Region { item: area }

            // Takes the keyboard while open (Hyprland gives it to the layer as it appears), for
            // Escape and for what the menu types in.
            readonly property bool typing: body.item?.wantsKeyboard ?? false
            WlrLayershell.keyboardFocus: host.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            // While typing, the field has Escape for itself (the Wi-Fi password goes back).
            Shortcut { sequence: "Escape"; enabled: !panel.typing; onActivated: host.close() }

            Spring { id: heightSpring; target: body.item?.implicitHeight ?? 0 }

            // The right click menu of what is shown goes with it: it is a window of its own.
            Connections {
                target: host
                function onOpenChanged() { if (!host.open && body.item?.popup) body.item.popup.open = false; }
            }
            Binding { target: body.item?.popup ?? null; property: "fade"; value: body.opacity }

            ClickGuard {}
            MenuGlass {
                anchors.fill: parent
                l: panel.left + panel.curve
                r: l + panel.glassWidth
                b: panel.menuHeight
                c: panel.corner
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
