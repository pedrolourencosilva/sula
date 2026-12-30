import QtQuick
import qs.common
import qs.common.options

// Shows whether something is on, and can be carried from one side to the other. The rest is drawn only: what it is on
// handles the click, and does the same when it is `flipped`.
Rectangle {
    id: track
    property bool on: false
    property bool carried: true   // false: only drawn
    signal flipped()
    readonly property real progress: Math.max(0, Math.min(1, slide.value))
    readonly property bool held: touch.active || carry.active
    // Let go on the other side, it stays there while what it asked for happens. If it does not, it goes back.
    property bool asked: false
    onOnChanged: patience.stop()

    implicitWidth: 30
    implicitHeight: 18
    radius: height / 2
    color: Theme.highlight
    border { width: Theme.strong ? 1 : 0; color: Theme.dimmed }   // Increase contrast: off, it is lost on the menu without it
    HandSpring { id: slide; moves: true; damping: Theme.switchDamping; target: (patience.running ? track.asked : track.on) ? 1 : 0 }
    Spring { id: grip; moves: true; target: track.held && !Accessibility.reduceMotion ? 1 : 0 }
    Timer { id: patience; interval: 1500 }

    PointHandler { id: touch; enabled: track.carried; acceptedButtons: Qt.LeftButton }
    DragHandler {
        id: carry
        property real from: 0
        enabled: track.carried
        target: null
        yAxis.enabled: false
        dragThreshold: 3
        onActiveChanged: {
            if (active) { from = slide.value; slide.stop(); return; }
            const side = slide.value + slide.speed() * 0.1 > 0.5;   // a quick push is enough
            slide.letGo();
            if (side === track.on) return;
            track.asked = side;
            patience.restart();
            track.flipped();
        }
        onActiveTranslationChanged: {
            if (!active) return;
            slide.value = Math.max(0, Math.min(1, from + activeTranslation.x / (track.width - track.height)));
            slide.follow(slide.value);
        }
    }

    Rectangle {
        anchors.fill: parent
        radius: parent.radius
        color: Theme.settingsAccent()
        opacity: track.progress
    }
    Rectangle {   // the knob: longer and a little flatter as it goes fast, or held
        readonly property real longer: Theme.switchStretch * Math.max(0, Math.min(1, Math.max(grip.value, Math.abs(slide.velocity) / 7)))
        x: 2 + slide.value * (track.width - width - 4)
        y: (track.height - height) / 2
        width: 14 + longer
        height: 14 - longer / 4
        radius: height / 2
        color: Qt.alpha(BarTone.mix(Theme.text, Theme.inverse, track.progress),
            Theme.text.a + (Theme.inverse.a - Theme.text.a) * track.progress)
    }
}
