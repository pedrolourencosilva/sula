import QtQuick
import QtQuick.Effects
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

    // Under each name on the main menu goes what the page holds (`note`), never what is chosen in it.
    readonly property var pages: [
        { name: "Appearance", note: "Material, glass and text", icon: Icons.palette, content: appearance, picture: true },
        { name: "General", note: "Apps, data and system", icon: Icons.tune, content: general, picture: false },
        { name: "Accessibility", note: "Motion, contrast and size", icon: Icons.eye, content: accessibility, picture: false },
        { name: "Bar & dock", note: "Modules and dock", icon: Icons.widgets, content: barDock, picture: true },
        { name: "Displays", note: "Screens and night light", icon: Icons.computer, content: displays, picture: false },
        { name: "Wallpaper", note: "Background and colours", icon: Icons.image, content: wallpaper, picture: true },
        { name: "Notifications", note: "Popups and quiet", icon: Icons.bell, content: notifications, picture: false },
        { name: "Sound", note: "Devices and sounds", icon: Icons.volumeUp, content: sound, picture: false },
        { name: "Power & lock", note: "Lock, sleep and battery", icon: Icons.lock, content: power, picture: false },
        { name: "Keyboard & mouse", note: "Layouts, shortcuts and mouse", icon: Icons.keyboard, content: input, picture: false }
    ]
    // What the search finds: the pages and what is in them, by the name written there. A line with the
    // same name as another has its own `key`, given here after its words.
    readonly property var findable: {
        const list = pages.map((p, i) => ({ id: p.name, name: p.name, page: i, icon: p.icon, genericName: "", keywords: [] }));
        const add = (page, section, name, icon, words, key) => list.push({ id: key ?? name, name: name, page: page, icon: icon,
            genericName: section ? pages[page].name + " · " + section : pages[page].name, keywords: words.split(" ") });
        add(0, "", "Material", Icons.palette, "color colour liquid glass dark solid tone theme tint");
        add(0, "Bar and menus", "Transparency", Icons.eye, "opacity solid clear see through glass");
        add(0, "Bar and menus", "Blur", Icons.apps, "glass soft background");
        add(0, "App windows", "Transparency", Icons.eye, "opacity windows see through", "Window transparency");
        add(0, "App windows", "Blur", Icons.apps, "windows soft background", "Window blur");
        add(0, "Text", "Font", Icons.text, "type letters family");
        add(1, "Apps", "Default apps", Icons.apps, "browser files terminal images video text");
        add(1, "Apps", "Start with the session", Icons.play, "autostart login startup");
        add(1, "Apps", "Language and region", Icons.globe, "locale week dates");
        add(1, "Apps", "About", Icons.computer, "version kernel graphics");
        add(1, "", "Open settings as", Icons.tune, "window menu");
        add(1, "Update", "Update Kyma", Icons.bolt, "install version new check");
        add(1, "Data", "Calendars", Icons.calculate, "events agenda ical");
        add(1, "Data", "Screenshots folder", Icons.folder, "captures pictures");
        add(1, "Data", "Clear the clipboard", Icons.clear, "history delete copy");
        add(1, "Data", "Keep clipboard history", Icons.file, "copy paste");
        add(2, "", "Text size", Icons.text, "large small font");
        add(2, "", "Pointer", Icons.mouse, "cursor size");
        add(2, "Effects", "Reduce motion", Icons.play, "animations");
        add(2, "Effects", "Reduce transparency", Icons.eye, "solid glass");
        add(2, "Effects", "Increase contrast", Icons.brightness, "text edges");
        add(3, "", "Edit bar", Icons.tune, "modules pieces move");
        add(3, "Dock", "Dock background", Icons.widgets, "icons glass tall shelf", "Dock background");
        add(3, "Dock", "Open on a free screen", Icons.eye, "dock show hide");
        add(3, "", "Switcher background", Icons.apps, "window switcher alt tab super");
        add(4, "Arrangement", "Mirror the laptop", Icons.devices, "monitor duplicate");
        add(4, "Arrangement", "Use this screen", Icons.power, "monitor off");
        add(4, "This screen", "Brightness", Icons.brightness, "light backlight");
        add(4, "This screen", "Resolution", Icons.computer, "pixels monitor");
        add(4, "This screen", "Refresh rate", Icons.speed, "hertz hz");
        add(4, "This screen", "Scale", Icons.search, "size zoom");
        add(4, "", "Rotation", Icons.devices, "portrait turn");
        add(4, "Night light", "Night light", Icons.sleep, "warm blue evening");
        add(4, "Night light", "Warmth", Icons.temperature, "night colour temperature");
        add(5, "Picture", "Change wallpaper", Icons.image, "background image picture");
        add(5, "Picture", "Folder", Icons.folder, "wallpapers pictures");
        add(5, "Changing it", "Change by itself", Icons.coffee, "rotate hourly daily");
        add(5, "Changing it", "Fade", Icons.play, "transition animation background");
        add(5, "Changing it", "One per screen", Icons.computer, "monitor different");
        if (followsColors) add(5, "Changing it", "Colours in the apps", Icons.palette, "colors matugen theme follow");
        add(6, "", "Where they come out", Icons.bell, "position left right centre popup");
        add(6, "Showing", "On", Icons.computer, "screen monitor popup");
        add(6, "Showing", "Stay for", Icons.coffee, "duration time seconds");
        add(6, "Showing", "Hide the text", Icons.eyeOff, "private privacy");
        add(6, "Quiet", "Do not disturb", Icons.bellOff, "silence quiet");
        add(6, "Quiet", "While sharing the screen", Icons.computer, "silence presentation");
        add(6, "Quiet", "By app", Icons.apps, "silence mute");
        add(6, "Kyma", "Update notices", Icons.bolt, "updates version new");
        add(7, "Devices", "Output", Icons.speaker, "speakers headphones");
        add(7, "Devices", "Input", Icons.volumeUp, "microphone");
        add(7, "Interface", "Interface sounds", Icons.volumeUp, "audio clicks mute cove");
        add(7, "Interface", "Notification sound", Icons.bell, "audio chime");
        add(7, "Interface", "Their volume", Icons.volumeDown, "sounds loudness");
        add(8, "Power", "Power profile", Icons.speed, "performance battery saver");
        add(8, "When idle", "Lock after", Icons.lock, "idle timeout");
        add(8, "When idle", "Screen off after", Icons.computer, "idle timeout dpms");
        add(8, "When idle", "Sleep after", Icons.sleep, "suspend idle");
        add(8, "Battery", "Closing the lid", Icons.power, "laptop suspend");
        add(8, "Battery", "Charge up to", Icons.batteryLimit, "battery limit health");
        add(9, "Keyboard", "Layouts", Icons.keyboard, "language keys");
        add(9, "Keyboard", "Shortcuts", Icons.search, "keys bindings");
        add(9, "Keyboard", "Key repeat", Icons.speed, "delay rate");
        add(9, "Mouse", "Scroll with the content", Icons.play, "natural direction");
        add(9, "Touchpad", "Natural scrolling", Icons.play, "direction");
        add(9, "Touchpad", "Tap to click", Icons.check, "tap");
        add(9, "Touchpad", "Off while typing", Icons.keyboard, "palm");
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
        found = entry.genericName === "" ? "" : entry.id;
        forget.restart();
        search.clear();
        Settings.page = entry.page;
    }
    function reveal(item) { wanted = item; if (grow.value >= 0.999) flick.reveal(); }

    // What is out in the page, by name, "" for none: the card under a row of blocks, and the list or
    // field under a line, in a card or not. One of each at a time.
    property string opened: ""
    property string unfolded: ""
    onOpenedChanged: { unfolded = ""; search.listen(); }
    onUnfoldedChanged: if (unfolded === "") search.listen()   // one writes into the search again
    function inSight(item) { flick.inSight(item); }

    // Escape puts away what is out, one thing at a time; false when there is nothing of ours to put away.
    function dismiss() {
        if (search.searching) search.clear();
        else if (unfolded !== "") unfolded = "";
        else if (opened !== "") opened = "";
        else return false;
        return true;
    }

    readonly property int margin: named ? Theme.settingsWindowMargin : Theme.settingsMargin
    readonly property int gap: Theme.settingsTileGap
    readonly property int titleY: 14
    readonly property int titleHeight: 34
    readonly property int blocksY: titleY + titleHeight + 10

    // A new Kyma: a lit block (white, as "Edit bar") at the foot of the menu, that squeezes the others while it is there.
    readonly property bool updateOut: Updates.state === "available"
    Spring { id: updateSlide; target: settings.updateOut ? 1 : 0 }
    readonly property real updateHeight: Theme.settingsAction + 2 * Theme.settingsLinePad
    readonly property real foot: Math.max(0, updateSlide.value) * (updateHeight + gap)


    // The page in sight, kept while it goes back into its block.
    property int shown: Math.max(0, Settings.page)
    Connections {
        target: Settings
        function onPageChanged() {
            settings.wanted = null;
            flick.follow = null;
            settings.opened = "";
            settings.unfolded = "";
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
    readonly property real blockHeight: named ? Math.max(0, (height - blocksY - margin - foot - gap * (stacked - 1 + extraRows)) / (stacked + extraRows))
        : Math.min(Theme.settingsTile, (height - blocksY - margin - foot - pictureHeight - gap * extraRows) / extraRows)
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
            Label { width: parent.width; visible: text !== ""; text: settings.pages[parent.parent.index].note; color: Theme.dimmed; elide: Text.ElideRight }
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
        Rectangle {
            id: update
            x: settings.margin
            y: settings.height - settings.margin - settings.updateHeight
            width: settings.width - 2 * settings.margin
            height: settings.updateHeight
            radius: Theme.menuRadius
            color: Theme.text
            opacity: Math.max(0, updateSlide.value) * (1 - search.shown) * (Updates.installing ? Theme.disabled.a : 1)
            visible: opacity > 0
            enabled: settings.updateOut && !Updates.installing && !search.searching
            Rectangle {
                anchors.fill: parent
                radius: parent.radius
                color: Theme.dark
                opacity: 0.08 * hoverGlow.value
                Spring { id: hoverGlow; target: updateTap.containsMouse ? 1 : 0 }
            }
            Row {
                x: Theme.settingsInset
                anchors.verticalCenter: parent.verticalCenter
                width: parent.width - 2 * Theme.settingsInset
                spacing: 12
                scale: updatePress.factor
                Icon { anchors.verticalCenter: parent.verticalCenter; path: Icons.bolt; color: Theme.dark }
                Column {
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - Theme.largeIconSize - 12
                    Label { width: parent.width; text: "Update Kyma"; font.weight: Theme.strongWeight; color: Theme.dark; elide: Text.ElideRight }
                    Label {
                        width: parent.width
                        color: Theme.dark
                        elide: Text.ElideRight
                        text: Updates.installing ? "Updating, the shell restarts in a moment"
                            : Updates.installError !== "" ? "Could not update. Your own changes are in the way."
                            : Updates.version !== "" ? "Kyma " + Updates.version + " is out" : "A new Kyma is out"
                    }
                }
            }
            PressSpring { id: updatePress; held: updateTap.pressed; contentSize: update.width }
            MouseArea {
                id: updateTap
                anchors.fill: parent
                hoverEnabled: true
                onClicked: { Cove.tap(); Updates.install(); }
            }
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
                // The mouse does not drag the page: a press just after the wheel stopped the page
                // instead of clicking. The wheel and touch scroll it.
                acceptedButtons: Qt.NoButton
                // To what was searched for, if it is out of sight.
                function reveal() {
                    const item = settings.wanted;
                    if (!item || !content.item || !interactive) return;
                    const end = item.mapToItem(contentItem, 0, 0).y + item.height + Theme.settingsGap;
                    if (end <= contentY + height) return;
                    scroll.value = contentY;
                    scroll.target = Math.min(end, contentHeight) - height;
                }
                // What unfolds under the fold is brought up as it grows: moved in the same step as the
                // growth, with no spring of its own, or the two would disagree and the page would jump.
                property Item follow: null
                property real was: 0
                function inSight(item) { scroll.stop(); follow = item; }
                function catchUp() {
                    const before = was;
                    was = contentHeight;
                    const item = follow, end = contentHeight - height;
                    if (contentHeight <= before || !item || end <= contentY) return;
                    const top = item.mapToItem(contentItem, 0, 0).y;
                    // At the foot of the page it stays there; else only as far as what grows needs.
                    const stuck = before > height && contentY >= before - height - 1;
                    const want = Math.min(stuck ? end : top + item.height + Theme.settingsGap - height, end, top - Theme.settingsAction);
                    if (want > contentY) contentY = want;
                }
                // Folding away what was at the end does not leave the page past it.
                onContentHeightChanged: {
                    if (!scroll.running && contentY > 0 && contentY > contentHeight - height) contentY = Math.max(0, contentHeight - height);
                    catchUp();
                }
                Spring { id: scroll; onValueChanged: if (running) flick.contentY = value }
                onMovementStarted: scroll.stop()
                Connections { target: settings; function onGrownChanged() { if (settings.grown === 1) flick.reveal(); } }
                y: sheet.page.picture ? Theme.settingsBanner : 0
                width: parent.width
                // Stops short of the edge, as the main menu does: nothing is cut against the outline.
                height: parent.height - y - settings.margin
                // With the room the last line's hover box takes below it (SettingRows does not count it).
                contentHeight: content.height + content.y + Theme.settingsLinePad
                interactive: contentHeight > height
                boundsBehavior: Flickable.StopAtBounds
                clip: true

                // What goes on past an edge fades into it. A page that fits is drawn as it is.
                // Kept while the fade goes, so that it does not vanish at once when the page fits again.
                readonly property bool faded: interactive || above.value > 0.01 || below.value > 0.01
                layer.enabled: faded
                layer.textureSize: Qt.size(Math.ceil(width * density), Math.ceil(height * density))
                layer.effect: MultiEffect { maskEnabled: true; maskSource: edges; maskSpreadAtMin: 1; maskThresholdMin: 0.5 }
                readonly property real density: Math.max(1, settings.scale) * settings.outputScale
                Spring { id: above; target: flick.contentY > 1 ? 1 : 0 }
                Spring { id: below; target: flick.contentHeight - flick.height - flick.contentY > 1 ? 1 : 0 }
                Item {
                    id: edges
                    parent: flick.parent   // outside what it cuts
                    width: flick.width
                    height: flick.height
                    visible: false
                    layer.enabled: flick.faded
                    Rectangle {
                        id: shade
                        anchors.fill: parent
                        readonly property real reach: Math.min(0.5, settings.margin / Math.max(1, height))
                        gradient: Gradient {
                            GradientStop { position: 0; color: Qt.alpha("white", 1 - Math.max(0, Math.min(1, above.value))) }
                            GradientStop { position: shade.reach; color: "white" }
                            GradientStop { position: 1 - shade.reach; color: "white" }
                            GradientStop { position: 1; color: Qt.alpha("white", 1 - Math.max(0, Math.min(1, below.value))) }
                        }
                    }
                }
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
    Component { id: accessibility; PageAccessibility { view: settings } }
    Component { id: displays; PageDisplays { view: settings } }
    Component { id: notifications; PageNotifications { view: settings } }
    Component { id: power; PagePower { view: settings } }
    Component { id: input; PageInput { view: settings } }
}
