import QtQuick

// A spring that can also be nearly at once: `quick` for a selection or a hover box, with the keyboard or the
// pointer, and for a label right after another one.
// Set it before the target changes, or in `onTargetChanged`.
Spring {
    property bool quick: false
    stiffness: quick ? Theme.quickStiffness : Theme.springStiffness
    damping: quick ? Theme.quickDamping : Theme.springDamping
}
