import QtQuick
import QtQuick.Layouts
import qs.common
import qs.pieces
import qs.services

// Brightness of the laptop's screen: icon, slider and percentage.
RowLayout {
    spacing: 10
    Layout.fillWidth: true

    Backlight { id: backlight; held: slider.dragging }

    Icon {
        path: Icons.brightness
        color: Theme.text
        Layout.preferredWidth: width
        Layout.preferredHeight: height
    }
    Slider {
        id: slider
        property bool dragging: false
        Layout.fillWidth: true
        value: backlight.value
        onMoved: value => {
            dragging = true;
            if (Math.max(0.01, value) !== backlight.value) Cove.level();
            backlight.set(value);
        }
        onSettled: dragging = false
    }
    Counted {
        count: Math.round(backlight.value * 100)
        text: count
        held: slider.held
        color: Theme.dimmed
        toRight: true
        Layout.preferredWidth: 26
    }
}
