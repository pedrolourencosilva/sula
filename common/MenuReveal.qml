import QtQuick

// What shows and hides a right click menu, as macOS does (measured): all there at once, and it only fades as it goes.
Spring {
    stiffness: Theme.fadeStiffness
    damping: Theme.fadeDamping
    onTargetChanged: if (target > 0) snap()
}
