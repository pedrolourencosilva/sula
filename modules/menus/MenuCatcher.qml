import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.common.state

// A click anywhere else on this screen closes the menu, and with the right button opens the one of what is there;
// and with the left one on a widget its menu (Menus.swap); the other screens go on as usual. It also keeps the pointer off the windows, which would take the keyboard, and
// Escape with it. Made before the menu, so that it lies under it (Hyprland stacks layers in the order they come).
PanelWindow {
    id: catcher
    required property var host   // with `open`, `window` (the bar) and close()

    visible: true
    color: "transparent"
    screen: host.window.screen
    anchors { top: true; bottom: true; left: true; right: true }
    exclusionMode: ExclusionMode.Normal   // not over the bar, which closes it by itself
    exclusiveZone: 0
    WlrLayershell.namespace: "sula-catcher"
    WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
    mask: Region { item: catcher.host.open && !(catcher.host.passive ?? false) ? cover : null }   // closing, or with a menu that came by itself, it lets everything through

    ClickGuard {}
    MouseArea {
        id: cover
        anchors.fill: parent
        acceptedButtons: Qt.AllButtons
        onPressed: e => {
            const from = Place.inset(catcher.screen, catcher.width, catcher.height);
            const at = Qt.point(from.x + e.x, from.y + e.y);
            // From one menu to another of the same bar it slides, so that one is not closed first
            const next = e.button === Qt.LeftButton && catcher.host.swaps ? Menus.swap(catcher.screen, at) : null;
            if (next !== catcher.host) catcher.host.close();
            if (e.button === Qt.RightButton) Menus.again(catcher.screen, at);
        }
    }
}
