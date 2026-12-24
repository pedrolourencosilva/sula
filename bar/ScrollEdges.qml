import QtQuick
import QtQuick.Effects
import qs.common

// Softens where a list is cut (a design rule: every list that scrolls has it). In the list:
//     layer.enabled: edges.active
//     layer.effect: edges.effect
//     ScrollEdges { id: edges; viewport: list }
// It also keeps the wheel to the list: at its end, the rest of the same scroll does not go on to the page it is in
// (Pedro, 2026-12-24). That one scrolls after a pause, or with the pointer off the list, as in browsers.
// And it draws where the list is (ScrollLine). Where something over the list takes the pointer, `over` is that.
// Only fade the edges that have more content beyond them. Keep the layer until
// the last spring settles when a list becomes short enough to fit.
Rectangle {
    id: mask
    required property Flickable viewport
    property Item over: viewport
    property int out: 0   // how far the glass goes on past the list: the line is by its side, off the rows
    signal taken()   // the line is dragged
    readonly property bool active: viewport.contentHeight > viewport.height || above.running || below.running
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

    Loader {
        parent: mask.over
        anchors.fill: parent
        z: 1
        active: mask.viewport.interactive && mask.viewport.contentHeight > mask.viewport.height + 1
        sourceComponent: ScrollLine { viewport: mask.viewport; over: mask.over; out: mask.out; onTaken: mask.taken() }
    }

    parent: viewport.parent
    visible: false
    width: viewport.width
    height: viewport.height
    layer.enabled: active
    Spring { id: above; target: mask.viewport.atYBeginning ? 0 : 1 }
    Spring { id: below; target: mask.viewport.atYEnd ? 0 : 1 }
    gradient: Gradient {
        GradientStop { position: 0; color: Qt.alpha("white", 1 - Math.max(0, Math.min(1, above.value))) }
        GradientStop { position: mask.reach; color: "white" }
        GradientStop { position: 1 - mask.reach; color: "white" }
        GradientStop { position: 1; color: Qt.alpha("white", 1 - Math.max(0, Math.min(1, below.value))) }
    }
}
