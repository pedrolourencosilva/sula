import QtQuick
import QtQuick.Effects
import qs.common

// Softens where a list is cut (a design rule: every list that scrolls has it). In the list:
//     layer.enabled: edges.active
//     layer.effect: edges.effect
//     ScrollEdges { id: edges; viewport: list }
// Only fade the edges that have more content beyond them. Keep the layer until
// the last spring settles when a list becomes short enough to fit.
Rectangle {
    id: mask
    required property Flickable viewport
    readonly property bool active: viewport.contentHeight > viewport.height || above.running || below.running
    readonly property int depth: Theme.settingsMargin   // what is selected with the keyboard stops this far from an edge
    readonly property real reach: Math.min(0.5, depth / Math.max(1, height))
    readonly property Component effect: MultiEffect {
        maskEnabled: true
        maskSource: mask
        maskSpreadAtMin: 1
        maskThresholdMin: 0.5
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
