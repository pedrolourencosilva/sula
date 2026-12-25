import QtQuick
import qs.common

// A list goes on when the fingers leave the touchpad, and slows down by itself. After a mouse wheel Qt does that, but
// for a touchpad Wayland leaves it to each app. Any other thing that moves the list, and new fingers, end it at once.
// Made by ScrollEdges, for all that scrolls.
Item {
    id: glide
    required property Flickable viewport
    property real speed: 0   // pixels a second
    property real mine: 0    // where this put the list last: if it is elsewhere, something else has moved it
    property var trail: []   // how far the fingers went, and when, in the last moments. Not the list: Qt leaves out the first few
    property real from: 0    // where the list was when they came

    anchors.fill: parent
    z: 1   // over the list, to see what comes before the list takes it
    WheelHandler {   // it only looks. Never give one a `parent`: Qt falls (2026-12-25)
        acceptedDevices: PointerDevice.TouchPad
        blocking: false
        onWheel: event => glide.touched(event)
    }

    function touched(event) {
        const now = Date.now();
        if (event.phase === Qt.ScrollEnd) { leave(now); return; }
        slide.stop();
        if (trail.length === 0) from = viewport.contentY;
        trail = trail.filter(past => now - past.when < Theme.scrollRecent).concat({ by: -event.pixelDelta.y, when: now });
    }
    function leave(now) {   // only if they were still moving, and moving this list, not one inside it
        const recent = trail.filter(past => now - past.when < Theme.scrollRecent), moved = viewport.contentY !== from;
        trail = [];
        if (!moved || recent.length < 2) return;
        speed = recent.slice(1).reduce((sum, past) => sum + past.by, 0) / Math.max(1, now - recent[0].when) * 1000;
        mine = viewport.contentY;
        if (Math.abs(speed) > Theme.scrollLeast) slide.start();
    }
    FrameAnimation {
        id: slide
        onTriggered: {
            const list = glide.viewport;
            if (Math.abs(list.contentY - glide.mine) > 0.5) { stop(); return; }
            const slower = Math.exp(-Theme.scrollFriction * Math.min(frameTime, 0.032));
            const first = list.originY, last = first + Math.max(0, list.contentHeight - list.height);
            const to = glide.mine + glide.speed * (1 - slower) / Theme.scrollFriction;
            glide.speed *= slower;
            glide.mine = Math.max(first, Math.min(last, to));
            list.contentY = glide.mine;
            if (glide.mine !== to || Math.abs(glide.speed) < Theme.scrollLeast) stop();
        }
    }
}
