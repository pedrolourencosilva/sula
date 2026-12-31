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
            plates: panel.plated ? [Qt.vector4d(panel.x, panel.x + panel.cut, 0, panel.height), Qt.vector4d(panel.x + panel.cut + panel.gap, panel.x + panel.width, 0, panel.height)] : []
        }
    }
    Rectangle {
        id: panel
        readonly property bool plated: Place.apart > 0.5   // off the bar, the side and the page are plates of their own (SettingsPages)
        readonly property real gap: Theme.settingsButtonRadius / 2
        readonly property real cut: Theme.settingsTileGap * 1.5 + side.width - gap / 2
        readonly property bool fluid: Options.liquid && GraphicsInfo.api !== GraphicsInfo.Software
        x: preview.between(0.255, 0.515)
        anchors.verticalCenter: parent.verticalCenter
        width: preview.between(0.49, 0.42)
        height: preview.height * 0.73
        radius: Theme.settingsRadius
        color: fluid || plated ? "transparent" : BarTone.window
        border.width: fluid || plated ? 0 : 1
        border.color: Options.blur ? Theme.outline : Theme.hairline

        Repeater {
            model: panel.plated && !panel.fluid ? 2 : 0
            Rectangle {
                required property int index
                x: index * (panel.cut + panel.gap)
                width: index === 0 ? panel.cut : panel.width - x
                height: panel.height
                radius: panel.radius
                color: BarTone.window
                border.color: panel.border.color
            }
        }
        Row {
            anchors.fill: parent
            anchors.margins: Theme.settingsTileGap
            spacing: Theme.settingsTileGap
            Column {
                id: side
                width: parent.width * 0.28
                spacing: Theme.settingsButtonRadius
                Repeater {
                    model: 4
                    Rectangle {
                        required property int index
                        width: parent.width - (panel.plated ? (Theme.settingsTileGap + panel.gap) / 2 : 0)   // as far from both sides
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
                color: panel.plated ? "transparent" : Theme.highlight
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
