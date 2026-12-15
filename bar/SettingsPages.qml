import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.common

// What the settings show: a column of icons, always in sight, and the page of the chosen one.
// A new category is one more entry in `pages`, with its component.
Item {
    id: settings
    readonly property int page: Settings.page
    property bool named: false   // with room, the icons have their names beside them
    readonly property int side: named ? Theme.settingsSidebar : Theme.settingsRail
    readonly property int entryWidth: side - 2 * rail.x

    readonly property var pages: [
        { name: "Appearance", icon: Icons.palette, content: appearance },
        { name: "Wallpaper", icon: Icons.image, content: wallpaper },
        { name: "Sound", icon: Icons.volumeUp, content: sound }
    ]
    readonly property int button: 36

    Rectangle {   // the chosen one; it slides from one to the next
        x: rail.x
        y: rail.y + spot.value
        width: settings.entryWidth
        height: settings.button
        radius: 7
        color: Theme.highlight
        Spring { id: spot; target: settings.page * (settings.button + rail.spacing) }
    }
    Column {
        id: rail
        x: (Theme.settingsRail - settings.button) / 2
        y: x
        spacing: 4
        Repeater {
            model: settings.pages
            Item {
                id: entry
                required property var modelData
                required property int index
                readonly property bool chosen: index === settings.page
                width: settings.entryWidth
                height: settings.button

                Rectangle {
                    anchors.fill: parent
                    radius: 7
                    color: Theme.highlight
                    opacity: glow.value
                    Spring { id: glow; target: mouse.containsMouse && !entry.chosen ? 1 : 0 }
                }
                Icon {
                    x: (settings.button - width) / 2
                    anchors.verticalCenter: parent.verticalCenter
                    path: entry.modelData.icon
                    color: entry.chosen ? Theme.text : Theme.dimmed
                    scale: push.factor
                }
                Label {
                    visible: settings.named
                    x: settings.button
                    height: parent.height
                    text: entry.modelData.name
                    color: entry.chosen ? Theme.text : Theme.dimmed
                }
                PressSpring { id: push; held: mouse.pressed; contentSize: Theme.iconSize; symbol: entry.modelData.icon }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        if (entry.chosen) return;
                        Cove.tap();
                        Settings.page = entry.index;
                    }
                }
            }
        }
    }
    Rectangle {
        x: settings.side
        width: 1
        height: parent.height
        color: Theme.hairline
    }

    // The new page comes from the side of the rail it is on.
    property int last: page
    property int way: 1
    onPageChanged: {
        way = page > last ? 1 : -1;
        last = page;
        turn.target = 0;
        turn.snap();
        turn.target = 1;
    }
    Spring { id: turn; target: 1 }

    Item {
        id: sheet
        x: settings.side + 1
        width: parent.width - x
        height: parent.height
        clip: true

        Flickable {
            anchors.fill: parent
            contentHeight: column.implicitHeight + 2 * column.y
            interactive: contentHeight > height
            boundsBehavior: Flickable.StopAtBounds
            opacity: Math.max(0, Math.min(1, turn.value))

            Column {
                id: column
                x: 16
                y: rail.y
                width: sheet.width - 2 * x
                spacing: Theme.sectionGap / 2
                transform: Translate { y: (1 - turn.value) * settings.way * Theme.menuRowHeight }

                Label {   // level with the first icon of the rail
                    height: settings.button
                    text: settings.pages[settings.page].name
                    font.pixelSize: Theme.largeFontSize
                    font.weight: Theme.strongWeight
                }
                Loader {
                    width: parent.width
                    sourceComponent: settings.pages[settings.page].content
                }
            }
        }
    }

    component Toggle: MenuRow {
        id: toggle
        property bool on: false
        tapSound: false
        Switch {
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            on: toggle.on
        }
    }
    component Page: ColumnLayout { spacing: 4 }

    Component {
        id: appearance
        Page {
            Choice {
                text: "Colour"
                options: [{ value: "graphite", name: "Graphite" }, { value: "slate", name: "Slate" }, { value: "wallpaper", name: "Wallpaper" }]
                value: Options.tone
                onChosen: value => Options.set("tone", value)
            }
            RowLayout {
                spacing: 10
                Layout.preferredHeight: Theme.menuRowHeight
                Label { text: "Transparency"; Layout.rightMargin: 6 }
                Slider {
                    Layout.fillWidth: true
                    function whole(value) { return value < 0.03 ? 0 : value > 0.97 ? 1 : Math.round(value * 100) / 100; }   // the ends are easy to hit
                    value: Options.transparency
                    onMoved: at => {
                        const value = whole(at);
                        if (value === Options.transparency) return;
                        Options.show("transparency", value);
                        Cove.level();
                    }
                    onSettled: at => Options.set("transparency", whole(at))
                }
                Label {
                    text: Math.round(Options.transparency * 100)
                    color: Theme.dimmed
                    horizontalAlignment: Text.AlignRight
                    Layout.preferredWidth: 26
                }
            }
            Toggle {
                text: "Blur"
                enabled: Options.transparency > 0   // solid, there is nothing to blur
                color: enabled ? Theme.text : Theme.disabled
                on: Options.blur && enabled
                onChosen: {
                    Cove.toggle(!on);
                    Options.set("blur", !on);
                }
            }
            Choice {
                Layout.topMargin: Theme.sectionGap
                text: "Dock background"
                options: [{ value: "none", name: "None" }, { value: "wallpaper", name: "Wallpaper" }]
                value: Options.dock
                onChosen: value => Options.set("dock", value)
            }
            Choice {
                text: "Window switcher"
                options: [{ value: "none", name: "None" }, { value: "glass", name: "Glass" }]
                value: Options.switcher
                onChosen: value => Options.set("switcher", value)
            }
            Choice {
                Layout.topMargin: Theme.sectionGap
                text: "Settings"
                options: [{ value: "side", name: "Side panel" }, { value: "window", name: "Window" }]
                value: Options.settings
                onChosen: value => Options.set("settings", value)
            }
            Toggle {
                Layout.topMargin: Theme.sectionGap
                text: "Show the artist in the bar"
                on: MediaOptions.showArtist
                onChosen: {
                    Cove.toggle(!on);
                    MediaOptions.set("showArtist", !on);
                }
            }
        }
    }
    Component {
        id: wallpaper
        Page {
            FileView {   // without it, no colours to follow
                id: matugen
                path: Quickshell.env("HOME") + "/.config/matugen/config.toml"
                blockLoading: true
                printErrors: false
            }
            MenuRow {
                text: "Change wallpaper"
                arrow: true
                onChosen: Wallpapers.toggle()
            }
            Toggle {
                Layout.topMargin: Theme.sectionGap
                text: "Fade to a new wallpaper"
                on: WallpaperFile.transition !== "none"
                onChosen: {
                    Cove.toggle(!on);
                    WallpaperFile.setOption("transition", on ? "none" : "fade");
                }
            }
            Toggle {
                visible: matugen.loaded
                text: "Apps follow its colours"
                on: WallpaperFile.colors
                onChosen: {
                    Cove.toggle(!on);
                    WallpaperFile.setOption("colors", !on);
                }
            }
        }
    }
    Component {
        id: sound
        Page {
            Toggle {
                text: "Interface sounds"
                enabled: Cove.allowed
                on: Cove.enabled
                onChosen: {   // heard both ways: the last sound before they go
                    const turnOn = !on;   // `on` follows the option
                    if (!turnOn) Cove.toggle(false);
                    Options.set("sounds", turnOn);
                    if (turnOn) Cove.toggle(true);
                }
            }
        }
    }
}
