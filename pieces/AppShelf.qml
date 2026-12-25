import QtQuick
import qs.common

// The shelf under the icons of the dock and the switcher.
AppGlass {
    height: Theme.shelfHeight
    full: Theme.shelfHeight
    radius: thickness * Theme.shelfRadius / Theme.shelfHeight
}
