import QtQuick
import qs.common
import qs.common.options
import qs.common.state
import qs.pieces

// The current wallpaper and settings surface, with a small drawing of the layout. Beside it the window of an app, while
// some take their colours from sula.
PictureFade {
    id: preview
    property bool known: true   // which apps there are has been read
    property bool apps: false
    onKnownChanged: if (known) Qt.callLater(() => beside.snap())
    Spring { id: beside; moves: true; target: preview.apps ? 1 : 0 }
    function between(alone, both) { return width * (alone + (both - alone) * beside.value); }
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
        x: preview.between(0.255, 0.515)
        anchors.verticalCenter: parent.verticalCenter
        width: preview.between(0.49, 0.42)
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
    Rectangle {   // the app: only its colours follow
        id: app
        readonly property string theme: Wallpapers.themes.current.theme ?? Options.material   // Liquid has none in the apps: Dark
        readonly property bool pale: theme === "light"
        readonly property color ink: inked.now
        BarTone.Tint { id: paint; to: app.pale ? Theme.paper : app.theme === "wallpaper" && WallpaperTint.known ? BarTone.tint(Theme.tintLightness) : Theme.dark }
        BarTone.Tint { id: inked; to: app.pale ? Theme.dark : Theme.paperPopup }
        x: preview.between(-0.42, 0.065)   // comes in from the side it stands on
        anchors.verticalCenter: parent.verticalCenter
        visible: beside.value > 0.001
        width: preview.width * 0.42
        height: panel.height
        radius: Theme.settingsRadius
        color: paint.now
        border.color: BarTone.hover(ink)
        Row {
            x: parent.width - width - Theme.settingsLinePad
            y: Theme.settingsLinePad
            spacing: Theme.settingsButtonRadius / 2
            Repeater {
                model: 3
                Rectangle { width: Theme.settingsLinePad / 1.5; height: width; radius: height / 2; color: Qt.alpha(app.ink, Theme.dimmedAtRest.a) }
            }
        }
        Column {
            x: Theme.settingsLinePad
            y: Theme.settingsLinePad
            spacing: Theme.settingsButtonRadius
            Repeater {
                model: [0.34, 0.8, 0.7, 0.5]
                Rectangle {
                    required property int index
                    required property real modelData
                    width: app.width * modelData
                    height: Theme.settingsLinePad / 1.5
                    radius: height / 2
                    color: index === 0 ? Qt.alpha(app.ink, Theme.dimmedAtRest.a) : BarTone.hover(app.ink)
                }
            }
        }
    }
}
