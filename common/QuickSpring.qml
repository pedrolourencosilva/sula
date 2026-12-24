import QtQuick

// A spring that can also be nearly at once: `quick` for what the keyboard moves, and for a label right after another one.
// Set it before the target changes, or in `onTargetChanged`.
Spring {
    property bool quick: false
    stiffness: quick ? Theme.quickStiffness : Theme.springStiffness
    damping: quick ? Theme.quickDamping : Theme.springDamping
}
