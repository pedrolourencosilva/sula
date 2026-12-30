import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.common

// A pinned screenshot: the image, a light edge and a shadow, as the small one in the corner (ShotCard).
Item {
    id: card
    property url source
    property size full      // of the image, in points
    property real ratio: 1  // pixels to a point, of its screen
    readonly property alias imageStatus: picture.status
    readonly property real corner: Math.min(Theme.settingsRadius, Math.min(width, height) / 4)

    RectangularShadow {
        anchors.fill: parent
        offset.y: Theme.menuShadowDrop
        radius: card.corner
        blur: Theme.menuShadowReach
        color: Qt.alpha("black", 2 * Theme.menuShadowStrength)   // as ShotCard's: nothing is blurred behind it
    }
    ClippingRectangle {
        anchors.fill: parent
        radius: card.corner
        color: "transparent"
        Image {
            id: picture
            anchors.fill: parent
            source: card.source
            smooth: true
            mipmap: true
            asynchronous: true
        }
    }
    Rectangle {
        anchors.fill: parent
        radius: card.corner
        color: "transparent"
        border { width: 1; color: Theme.ink(0.5, 0.5, 0) }
    }
}
