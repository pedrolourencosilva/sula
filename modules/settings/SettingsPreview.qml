import QtQuick
import qs.common
import qs.common.options
import qs.pieces

// The current wallpaper and settings surface, with a small drawing of the layout.
PictureFade {
    id: preview
    height: Theme.settingsMaterial
    radius: Theme.settingsRadius
    strength: 0

    Rectangle { anchors.fill: parent; color: BarTone.color }
    WallpaperPicture {
        anchors.fill: parent
    }
    Loader {   // the glass of the menus: this picture is its screen, with no windows
        active: panel.fluid
        x: panel.x - panel.radius
        y: panel.y
        width: panel.width + 2 * panel.radius
        height: panel.height + 1
        sourceComponent: HangGlass {
            side: "top"
            screen: ({ width: preview.width, height: preview.height })
            detached: true
            across: panel.x - panel.radius
            down: panel.y
            extent: panel.width
            pieces: [Qt.vector4d(panel.x, panel.x + panel.width, panel.height, panel.radius)]
        }
    }
    Rectangle {
        id: panel
        readonly property bool fluid: Options.liquid && GraphicsInfo.api !== GraphicsInfo.Software
        anchors.centerIn: parent
        width: preview.width * 0.49
        height: preview.height * 0.73
        radius: Theme.settingsRadius
        color: fluid ? "transparent" : BarTone.window
        border.width: fluid ? 0 : 1
        border.color: Options.blur ? Theme.outline : Theme.hairline

        Row {
            anchors.fill: parent
            anchors.margins: Theme.settingsTileGap
            spacing: Theme.settingsTileGap
            Column {
                width: parent.width * 0.28
                spacing: Theme.settingsButtonRadius
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        width: parent.width
                        height: Theme.settingsLinePad / 1.5
                        radius: height / 2
                        color: index === 0 ? Theme.dimmed : Theme.highlight
                    }
                }
            }
            Rectangle {
                width: parent.width * 0.72 - parent.spacing
                height: parent.height
                radius: Theme.settingsButtonRadius
                color: Theme.highlight
                Icon { anchors.centerIn: parent; path: Icons.sula; size: Theme.extraLargeIconSize }
            }
        }
    }
}
