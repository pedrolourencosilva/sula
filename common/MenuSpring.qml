import QtQuick

// What changes size or place inside an open menu, in step with its glass.
Spring {
    stiffness: Theme.openStiffness
    damping: Theme.openDamping
}
