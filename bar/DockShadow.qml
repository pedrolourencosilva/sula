import QtQuick
import QtQuick.Effects
import qs.common

// The shadow of an icon of the dock, when it has no glass.
MultiEffect {
    shadowEnabled: true
    shadowColor: "black"
    shadowOpacity: Theme.dockShadowStrength
    shadowBlur: 0.6
    shadowVerticalOffset: 2
    autoPaddingEnabled: true
}
