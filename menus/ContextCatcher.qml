import QtQuick

// Over a menu while a right click menu opened from it is out: a press anywhere closes that one. The right button goes on, to
// what has a menu there.
MouseArea {
    required property ContextMenu menu

    anchors.fill: parent
    enabled: menu.open
    hoverEnabled: enabled
    acceptedButtons: Qt.AllButtons
    onPressed: e => {
        menu.open = false;
        e.accepted = e.button !== Qt.RightButton;
    }
    onWheel: menu.open = false
}
