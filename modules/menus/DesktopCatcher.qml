import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.common.state

// While a right click menu that holds the clicks is open (HyprlandFocusGrab, which this has to be in): one on the free desktop closes
// it, and with the right button opens the menu of what is there. The grab alone eats the click. Under the windows, over the widgets.
LazyLoader {
    id: loader
    property var screen: null
    signal pressed()
    PanelWindow {
        id: win
        screen: loader.screen
        anchors { top: true; bottom: true; left: true; right: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        WlrLayershell.layer: WlrLayer.Bottom
        WlrLayershell.namespace: "sula-catcher"
        WlrLayershell.keyboardFocus: WlrKeyboardFocus.None
        ClickGuard {}
        MouseArea {
            anchors.fill: parent
            acceptedButtons: Qt.AllButtons
            onPressed: e => {
                const screen = win.screen, at = Qt.point(e.x, e.y), right = e.button === Qt.RightButton;
                loader.pressed();   // this window goes with it
                if (right) Menus.again(screen, at);
            }
        }
    }
}
