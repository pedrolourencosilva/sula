import QtQuick

// What opens and closes a surface used all the time: a menu, the launcher, the volume, a notice. Nine tenths there in
// about 160 ms, and gone in 100: it is waited for as it comes, and only in the way as it goes.
Spring {
    stiffness: target > 0 ? Theme.openStiffness : Theme.closeStiffness
    damping: target > 0 ? Theme.openDamping : Theme.closeDamping
    // The opacity of what is written in it: there with the first frames, the glass only uncovers it
    function words() { return Math.max(0, Math.min(1, 2 * value)); }
}
