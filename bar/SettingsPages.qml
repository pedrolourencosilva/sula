import QtQuick
import Quickshell
import Quickshell.Io
import qs.common

// What the settings show: a header that never moves (title or "‹ page", search, cross), the main
// menu under it, a block per page, and the page that a block grows into. Design: .claude/docs/settings.md.
// A new page is one more entry in `pages`, with its component (bar/Page*.qml) and its lines in `findable`.
Item {
    id: settings
    property bool named: false   // in a window: room for multiple columns
    property real outputScale: Screen.devicePixelRatio
    signal closed()              // its cross; the panel has none

    readonly property var pages: [
        { name: "Appearance", icon: Icons.palette, content: appearance, picture: true },
        { name: "General", icon: Icons.tune, content: general, picture: false },
        { name: "Accessibility", icon: Icons.eye, content: pending, picture: false },
        { name: "Bar & dock", icon: Icons.widgets, content: barDock, picture: true },
        { name: "Displays", icon: Icons.computer, content: pending, picture: false },
        { name: "Wallpaper", icon: Icons.image, content: wallpaper, picture: true },
        { name: "Notifications", icon: Icons.bell, content: pending, picture: false },
        { name: "Sound", icon: Icons.volumeUp, content: sound, picture: false },
        { name: "Power & lock", icon: Icons.lock, content: pending, picture: false },
        { name: "Keyboard & mouse", icon: Icons.keyboard, content: pending, picture: false }
    ]
    // Under each name on the main menu, on every block: what is chosen where there is something to
    // say, else what the page holds.
    readonly property var states: [
        (Options.liquid ? "Liquid glass" : Options.tone === "wallpaper" ? "Wallpaper" : "Dark")
            + (Options.transparency === 0 ? ", solid" : Options.liquid ? "" : ", see-through"),
        "Apps, data and system",
        "Motion, contrast and size",
        "Modules and dock",
        Quickshell.screens.length === 1 ? "1 screen" : Quickshell.screens.length + " screens",
        WallpaperFile.transition === "none" ? "No fade" : "With a fade",
        "Under the bar, right",
        Cove.enabled ? "Sounds on" : "Sounds off",
        "Lock, sleep and battery",
        "Layouts, shortcuts and mouse"
    ]

    // What the search finds: the pages and what is in them, by the name written there.
    readonly property var findable: {
        const list = pages.map((p, i) => ({ id: p.name, name: p.name, page: i, icon: p.icon, genericName: "", keywords: [] }));
        const add = (page, name, words) => list.push({ id: name, name: name, page: page, icon: pages[page].icon, genericName: pages[page].name, keywords: words.split(" ") });
        add(0, "Material", "color colour liquid glass dark solid tone theme tint bar menus dock");
        add(0, "Transparency", "opacity solid clear see through glass");
        add(0, "Blur", "glass soft background");
        add(1, "Open settings as", "side panel window menu");
        add(3, "Dock", "icons glass tall shelf background");
        add(3, "Window switcher", "alt tab super windows icons glass tall shelf background");
        add(3, "Artist in the bar", "music song media player");
        add(5, "Change wallpaper", "background image picture");
        add(5, "Fade", "transition animation background");
        if (followsColors) add(5, "Colours in the apps", "colors matugen theme follow");
        add(7, "Interface sounds", "audio volume clicks mute cove");
        return list;
    }
    readonly property bool followsColors: matugen.loaded
    FileView {   // without it, the apps have no colours to follow
        id: matugen
        path: Quickshell.env("HOME") + "/.config/matugen/config.toml"
        blockLoading: true
        printErrors: false
    }

    // What was searched for stays lit for a moment, in its page, and is brought into sight.
    property string found: ""
    property Item wanted: null   // the line of it, until the page has grown to show it
    Timer { id: forget; interval: Theme.settingsFound; onTriggered: settings.found = "" }
    function go(entry) {
        found = entry.genericName === "" ? "" : entry.name;
        forget.restart();
        search.clear();
        Settings.page = entry.page;
    }
    function reveal(item) { wanted = item; if (grow.value >= 0.999) flick.reveal(); }

    // Escape puts away what is out, one thing at a time; false when there is nothing of ours to put away.
    function dismiss() {
        if (!search.searching) return false;
        search.clear();
        return true;
    }

    readonly property int margin: named ? Theme.settingsWindowMargin : Theme.settingsMargin
    readonly property int gap: Theme.settingsTileGap
    readonly property int titleY: 14
    readonly property int titleHeight: 34
    readonly property int blocksY: titleY + titleHeight + 10

    // The page in sight, kept while it goes back into its block.
    property int shown: Math.max(0, Settings.page)
    Connections {
        target: Settings
        function onPageChanged() {
            settings.wanted = null;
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

    // The main menu: Appearance is two columns wide and as high as what stacks at its right, three
    // blocks in a window; the others go under them.
    readonly property int stacked: named ? 3 : 0
    readonly property int columns: named ? 3 : 2
    readonly property int extraRows: Math.ceil((pages.length - 1 - stacked) / columns)
    readonly property real cell: (width - 2 * margin - gap * (columns - 1)) / columns
    // In the panel the blocks give way on a low screen, so that none is cut.
    readonly property real blockHeight: named ? Math.max(0, (height - blocksY - margin - gap * (stacked - 1 + extraRows)) / (stacked + extraRows))
        : Math.min(Theme.settingsTile, (height - blocksY - margin - pictureHeight - gap * extraRows) / extraRows)
    readonly property real pictureHeight: named ? stacked * blockHeight + (stacked - 1) * gap : Math.round((2 * cell + gap) * 0.6)
    function place(index) {
        if (index === 0) return Qt.rect(margin, blocksY, 2 * cell + gap, pictureHeight);
        const n = index - 1;
        if (n < stacked) return Qt.rect(margin + 2 * (cell + gap), blocksY + n * (blockHeight + gap), cell, blockHeight);
        const below = n - stacked;
        const y = pictureHeight + gap + Math.floor(below / columns) * (blockHeight + gap);
        return Qt.rect(margin + below % columns * (cell + gap), blocksY + y, cell, blockHeight);
    }

    component Face: Item {   // what is on a block: its icon at the top, its name and value at the bottom
        property int index
        property real push: 1
        property bool iconless: false
        Icon {
            visible: !parent.iconless
            x: 18
            y: 18
            path: settings.pages[parent.index].icon
            size: Theme.largeIconSize
            scale: parent.push
        }
        Column {
            anchors { left: parent.left; right: parent.right; bottom: parent.bottom; leftMargin: 18; rightMargin: 8; bottomMargin: 16 }
            spacing: 2
            Label { width: parent.width; text: settings.pages[parent.parent.index].name; font.weight: Theme.strongWeight; elide: Text.ElideRight }
            Label { width: parent.width; visible: text !== ""; text: settings.states[parent.parent.index]; color: Theme.dimmed; elide: Text.ElideRight }
        }
    }

    // One picture for all: the block of Appearance becomes the card at the top of its page, and of the
    // others with one. On the wallpaper's page what is on the desktop goes away.
    property real heroLit: 0
    PictureFade {
        readonly property rect block: settings.place(0)
        readonly property bool kept: settings.pages[settings.shown].picture
        readonly property real way: kept ? settings.grown : 0
        function to(a, b) { return a + (b - a) * way; }
        x: to(block.x, settings.margin)
        y: to(block.y, settings.blocksY)
        width: to(block.width, settings.width - 2 * settings.margin)
        height: to(block.height, Theme.settingsBanner)
        radius: Theme.menuRadius
        strength: 0
        rasterDensity: settings.scale > 1 ? settings.scale * settings.outputScale : 0
        opacity: (kept ? 1 : home.opacity) * (1 - search.shown)
        visible: opacity > 0
        z: kept && settings.grown > 0 ? 0.5 : 0
        Miniature {
            id: desktop
            anchors.fill: parent
            wallpaperPixels: settings.width * settings.scale * settings.outputScale
            lift: 62
            furnished: settings.pages[settings.shown].name === "Wallpaper" ? Math.max(0, 1 - 2 * settings.grown) : 1
            inset: 0
            start: settings.named ? 18 : 3 * unit   // in line with the text under it
        }
        Item {   // the name of Appearance goes with the picture
            anchors.fill: parent
            opacity: Math.max(0, 1 - 2 * settings.grown)
            Rectangle {   // so that its name reads over the picture
                anchors { left: parent.left; right: parent.right; bottom: parent.bottom }
                height: 96
                gradient: Gradient {
                    GradientStop { position: 0; color: "transparent" }
                    GradientStop { position: 0.75; color: Qt.alpha(BarTone.color, Theme.menuGlass.a) }
                }
            }
            Rectangle { anchors.fill: parent; color: Theme.hairline; opacity: settings.heroLit }
            Face { anchors.fill: parent; index: 0; iconless: true }
        }
    }

    Item {
        id: home
        anchors.fill: parent
        opacity: 1 - settings.grown
        visible: opacity > 0
        enabled: Settings.page < 0

        Label {
            x: settings.margin
            y: settings.titleY
            height: settings.titleHeight
            opacity: Math.max(0, 1 - 2 * settings.grown) / Math.max(0.001, home.opacity)
            text: AppNames.settingsName
            font.pixelSize: Theme.largeFontSize
            font.weight: Theme.strongWeight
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
                // While its page is out, the block is that page: not drawn twice.
                opacity: index > 0 && index === settings.shown && settings.grown > 0 ? 0 : 1 - search.shown
                visible: opacity > 0
                enabled: !search.searching

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: Theme.highlight
                    opacity: block.pictured ? 0 : glow.value
                    Spring { id: glow; target: mouse.containsMouse ? 1 : 0; onValueChanged: if (block.pictured) settings.heroLit = value }
                }
                Face { visible: !block.pictured; anchors.fill: parent; index: block.index; push: push.factor }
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

    Item {   // the page: the block, growing to all of the room under the header
        visible: settings.grown > 0
        x: settings.between(settings.from.x, 0)
        y: settings.between(settings.from.y, settings.blocksY)
        width: settings.between(settings.from.width, settings.width)
        height: settings.between(settings.from.height, settings.height - settings.blocksY)
        clip: true
        enabled: Settings.page >= 0 && !search.searching

        Rectangle {   // solid on the way, so the others do not show through it
            anchors.fill: parent
            radius: Theme.menuRadius
            color: Qt.alpha(BarTone.window, 1)
            opacity: Math.min(1, 4 * (1 - settings.grown), settings.shown === 0 ? 3 * settings.grown : 1) * (1 - search.shown)
        }
        Rectangle {
            anchors.fill: parent
            radius: Theme.menuRadius
            color: Theme.settingsTileColor
            opacity: settings.shown === 0 ? 0 : 1 - settings.grown
        }
        Face {   // on the way back it takes the face of its block
            visible: settings.shown !== 0
            anchors.fill: parent
            index: settings.shown
            opacity: Math.max(0, 1 - 2 * settings.grown)
        }
        Item {
            id: sheet
            readonly property var page: settings.pages[settings.shown]
            width: settings.width
            height: settings.height - settings.blocksY
            opacity: Math.max(0, Math.min(1, 2 * settings.grown - 0.6)) * (1 - search.shown)

            Flickable {
                id: flick
                // To what was searched for, if it is out of sight.
                function reveal() {
                    const item = settings.wanted;
                    if (!item || !content.item || !interactive) return;
                    const end = item.mapToItem(contentItem, 0, 0).y + item.height + Theme.settingsGap;
                    if (end <= contentY + height) return;
                    scroll.value = contentY;
                    scroll.target = Math.min(end, contentHeight) - height;
                }
                Spring { id: scroll; onValueChanged: if (running) flick.contentY = value }
                onMovementStarted: scroll.stop()
                Connections { target: settings; function onGrownChanged() { if (settings.grown === 1) flick.reveal(); } }
                y: sheet.page.picture ? Theme.settingsBanner : 0
                width: parent.width
                height: parent.height - y
                contentHeight: content.height + content.y + Theme.settingsGap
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
                    onLoaded: flick.contentY = 0
                }
            }
        }
    }

    SettingsSearch {
        id: search
        z: 5
        anchors.fill: parent
        entries: settings.findable
        active: true
        margin: settings.margin
        listY: settings.blocksY
        field { x: search.width - search.margin - search.field.width - (settings.named ? cross.width + 18 : 0); y: settings.titleY }
        onChosen: entry => settings.go(entry)
    }

    Item {
        id: back
        x: settings.margin
        y: settings.titleY
        opacity: Math.max(0, 2 * settings.grown - 1)
        visible: opacity > 0
        enabled: Settings.page >= 0
        width: names.width
        height: settings.titleHeight
        Rectangle {
            anchors { fill: parent; leftMargin: -10; rightMargin: -10 }
            radius: Theme.settingsRadius
            color: Theme.highlight
            opacity: lit.value
            Spring { id: lit; target: backMouse.containsMouse ? 1 : 0 }
        }
        Row {
            id: names
            height: parent.height
            spacing: 10
            scale: backPush.factor
            Label { height: parent.height; text: "‹"; font.pixelSize: Theme.largeFontSize; font.weight: Theme.strongWeight; color: backMouse.containsMouse ? Theme.text : Theme.dimmed }
            Label { height: parent.height; text: sheet.page.name; font.pixelSize: Theme.largeFontSize; font.weight: Theme.strongWeight }
        }
        PressSpring { id: backPush; held: backMouse.pressed; contentSize: names.width }
        MouseArea {
            id: backMouse
            anchors { fill: parent; leftMargin: -10; rightMargin: -10 }
            hoverEnabled: true
            onClicked: {
                Cove.tap();
                search.clear();
                Settings.page = -1;
            }
        }
    }
    CloseButton {
        id: cross
        z: 6
        anchors { right: parent.right; rightMargin: settings.margin - 6; verticalCenter: parent.top; verticalCenterOffset: settings.titleY + settings.titleHeight / 2 }
        visible: settings.named
        shown: settings.named
        onClicked: settings.closed()
    }

    // The side buttons of the mouse, as in a browser: back to the main menu, and again to the page left.
    property bool visited: false
    MouseArea {
        anchors.fill: parent
        z: 10
        acceptedButtons: Qt.BackButton | Qt.ForwardButton
        onPressed: mouse => {
            const back = mouse.button === Qt.BackButton;
            if (back && search.searching) search.clear();
            else if (back && Settings.page >= 0) Settings.page = -1;
            else if (!back && Settings.page < 0 && settings.visited) Settings.page = settings.shown;
            else return;
            Cove.tap();
        }
    }

    Component { id: appearance; PageAppearance { view: settings } }
    Component { id: general; PageGeneral { view: settings } }
    Component { id: barDock; PageBarDock { view: settings } }
    Component { id: wallpaper; PageWallpaper { view: settings } }
    Component { id: sound; PageSound { view: settings } }
    Component { id: pending; PagePending {} }
}
