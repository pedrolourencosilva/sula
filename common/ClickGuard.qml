import QtQuick

// Goes in every window that takes clicks. Qt 6.12 crashes on a right click at 0,0 of a window
// where nothing ever had focus: a context menu opens with that point under the pointer.
Item {
    readonly property Item root: Window.window?.contentItem ?? null
    onRootChanged: root?.forceActiveFocus()
}
