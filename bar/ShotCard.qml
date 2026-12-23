import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.common

// The small screenshot: the image, a light edge and a shadow. `rested` goes from 0, the image as it is on the screen, to 1.
Item {
    id: card
    property real rested: 1
    property real ratio: 1   // pixels to a point, of its screen
    property real detail: 1   // how many times what the corner needs is read: more while it is still large
    readonly property rect region: Shot.region
    readonly property size small: rest(region)
    readonly property real fit: Math.min(1, small.width / region.width, small.height / region.height)
    readonly property bool ready: picture.status === Image.Ready
    readonly property bool failed: picture.status === Image.Error
    readonly property alias image: picture
    default property alias over: face.data
    readonly property real radius: Theme.settingsRadius * Math.min(1, rested)

    // How large it is in the corner. A small shot keeps its size, on a plate that holds the buttons.
    function rest(region) {
        const scale = Math.min(1, Theme.shotWidth / region.width, Theme.shotWidth * 0.75 / region.height);
        return Qt.size(Math.round(Math.max(Theme.shotWidth * 0.6, region.width * scale)), Math.round(Math.max(Theme.shotWidth / 4, region.height * scale)));
    }

    RectangularShadow {
        anchors.fill: parent
        offset.y: Theme.menuShadowDrop
        radius: card.radius
        blur: Theme.menuShadowReach
        color: Qt.alpha("black", 2 * Theme.menuShadowStrength * Math.min(1, card.rested))   // nothing is blurred behind it: it can be as dark as it needs
    }
    ClippingRectangle {
        id: face
        anchors.fill: parent
        radius: card.radius
        color: Options.light ? Theme.paperPopup : Theme.darkPopup
        Image {
            id: picture
            readonly property real fit: Math.min(1, card.width / card.region.width, card.height / card.region.height)
            function fill(length, whole) { return whole - length < 2 ? whole : length; }   // the card is in whole points: no line of the plate at an edge
            anchors.centerIn: parent
            width: fill(card.region.width * fit, card.width)
            height: fill(card.region.height * fit, card.height)
            source: Shot.url
            sourceSize.width: Math.ceil(card.region.width * Math.min(1, card.fit * card.detail) * card.ratio)   // no more than it shows
            asynchronous: true
            cache: false
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: card.radius
        color: "transparent"
        opacity: Math.min(1, card.rested)
        border { width: 1; color: Theme.ink(0.5, 0.5, 0) }
    }
}
