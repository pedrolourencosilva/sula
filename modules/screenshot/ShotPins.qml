import QtQuick
import Quickshell
import qs.common.state

// The screenshots pinned over the windows, on every workspace. Nothing exists while there is none.
Variants {
    model: Pins.all.map(one => one.id)   // by number: with the objects, all would be made again at each new one
    ShotPin {}
}
