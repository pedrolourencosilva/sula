import QtQuick
import QtQuick.Effects
import qs.common

// The shadow of an icon of the dock, when it has no glass.
MultiEffect {
    property real strength: 1
    shadowEnabled: true
    shadowColor: "black"
    shadowOpacity: Theme.dockShadowStrength * strength
    shadowBlur: 0.6
    shadowVerticalOffset: 2
    autoPaddingEnabled: true
}
