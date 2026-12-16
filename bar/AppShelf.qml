import QtQuick
import qs.common

// The matte top and front lip scale together in the settings previews.
Rectangle {
    height: Theme.shelfHeight
    radius: height * Theme.shelfRadius / Theme.shelfHeight
    color: Theme.shelfFront
    visible: opacity > 0 && height > 0
    Rectangle {
        width: parent.width
        height: parent.height * Theme.shelfTopHeight / Theme.shelfHeight
        radius: parent.radius
        color: Theme.shelfTop
    }
}
