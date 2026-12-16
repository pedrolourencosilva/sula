import QtQuick

// Qt keeps in memory a copy of what it sends to the GPU (images, shapes) until the window draws
// again, or reuses that room: in a window that then sits idle, for hours. This gives it back, once
// the window around it has had time to draw.
Timer {
    required property Item inside   // anything in the window
    interval: 5000
    onTriggered: inside.Window.window?.releaseResources()
}
