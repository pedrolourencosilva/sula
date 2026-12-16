import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Io
import qs.common

// What the settings show: the main menu, a block per page, and the page that a block grows into.
// The space between sections is what tells them apart: no lines, no boxes around them.
// A new page is one more entry in `pages` and in `states`, with its component.
Item {
    id: settings
    property bool named: false   // in a window: room for multiple columns
    property real outputScale: Screen.devicePixelRatio
    signal closed()              // its cross; the panel has none

    readonly property var pages: [
        { name: "Appearance", icon: Icons.palette, content: appearance, picture: true },
        { name: "Wallpaper", icon: Icons.image, content: wallpaper, picture: true },
        { name: "Sound", icon: Icons.volumeUp, content: sound, picture: false }
    ]
    readonly property var states: [
        ({ graphite: "Graphite", slate: "Slate", wallpaper: "Wallpaper" }[Options.tone] ?? "Graphite")
            + (Options.transparency === 0 ? ", solid" : Options.blur ? " glass, with blur" : " glass, no blur"),
        WallpaperFile.transition === "none" ? "No fade" : "With a fade",
        Cove.enabled ? "Interface sounds on" : "Interface sounds off"
    ]

    // What the search finds: the pages and what is in them, by the name written there.
    readonly property var findable: {
        const list = pages.map((p, i) => ({ id: p.name, name: p.name, page: i, icon: p.icon, genericName: "", keywords: [] }));
        const add = (page, name, words) => list.push({ id: name, name: name, page: page, icon: pages[page].icon, genericName: pages[page].name, keywords: words.split(" ") });
        add(0, "Glass colour", "color graphite slate tone theme tint bar menus");
        add(0, "Transparency", "opacity solid clear see through glass");
        add(0, "Dock", "icons glass tall shelf background");
        add(0, "Window switcher", "alt tab super windows icons glass tall shelf background");
        add(0, "Open settings as", "side panel window");
        add(0, "Liquid bar and menus", "glass bend transparent");
        add(0, "Light mode", "white bright day dark glass bar menus");
        add(0, "Blur", "glass soft background");
        add(0, "Artist in the bar", "music song media player");
        add(1, "Change wallpaper", "background image picture");
        add(1, "Fade", "transition animation background");
        if (matugen.loaded) add(1, "Colours in the apps", "colors matugen theme follow");
        add(2, "Interface sounds", "audio volume clicks mute cove");
        return list;
    }
    FileView {   // without it, the apps have no colours to follow
        id: matugen
        path: Quickshell.env("HOME") + "/.config/matugen/config.toml"
        blockLoading: true
        printErrors: false
    }
    // What was searched for stays lit for a moment, in its page, and is brought into sight.
    property string found: ""
    Timer { id: forget; interval: Theme.settingsFound; onTriggered: settings.found = "" }
    function go(entry) {
        found = entry.genericName === "" ? "" : entry.name;
        forget.restart();
        Settings.page = entry.page;
    }
    component Found: Rectangle {   // behind what it is in
        z: -1
        anchors { fill: parent; margins: -12 }
        radius: Theme.menuRadius
        color: Theme.settingsTileColor
        opacity: Math.max(0, Math.min(1, light.value))
        Spring { id: light; target: settings.found !== "" && settings.found === parent.text ? 1 : 0 }
    }

    readonly property int margin: named ? Theme.settingsWindowMargin : Theme.settingsMargin
    readonly property int gap: Theme.settingsTileGap
    readonly property int titleY: 14
    readonly property int titleHeight: 34
    readonly property real hero: Math.round(Math.min(named ? Theme.settingsWindowHero : Theme.settingsHero, height * 0.4))

    // The page in sight, kept while it goes back into its block.
    property int shown: Math.max(0, Settings.page)
    Connections {
        target: Settings
        function onPageChanged() {
            if (Settings.page < 0) { grow.target = 0; return; }
            if (settings.shown !== Settings.page && grow.value > 0) { grow.target = 0; grow.snap(); }
            settings.shown = Settings.page;
            settings.visited = true;
            grow.target = 1;
        }
    }
    Spring { id: grow; Component.onCompleted: { if (Settings.page >= 0) { target = 1; snap(); } } }
    readonly property real grown: Math.max(0, Math.min(1, grow.value))
    readonly property rect from: place(shown)
    function between(a, b) { return a + (b - a) * grown; }

    Component.onCompleted: WallpaperTint.viewers++   // to show its colour among the others
    Component.onDestruction: WallpaperTint.viewers--

    // The picture takes two columns. In a window the other pages fill the space beside it first.
    readonly property int blocksY: titleY + titleHeight + 10
    readonly property int pageColumns: named ? Math.max(2, Math.floor(2 * width / Theme.settingsWindowWidth)) : 1
    readonly property int columns: named ? Math.min(pages.length + 1, pageColumns + 1) : 2
    readonly property int besideColumns: named ? columns - 2 : 0
    readonly property int besideCount: Math.min(pages.length - 1, 2 * besideColumns)
    readonly property int extraRows: Math.ceil((pages.length - 1 - besideCount) / columns)
    readonly property real cell: (width - 2 * margin - gap * (columns - 1)) / columns
    readonly property real blockHeight: named ? Math.max(0, (height - blocksY - margin - gap * (1 + extraRows)) / (2 + extraRows)) : Theme.settingsTile
    readonly property real pictureHeight: named ? 2 * blockHeight + gap : Math.round((2 * cell + gap) * 0.6)
    function place(index) {
        if (index === 0) return Qt.rect(margin, blocksY, 2 * cell + gap, pictureHeight);
        const n = index - 1;
        if (n < besideCount) {
            const column = 2 + n % besideColumns;
            const y = Math.floor(n / besideColumns) * (blockHeight + gap);
            return Qt.rect(margin + column * (cell + gap), blocksY + y, cell, besideCount <= besideColumns ? pictureHeight : blockHeight);
        }
        const below = n - besideCount;
        const y = pictureHeight + gap + Math.floor(below / columns) * (blockHeight + gap);
        return Qt.rect(margin + below % columns * (cell + gap), blocksY + y, cell, blockHeight);
    }

    // One picture for all: the block of Appearance becomes the top of its page, and of the one of the
    // wallpaper, where the desktop on it goes away.
    PictureFade {
        readonly property rect block: settings.place(0)
        readonly property bool kept: settings.pages[settings.shown].picture
        readonly property real way: kept ? settings.grown : 0
        function to(a, b) { return a + (b - a) * way; }
        x: to(block.x, 0)
        y: to(block.y, 0)
        width: to(block.width, settings.width)
        height: to(block.height, settings.hero)
        radius: to(Theme.menuRadius, 0)
        strength: way
        rasterDensity: settings.scale > 1 ? settings.scale * settings.outputScale : 0
        opacity: (kept ? 1 : home.opacity) * (1 - search.shown)
        visible: opacity > 0
        Miniature {
            id: desktop
            anchors.fill: parent
            wallpaperPixels: settings.width * settings.scale * settings.outputScale
            lift: 62
            furnished: settings.shown === 1 ? Math.max(0, 1 - 2 * settings.grown) : 1
            inset: settings.named ? parent.way * 48 : 0   // beside the cross
            start: settings.named ? parent.to(18, settings.margin) : 3 * unit   // in line with the text under it
        }
    }

    Item {
        id: home
        anchors.fill: parent
        opacity: Math.max(0, 1 - 2 * settings.grown)
        visible: opacity > 0
        enabled: Settings.page < 0

        Label {
            x: settings.margin
            y: settings.titleY
            height: settings.titleHeight
            text: AppNames.settingsName
            font.pixelSize: Theme.largeFontSize
            font.weight: Theme.strongWeight
        }
        SettingsSearch {
            id: search
            anchors.fill: parent
            entries: settings.findable
            active: Settings.page < 0
            margin: settings.margin
            listY: settings.blocksY
            field { x: search.width - search.margin - search.field.width - (settings.named ? cross.width + 18 : 0); y: settings.titleY }
            onChosen: entry => settings.go(entry)
        }
        Repeater {
            model: settings.pages
            Rectangle {
                id: block
                required property var modelData
                required property int index
                readonly property rect spot: settings.place(index)
                readonly property bool pictured: index === 0
                x: spot.x
                y: spot.y
                width: spot.width
                height: spot.height
                radius: Theme.menuRadius
                // Until the picture is there, its block is as the others.
                color: pictured ? Qt.alpha(Theme.settingsTileColor, Theme.settingsTileColor.a * (1 - desktop.arrived)) : Theme.settingsTileColor
                opacity: 1 - search.shown
                visible: opacity > 0
                enabled: !search.searching

                Rectangle {   // so that its name reads over the picture
                    visible: block.pictured
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                    height: 96
                    bottomLeftRadius: block.radius
                    bottomRightRadius: block.radius
                    gradient: Gradient {
                        GradientStop { position: 0; color: "transparent" }
                        GradientStop { position: 0.75; color: Qt.alpha(BarTone.color, Theme.menuGlass.a) }
                    }
                }
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: block.pictured ? Ink.of(this).hairline : Ink.of(this).highlight
                    opacity: glow.value
                    Spring { id: glow; target: mouse.containsMouse ? 1 : 0 }
                }
                Icon {
                    visible: !block.pictured
                    x: 18
                    y: 18
                    path: block.modelData.icon
                    size: Theme.largeIconSize
                    scale: push.factor
                }
                Column {
                    anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 18; rightMargin: 8; bottomMargin: 16 }
                    spacing: 2
                    Label { width: parent.width; text: block.modelData.name; font.weight: Theme.strongWeight; elide: Text.ElideRight }
                    Label { width: parent.width; text: settings.states[block.index]; color: Ink.of(this).dimmed; elide: Text.ElideRight }
                }
                PressSpring { id: push; held: mouse.pressed; symbol: block.modelData.icon }
                MouseArea {
                    id: mouse
                    anchors.fill: parent
                    hoverEnabled: true
                    onClicked: {
                        Cove.tap();
                        Settings.page = block.index;
                    }
                }
            }
        }
    }

    Item {   // the page: the block, growing to all of the room
        visible: settings.grown > 0
        x: settings.between(settings.from.x, 0)
        y: settings.between(settings.from.y, 0)
        width: settings.between(settings.from.width, settings.width)
        height: settings.between(settings.from.height, settings.height)
        clip: true
        enabled: Settings.page >= 0

        Rectangle {
            visible: settings.shown !== 0
            anchors.fill: parent
            radius: Theme.menuRadius
            color: Theme.settingsTileColor
            opacity: 1 - settings.grown
        }
        Item {
            id: sheet
            readonly property var page: settings.pages[settings.shown]
            width: settings.width
            height: settings.height
            opacity: Math.max(0, Math.min(1, 2 * settings.grown - 0.6))

            Item {
                id: back
                x: settings.margin
                y: sheet.page.picture ? settings.hero - 30 : settings.titleY
                width: names.width
                height: settings.titleHeight
                Rectangle {
                    anchors { fill: parent; leftMargin: -10; rightMargin: -10 }
                    radius: Theme.settingsRadius
                    color: Ink.of(this).highlight
                    opacity: lit.value
                    Spring { id: lit; target: backMouse.containsMouse ? 1 : 0 }
                }
                Row {
                    id: names
                    height: parent.height
                    spacing: 10
                    scale: backPush.factor
                    Label { height: parent.height; text: "‹"; font.pixelSize: Theme.largeFontSize; font.weight: Theme.strongWeight; color: backMouse.containsMouse ? Ink.of(this).text : Ink.of(this).dimmed }
                    Label { height: parent.height; text: sheet.page.name; font.pixelSize: Theme.largeFontSize; font.weight: Theme.strongWeight }
                }
                PressSpring { id: backPush; held: backMouse.pressed; contentSize: names.width }
                MouseArea {
                    id: backMouse
                    anchors { fill: parent; leftMargin: -10; rightMargin: -10 }
                    hoverEnabled: true
                    onClicked: {
                        Cove.tap();
                        Settings.page = -1;
                    }
                }
            }
            Flickable {
                id: flick
                // To what was searched for, if it is out of sight.
                function reveal() {
                    const item = settings.found === "" ? null : Array.from(content.item?.children ?? []).find(c => c.text === settings.found || Array.from(c.children).some(d => d.text === settings.found));
                    if (!item || !interactive) return;
                    const end = content.y + item.y + item.height + content.y;
                    if (end <= contentY + height) return;
                    scroll.value = contentY;
                    scroll.target = Math.min(end, contentHeight) - height;
                }
                Spring { id: scroll; onValueChanged: if (running) flick.contentY = value }
                onMovementStarted: scroll.stop()
                Connections { target: settings; function onGrownChanged() { if (settings.grown === 1) flick.reveal(); } }
                y: back.y + back.height + 10
                width: parent.width
                height: parent.height - y
                contentHeight: content.height + 2 * content.y
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                clip: true
                Loader {
                    id: content
                    x: settings.margin
                    y: Theme.settingsGap / 2
                    width: parent.width - 2 * x
                    active: settings.grown > 0
                    sourceComponent: sheet.page.content
                }
            }
        }
    }

    Rectangle {   // under the cross, over a picture
        visible: settings.named && opacity > 0
        anchors { fill: cross; margins: -6 }
        radius: height / 2
        color: Theme.panel
        opacity: sheet.page.picture ? settings.grown : 0
    }
    CloseButton {
        id: cross
        anchors { right: parent.right; rightMargin: settings.margin - 6; verticalCenter: parent.top; verticalCenterOffset: settings.titleY + settings.titleHeight / 2 }
        visible: settings.named
        shown: settings.named
        onClicked: settings.closed()
    }

    // The side buttons of the mouse, as in a browser: back to the main menu, and again to the page left.
    property bool visited: false
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.BackButton | Qt.ForwardButton
        onPressed: mouse => {
            const back = mouse.button === Qt.BackButton;
            if (back && Settings.page < 0 && search.searching) search.clear();
            else if (back && Settings.page >= 0) Settings.page = -1;
            else if (!back && Settings.page < 0 && settings.visited) Settings.page = settings.shown;
            else return;
            Cove.tap();
        }
    }

    component Page: GridLayout {
        columns: settings.pageColumns
        columnSpacing: 2 * Theme.settingsMargin
        rowSpacing: Theme.settingsGap
    }
    component Title: Label { font.pixelSize: Theme.largeFontSize; font.weight: Theme.strongWeight }
    component Entry: Item {   // a name, a line about it and what is at the right; all of it is clicked
        id: entry
        property string text: ""
        property string note: ""
        default property alias end: end.data
        signal chosen()
        Layout.fillWidth: true
        Layout.preferredWidth: 1
        Layout.alignment: Qt.AlignTop
        implicitHeight: words.implicitHeight

        Rectangle {
            id: lit
            anchors { fill: parent; margins: -8; leftMargin: -10; rightMargin: -10 }
            radius: Theme.settingsRadius
            color: Ink.of(this).highlight
            opacity: glow.value
            transform: Scale { origin.y: lit.height / 2; yScale: push.factor }
            Spring { id: glow; target: mouse.containsMouse && entry.enabled || settings.found === entry.text ? 1 : 0 }
            PressSpring { id: push; held: mouse.pressed; heldScale: Theme.menuPressScale }
        }
        Column {
            id: words
            width: parent.width - end.width - 16
            spacing: 2
            Title { width: parent.width; text: entry.text; color: entry.enabled ? Ink.of(this).text : Ink.of(this).disabled; elide: Text.ElideRight }
            Label { width: parent.width; visible: text !== ""; text: entry.note; color: entry.enabled ? Ink.of(this).dimmed : Ink.of(this).disabled; elide: Text.ElideMiddle }
        }
        Item {
            id: end
            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
            width: childrenRect.width
            height: childrenRect.height
        }
        MouseArea {
            id: mouse
            anchors.fill: lit
            hoverEnabled: true
            onClicked: entry.chosen()
        }
    }
    component Toggle: Entry {
        id: toggle
        property bool on: false
        Switch { on: toggle.on }
    }
    component Plate: Rectangle {
        anchors.centerIn: parent
        radius: height * Theme.dockRadius / Theme.dockHeight   // as round as the dock
        color: Ink.of(this).highlight
        border { width: 1; color: Ink.of(this).outline }
    }

    Component {
        id: appearance
        Page {
            PictureChoice {
                text: "Glass colour"
                Found {}
                pictureHeight: Theme.settingsSwatch
                options: [
                    { value: "graphite", name: "Graphite", color: Theme.graphite },
                    { value: "slate", name: "Slate", color: Theme.slate },
                    { value: "wallpaper", name: "Wallpaper", color: WallpaperTint.known ? BarTone.tint(Theme.tintPopupLightness) : Theme.graphitePopup }
                ]
                value: Options.tone
                onChosen: value => Options.set("tone", value)
            }
            Item {
                property string text: "Transparency"
                Layout.fillWidth: true
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignTop
                implicitHeight: through.implicitHeight
                Found {}
                ColumnLayout {
                    id: through
                    width: parent.width
                    spacing: 10
                    RowLayout {
                        Title { text: "Transparency"; Layout.fillWidth: true }
                        Label { text: Math.round(Options.transparency * 100) + " %"; color: Ink.of(this).dimmed }
                    }
                    GlassSlider {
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
                }
            }
            AppBackground {
                text: "Dock"
                Found {}
                switcher: false
                value: Options.dock
                onChosen: value => Options.set("dock", value)
            }
            AppBackground {
                text: "Window switcher"
                Found {}
                switcher: true
                value: Options.switcher
                onChosen: value => Options.set("switcher", value)
            }
            PictureChoice {
                text: "Open settings as"
                Found {}
                options: [{ value: "side", name: "Side panel", art: sidePanel }, { value: "window", name: "Window", art: ownWindow }]
                value: Options.settings
                onChosen: value => Options.set("settings", value)
                Component { id: sidePanel; Item { Plate { anchors.verticalCenterOffset: 4; width: 60; height: 34; radius: 4; Rectangle { width: 18; height: parent.height; topLeftRadius: 4; bottomLeftRadius: 4; color: Ink.of(this).text } } } }
                Component { id: ownWindow; Item { Plate { anchors.verticalCenterOffset: 4; width: 60; height: 34; radius: 4; Rectangle { anchors.centerIn: parent; width: 30; height: 18; radius: 3; color: Ink.of(this).text } } } }
            }
            ColumnLayout {
                Layout.preferredWidth: 1
                Layout.alignment: Qt.AlignTop
                Layout.fillHeight: settings.named   // beside pictures: the last line ends where they do
                spacing: settings.named ? 0 : 20
                Toggle {
                    text: "Liquid bar and menus"
                    note: settings.named ? "" : "Their glass bends what is behind"
                    enabled: Options.transparency > 0
                    on: Options.liquid && enabled
                    onChosen: {
                        Cove.toggle(!on);
                        Options.set("liquid", !on);
                    }
                }
                Item { visible: settings.named; Layout.fillHeight: true }
                Toggle {
                    text: "Light mode"
                    note: settings.named ? "" : "The liquid glass gets light, with dark text"
                    enabled: Options.liquid && Options.transparency > 0
                    on: Options.light && enabled
                    onChosen: {
                        Cove.toggle(!on);
                        Options.set("light", !on);
                    }
                }
                Item { visible: settings.named; Layout.fillHeight: true }
                Toggle {
                    text: "Blur"
                    note: settings.named ? "" : "Softens what is behind the glass"
                    enabled: Options.transparency > 0   // solid, there is nothing to blur
                    on: Options.blur && enabled
                    onChosen: {
                        Cove.toggle(!on);
                        Options.set("blur", !on);
                    }
                }
                Item { visible: settings.named; Layout.fillHeight: true }
                Toggle {
                    text: "Artist in the bar"
                    note: settings.named ? "" : "After the name of the song"
                    on: MediaOptions.showArtist
                    onChosen: {
                        Cove.toggle(!on);
                        MediaOptions.set("showArtist", !on);
                    }
                }
            }
        }
    }
    Component {
        id: wallpaper
        Page {
            Entry {
                text: "Change wallpaper"
                note: WallpaperFile.path.split("/").pop()
                onChosen: Wallpapers.toggle()
                Label { text: "›"; font.pixelSize: Theme.largeFontSize; color: Ink.of(this).dimmed }
            }
            Toggle {
                text: "Fade"
                note: "From one wallpaper to the next"
                on: WallpaperFile.transition !== "none"
                onChosen: {
                    Cove.toggle(!on);
                    WallpaperFile.setOption("transition", on ? "none" : "fade");
                }
            }
            Toggle {
                visible: matugen.loaded
                text: "Colours in the apps"
                note: "They follow the wallpaper"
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
                note: "When something is clicked, opened or changed"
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
