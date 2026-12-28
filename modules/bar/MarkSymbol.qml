import QtQuick
import qs.common
import qs.common.options
import qs.services

// Sula's mark, or the logo of the distribution in its place, in the one colour of the bar. One shrinks away before the other
// grows, as two shapes of `Icon` do.
Item {
    id: symbol
    property color color: Theme.text
    readonly property bool distro: ModuleOptions.distroLogo && Distro.logo !== ""
    implicitWidth: Theme.iconSize
    implicitHeight: Theme.iconSize + Theme.iconSize % 2

    Loader {   // once it is known which, or the mark would show for a moment at the start
        anchors.fill: parent
        active: ModuleOptions.ready
        sourceComponent: Item {
            Icon {
                id: mark
                anchors.centerIn: parent
                path: symbol.distro ? "" : Icons.sula
                color: symbol.color
            }
            Spring { id: cross; target: symbol.distro ? 1 : 0 }
            Loader {
                active: symbol.distro || cross.value > 0
                x: mark.x
                y: mark.y + mark.drop
                opacity: Math.max(0, Math.min(1, (cross.value - 0.25) / 0.75))
                scale: 0.5 + 0.5 * cross.still(1)
                sourceComponent: MonoIcon { source: Distro.logo; logo: true; color: symbol.color }
            }
        }
    }
}
