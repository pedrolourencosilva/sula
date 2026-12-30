import QtQuick
import QtQuick.Effects
import Quickshell.Wayland
import Quickshell.Widgets
import qs.common
import qs.common.options
import qs.common.state

// The small screenshot: the image, a light edge and a shadow. `rested` goes from 0, the image as it is on the screen, to 1.
Item {
    id: card
    property real rested: 1
    property real ratio: 1   // pixels to a point, of its screen
    property bool whole: false   // read in full, for while it is still large
    readonly property rect region: Shot.region
    readonly property size small: rest(region)
    readonly property real fit: Math.min(1, small.width / region.width, small.height / region.height)
    // Of the screen itself, still frozen under it, for one that leaves before its file is there
    property var taken: null
    readonly property bool ready: taken ? grab.item?.hasContent ?? false : picture.status === Image.Ready
    readonly property bool failed: picture.status === Image.Error
    readonly property alias image: picture
    default property alias over: face.data
    readonly property real radius: Theme.settingsRadius * Math.min(1, rested)

    // How large it is in the corner. A small shot keeps its size, on a plate that holds the buttons.
    function rest(region) {
        const scale = Math.min(1, Theme.shotWidth / region.width, Theme.shotWidth * 0.75 / region.height);
        return Qt.size(Math.round(Math.max(Theme.shotWidth * 0.7, region.width * scale)), Math.round(Math.max(Theme.shotWidth / 4, region.height * scale)));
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
            visible: !card.taken
            source: card.taken ? "" : Shot.url
            sourceSize.width: Math.ceil(card.region.width * (card.whole ? 1 : card.fit) * card.ratio)   // no more than it shows
            mipmap: card.whole
            asynchronous: true
            cache: false
        }
        Loader {
            id: grab
            anchors.fill: picture
            active: card.taken !== null
            sourceComponent: ShaderEffectSource {
                readonly property bool hasContent: view.hasContent
                sourceItem: ScreencopyView { id: view; width: card.taken.width; height: card.taken.height; captureSource: card.taken; live: false; visible: false; parent: card }
                sourceRect: card.region
                textureSize: Qt.size(card.region.width * card.ratio, card.region.height * card.ratio)
                mipmap: true
            }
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
