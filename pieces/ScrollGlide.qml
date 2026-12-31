import QtQuick
import qs.common

// A list goes on when the fingers leave the touchpad, and slows down by itself. After a mouse wheel Qt does that, but
// for a touchpad Wayland leaves it to each app. Any other thing that moves the list, and new fingers, end it at once.
// With `elastic`, at the ends of the list the fingers go on pulling, ever harder, and what is in it moves by `pull`; it springs
// back as they leave. Made by ScrollEdges, for all that scrolls.
Item {
    id: glide
    required property Flickable viewport
    property real speed: 0   // pixels a second
    property real mine: 0    // where this put the list last: if it is elsewhere, something else has moved it
    property var trail: []   // how far the fingers went, and when, in the last moments. Not the list: Qt leaves out the first few
    property real from: 0    // where the list was when they came
    property bool elastic: false
    property real reach: 0   // how far the fingers went past the end
    readonly property alias pull: tug.value

    anchors.fill: parent
    z: 1   // over the list, to see what comes before the list takes it
    WheelHandler {   // it only looks. Never give one a `parent`: Qt falls
        acceptedDevices: PointerDevice.TouchPad
        blocking: glide.reach !== 0   // pulled, the fingers coming back first let it go
        onWheel: event => glide.touched(event)
    }

    function touched(event) {
        const now = Date.now();
        if (event.phase === Qt.ScrollEnd) { leave(now); return; }
        slide.stop();
        if (event.phase === Qt.NoScrollPhase) return;   // a mouse wheel that calls itself a touchpad (Wayland)
        if (elastic) stretch(-event.pixelDelta.y);
        if (trail.length === 0) from = viewport.contentY;
        trail = trail.filter(past => now - past.when < Theme.scrollRecent).concat({ by: -event.pixelDelta.y, when: now });
    }
    function leave(now) {   // only if they were still moving, and moving this list, not one inside it
        const recent = trail.filter(past => now - past.when < Theme.scrollRecent), moved = viewport.contentY !== from;
        trail = [];
        if (reach !== 0) { release(); return; }
        if (!moved || recent.length < 2) return;
        speed = recent.slice(1).reduce((sum, past) => sum + past.by, 0) / Math.max(1, now - recent[0].when) * 1000;
        mine = viewport.contentY;
        if (Math.abs(speed) > Theme.scrollLeast) slide.start();
    }
    function stretch(by) {
        const list = viewport, first = list.originY, last = first + list.contentHeight - list.height;
        if (last <= first) return;
        const most = Theme.scrollPull;
        if (reach === 0) {
            if (by === 0 || (by < 0 ? list.contentY > first + 0.5 : list.contentY < last - 0.5) || ScrollLines.covers(list)) return;
            const now = Math.min(Math.abs(tug.value), most * 0.95);   // still on its way back: from there
            reach = Math.sign(tug.value) * now / (0.55 * (1 - now / most));
        }
        const next = reach - by;
        reach = reach !== 0 && next * reach <= 0 ? 0 : next;
        tug.stop();
        tug.velocity = 0;
        tug.value = Math.sign(reach) * most * (1 - 1 / (Math.abs(reach) * 0.55 / most + 1));
        left.restart();
    }
    function release() { left.stop(); reach = 0; tug.span = Math.abs(tug.value); tug.start(); }
    Spring { id: tug; moves: true }
    Timer { id: left; interval: 1000; onTriggered: glide.release() }   // in case nothing says that the fingers left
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
            if (glide.mine !== to && glide.elastic) {   // it got to the end with some speed left
                tug.velocity = -Math.max(-1200, Math.min(1200, glide.speed * 0.4));
                tug.span = 20;
                tug.start();
            }
            if (glide.mine !== to || Math.abs(glide.speed) < Theme.scrollLeast) stop();
        }
    }
}
