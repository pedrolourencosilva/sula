import QtQuick
import Sula.Pointer

// While the desktop being edited hides all under it, Hyprland leaves out the windows there: with them and
// their blur, it drew 17 frames of this move instead of 30 (measured 2026-12-22, 4K).
Item {
    id: cover
    property bool active: false
    CoversAll { window: cover.Window.window; active: cover.active }
}
