import QtQuick
import qs.common

// The current wallpaper and settings surface, with a small drawing of the layout.
PictureFade {
    id: preview
    required property real density
    height: Theme.settingsMaterial
    radius: Theme.settingsRadius
    strength: 0

    Rectangle { anchors.fill: parent; color: BarTone.color }
    WallpaperPicture {
        anchors.fill: parent
        sourceSize.width: Math.ceil(preview.width * preview.density)
    }
    Rectangle {
        anchors.centerIn: parent
        width: preview.width * 0.49
        height: preview.height * 0.73
        radius: Theme.settingsRadius
        color: BarTone.window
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
