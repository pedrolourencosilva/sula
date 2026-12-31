import QtQuick

// Over a menu while a right click menu opened from it is out: a press anywhere closes that one. The right button goes on, to
// what has a menu there; the left one too, where it opens one as well (`opens`), but nowhere else: there it would do something.
MouseArea {
    required property ContextMenu menu
    property var opens: (x, y) => false

    anchors.fill: parent
    enabled: menu.open
    hoverEnabled: enabled
    acceptedButtons: Qt.AllButtons
    onPressed: e => {
        const goes = e.button === Qt.RightButton || e.button === Qt.LeftButton && opens(e.x, e.y);   // before it closes, which clears whose it was
        menu.open = false;
        e.accepted = !goes;
    }
    onWheel: menu.open = false
}
