import QtQuick
import Quickshell.Widgets
import qs.common

// How much shows through the glass, from 0 to 1, over the thing itself: the wallpaper under glass
// that gets thinner to the right. Drag, click or scroll, as in Slider.
ClippingRectangle {
    id: slider
    property real value: 0
    signal moved(real value)     // while dragging
    signal settled(real value)   // when let go

    implicitHeight: Theme.settingsSwatch
    radius: Theme.settingsRadius
    color: "transparent"

    WallpaperPicture { anchors.fill: parent }
    Rectangle {
        anchors.fill: parent
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.alpha(BarTone.color, 1) }
            GradientStop { position: 1; color: Qt.alpha(BarTone.color, Theme.background.a) }
        }
    }
    Label { anchors { left: parent.left; leftMargin: 12; bottom: parent.bottom; bottomMargin: 8 } text: "Solid" }
    Label { anchors { right: parent.right; rightMargin: 12; bottom: parent.bottom; bottomMargin: 8 } text: "Clear" }

    Rectangle {
        x: Math.max(0, Math.min(1, place.value)) * (parent.width - width)
        width: thickness.value
        height: parent.height
        color: Theme.text
        Spring { id: place; target: mouse.pressed ? mouse.dragAt : slider.value }
        Spring { id: thickness; target: mouse.pressed || mouse.containsMouse ? 6 : 4 }
        Connections {   // under the finger, with no delay
            target: mouse
            function onDragAtChanged() { place.snap(); }
        }
    }
    MouseArea {
        id: mouse
        anchors.fill: parent
        hoverEnabled: true
        preventStealing: true
        property real dragAt: 0
        function at(x) { return Math.max(0, Math.min(1, x / width)); }
        onPressed: e => { dragAt = at(e.x); slider.moved(dragAt); }
        onPositionChanged: e => { if (pressed) { dragAt = at(e.x); slider.moved(dragAt); } }
        onReleased: e => slider.settled(at(e.x))
        onWheel: e => {
            const value = Math.max(0, Math.min(1, slider.value + e.angleDelta.y / 120 * 0.05));
            slider.moved(value);
            slider.settled(value);
        }
    }
}
