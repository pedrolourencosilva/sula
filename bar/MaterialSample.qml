import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.common

// A panel of a material over a piece of the wallpaper; liquid with the real glass. A solid one shows as see-through as
// the bar draws it, over the wallpaper blurred as Hyprland blurs it there: drawn once, nothing runs at rest.
Item {
    id: sample
    property color solid: "transparent"
    property real least: 1          // how dense the material gets at the most transparency
    property bool glass: false
    property bool light: false   // Light: frosted paper with dark text, whatever the mode in use
    readonly property color ink: light ? Theme.dark : Theme.paperPopup
    readonly property real through: light ? 1 : Options.choice("solidTransparency")

    ClippingRectangle {
        id: frame
        anchors { fill: parent; margins: 6 }
        radius: Theme.menuRadius - 6
        color: Theme.dark
        WallpaperPicture { anchors.centerIn: parent; width: parent.width * 3; height: parent.height * 3; sourceSize.width: 900 }
        Item {
            id: plateArea
            anchors { fill: parent; leftMargin: 26; rightMargin: 26; topMargin: 16; bottomMargin: 16 }
            ClippingRectangle {   // what is behind, blurred
                visible: !sample.glass
                anchors.fill: parent
                radius: 12
                color: "transparent"
                WallpaperPicture {
                    x: -plateArea.x - frame.width; y: -plateArea.y - frame.height
                    width: frame.width * 3; height: frame.height * 3; sourceSize.width: 900
                    layer.enabled: true
                    layer.effect: MultiEffect { blurEnabled: true; blur: 1; blurMax: 32 }
                }
            }
            Rectangle {
                visible: !sample.glass
                anchors.fill: parent
                radius: 12
                color: Qt.alpha(sample.solid, 1 - sample.through * (1 - sample.least))
                border { width: 1; color: Qt.alpha(Theme.paperPopup, sample.light ? 0.8 : 0.15) }   // the rim of the glass: faint on the dark ones
            }
            Loader {
                anchors.fill: parent
                active: sample.glass
                sourceComponent: AppGlass { radius: 12; liquid: true; tint: Qt.alpha(BarTone.liquid, 0) }
            }
            Column {   // lines of text, in proportion to the panel so they stay inside it
                x: Math.round(parent.width * 0.16)
                anchors.verticalCenter: parent.verticalCenter
                spacing: 7
                Rectangle { width: Math.round(plateArea.width * 0.46); height: 5; radius: 3; color: Qt.alpha(sample.ink, 0.92) }
                Rectangle { width: Math.round(plateArea.width * 0.66); height: 5; radius: 3; color: Qt.alpha(sample.ink, 0.5) }
                Rectangle { width: Math.round(plateArea.width * 0.34); height: 5; radius: 3; color: Qt.alpha(sample.ink, 0.5) }
            }
        }
    }
}
