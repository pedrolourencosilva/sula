import QtQuick
import QtQuick.Effects
import Quickshell
import qs.common

// Softens where a list is cut (a design rule: every list that scrolls has it). In the list:
//     layer.enabled: edges.active
//     layer.effect: edges.effect
//     ScrollEdges { id: edges; viewport: list }
// It also keeps the wheel to the list: at its end, the rest of the same scroll does not go on to the page it is in
//. That one scrolls after a pause, or with the pointer off the list, as in browsers.
// It goes on after the fingers on a touchpad (ScrollGlide), and it draws where the list is (ScrollLine). Where something over the list takes the pointer, `over` is that.
// Only fade the edges that have more content beyond them, and only as much as there is left to scroll: on a spring of its
// own, it was still leaving after the list had stopped at its end.
Rectangle {
    id: mask
    required property Flickable viewport
    property Item over: viewport
    property int out: 0   // how far the glass goes on past the list: the line is by its side, off the rows
    property real zoom: 1   // how much larger than its size the list is drawn: with it, `layer.textureSize: edges.texture`
    readonly property size texture: {   // empty: the size Qt gives it
        const density = zoom * (QsWindow.window?.devicePixelRatio ?? 1);
        return zoom === 1 ? Qt.size(0, 0) : Qt.size(Math.max(1, Math.round(width * density)), Math.max(1, Math.round(height * density)));
    }
    property bool elastic: false   // a touchpad pulls it a little past its ends: what is in it moves by `pull`
    readonly property alias pull: glide.pull
    signal taken()   // the line is dragged
    // What does not fit gets the layer and the line. They go a step later, never while the list changes size: Qt was still
    // telling its size to what they had just taken away, and the shell fell with them.
    readonly property bool long: viewport.contentHeight > viewport.height
    property bool active: false
    onLongChanged: if (long) active = true; else Qt.callLater(settle)
    Component.onCompleted: settle()
    function settle() { active = long; }
    readonly property real before: viewport.contentY - viewport.originY
    readonly property real above: fade(before)
    readonly property real below: fade(viewport.contentHeight - viewport.height - before)
    function fade(left) { return long ? Math.max(0, Math.min(1, left / depth)) : 0; }
    readonly property int depth: Theme.settingsMargin   // what is selected with the keyboard stops this far from an edge
    readonly property real reach: Math.min(0.5, depth / Math.max(1, height))
    readonly property Component effect: MultiEffect {
        maskEnabled: true
        maskSource: mask
        maskSpreadAtMin: 1
        maskThresholdMin: 0.5
    }

    Connections { target: mask.viewport; function onContentYChanged() { hold.restart(); } }
    Timer { id: hold; interval: 1500 }
    MouseArea {
        parent: mask.viewport
        anchors.fill: parent
        z: -1   // behind the list: only what it does not take gets here
        acceptedButtons: Qt.NoButton
        onWheel: e => { e.accepted = hold.running; if (hold.running) hold.restart(); }
    }

    ScrollGlide { id: glide; parent: mask.over; viewport: mask.viewport; elastic: mask.elastic }
    // The line goes in the first item around the list with room for it too: the pointer never gets to what is past the edge of its
    // own item, and beside the list the line could not be taken.
    readonly property Item host: {
        let up = over, right = over.width;
        while (out > 0 && up.parent) {
            right += up.x;
            up = up.parent;
            if (up.width >= right + out) return up;
        }
        return over;
    }
    function upTo(start, add) { let all = start; for (let item = over; item && item !== host; item = item.parent) all = add(all, item); return all; }
    Loader {
        parent: mask.host
        x: mask.upTo(0, (all, item) => all + item.x)
        y: mask.upTo(0, (all, item) => all + item.y)
        width: mask.over.width
        height: mask.over.height
        opacity: mask.upTo(1, (all, item) => all * item.opacity)   // as if it were in it
        visible: opacity > 0
        enabled: mask.over.enabled
        z: 1
        active: mask.active
        sourceComponent: ScrollLine { viewport: mask.viewport; over: mask.over; out: mask.out; onTaken: mask.taken() }
    }

    parent: viewport.parent
    visible: false
    width: viewport.width
    height: viewport.height
    layer.enabled: active
    gradient: Gradient {
        GradientStop { position: 0; color: Qt.alpha("white", 1 - mask.above) }
        GradientStop { position: mask.reach; color: "white" }
        GradientStop { position: 1 - mask.reach; color: "white" }
        GradientStop { position: 1; color: Qt.alpha("white", 1 - mask.below) }
    }
}
