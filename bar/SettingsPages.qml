import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Io
import qs.common

// The same navigation and pages sit on the menu's glass and in the settings window.
Item {
    id: settings
    property real outputScale: Screen.devicePixelRatio
    signal closed()

    readonly property int pad: Theme.settingsTileGap
    readonly property int headerHeight: Theme.settingsSwatch
    readonly property int rowHeight: Math.max(Theme.levelHeight, Theme.menuRowHeight)
    readonly property var pages: [
        { id: "general", name: "General", icon: Icons.tune, content: general },
        { id: "accessibility", name: "Accessibility", icon: Icons.eye, content: accessibility },
        { id: "appearance", name: "Appearance", icon: Icons.palette, content: appearance, groupStart: true },
        { id: "bar-dock", name: "Bar & Dock", icon: Icons.widgets, content: barDock },
        { id: "notifications", name: "Notifications", icon: Icons.bell, content: notifications },
        { id: "displays", name: "Displays", icon: Icons.computer, content: displays, groupStart: true },
        { id: "sound", name: "Sound", icon: Icons.volumeUp, content: sound },
        { id: "input", name: "Keyboard & Mouse", icon: Icons.keyboard, content: input },
        { id: "power", name: "Power & Lock", icon: Icons.lock, content: power },
        { id: "about", name: "About", icon: Icons.sula, content: about, groupStart: true }
    ]
    readonly property var current: pages.find(page => page.id === Settings.page) ?? pages[2]

    // What the search finds: the pages and what is in them, by the name written there. A line with the
    // same name as another has its own `key`, given here after its words.
    readonly property var findable: {
        const list = pages.map(p => ({ id: p.name, name: p.name, page: p.id, icon: p.icon, genericName: "", keywords: [] }));
        const add = (page, section, name, icon, words, key, card) => {
            const category = pages.find(p => p.id === page).name;
            list.push({
                id: key ?? name, name: name, page: page, card: card, icon: icon,
                genericName: section ? category + " · " + section : category,
                keywords: words.split(" ")
            });
        };
        add("appearance", "", "Material", Icons.palette, "color colour liquid glass dark solid tone theme tint");
        add("appearance", "Bar and menus", "Transparency", Icons.eye, "opacity solid clear see through glass");
        add("appearance", "Bar and menus", "Blur", Icons.apps, "glass soft background");
        add("appearance", "App windows", "Transparency", Icons.eye, "opacity windows see through", "Window transparency");
        add("appearance", "App windows", "Blur", Icons.apps, "windows soft background", "Window blur");
        add("appearance", "Text", "Font", Icons.text, "type letters family");
        add("general", "Apps", "Default apps", Icons.apps, "browser files terminal images video text");
        add("general", "Apps", "Start with the session", Icons.play, "autostart login startup");
        add("general", "Language and region", "Language and region", Icons.globe, "locale week dates");
        add("general", "", "Open settings as", Icons.tune, "window menu");
        add("general", "Desktop tools", "Calendars", Icons.calculate, "events agenda ical");
        add("general", "Desktop tools", "Screenshots folder", Icons.folder, "captures pictures");
        add("general", "Desktop tools", "Clear the clipboard", Icons.clear, "history delete copy");
        add("general", "Desktop tools", "Keep clipboard history", Icons.file, "copy paste");
        add("accessibility", "", "Text size", Icons.text, "large small font");
        add("accessibility", "", "Pointer", Icons.mouse, "cursor size");
        add("accessibility", "Effects", "Reduce motion", Icons.play, "animations");
        add("accessibility", "Effects", "Reduce transparency", Icons.eye, "solid glass");
        add("accessibility", "Effects", "Increase contrast", Icons.brightness, "text edges");
        add("bar-dock", "", "Edit bar", Icons.tune, "modules pieces move");
        add("bar-dock", "Dock", "Dock background", Icons.widgets, "icons glass tall shelf", "Dock background");
        add("bar-dock", "Dock", "Open on a free screen", Icons.eye, "dock show hide");
        add("bar-dock", "", "Switcher background", Icons.apps, "window switcher alt tab super");
        add("displays", "Arrangement", "Mirror the laptop", Icons.devices, "monitor duplicate");
        add("displays", "Arrangement", "Use this screen", Icons.power, "monitor off");
        add("displays", "This screen", "Brightness", Icons.brightness, "light backlight");
        add("displays", "This screen", "Resolution", Icons.computer, "pixels monitor");
        add("displays", "This screen", "Refresh rate", Icons.speed, "hertz hz");
        add("displays", "This screen", "Scale", Icons.search, "size zoom");
        add("displays", "", "Rotation", Icons.devices, "portrait turn");
        add("displays", "Night light", "Night light", Icons.sleep, "warm blue evening");
        add("displays", "Night light", "Warmth", Icons.temperature, "night colour temperature");
        add("appearance", "Wallpaper", "Change wallpaper", Icons.image, "background image picture");
        add("appearance", "Wallpaper", "Change by itself", Icons.coffee, "rotate hourly daily");
        add("appearance", "Wallpaper", "Wallpaper options", Icons.tune, "pictures background");
        add("appearance", "Wallpaper", "Folder", Icons.folder, "wallpapers pictures", "Folder", "Wallpaper options");
        add("appearance", "Wallpaper", "Fade", Icons.play, "transition animation background", "Fade", "Wallpaper options");
        if (Quickshell.screens.length > 1)
            add("appearance", "Wallpaper", "One per screen", Icons.computer, "monitor different", "One per screen", "Wallpaper options");
        if (followsColors)
            add("appearance", "Wallpaper", "Colours in the apps", Icons.palette, "colors matugen theme follow", "Colours in the apps", "Wallpaper options");
        add("notifications", "", "Where they come out", Icons.bell, "position left right centre popup");
        add("notifications", "Showing", "On", Icons.computer, "screen monitor popup");
        add("notifications", "Showing", "Stay for", Icons.coffee, "duration time seconds");
        add("notifications", "Showing", "Hide the text", Icons.eyeOff, "private privacy");
        add("notifications", "Quiet", "Do not disturb", Icons.bellOff, "silence quiet");
        add("notifications", "Quiet", "While sharing the screen", Icons.computer, "silence presentation");
        add("notifications", "Quiet", "By app", Icons.apps, "silence mute");
        add("notifications", "Sula", "Update notices", Icons.bolt, "updates version new");
        add("sound", "Devices", "Output", Icons.speaker, "speakers headphones");
        add("sound", "Devices", "Input", Icons.volumeUp, "microphone");
        add("sound", "Interface", "Interface sounds", Icons.volumeUp, "audio clicks mute cove");
        add("sound", "Interface", "Notification sound", Icons.bell, "audio chime");
        add("sound", "Interface", "Their volume", Icons.volumeDown, "sounds loudness");
        add("power", "Power", "Power profile", Icons.speed, "performance battery saver");
        add("power", "When idle", "Lock after", Icons.lock, "idle timeout");
        add("power", "When idle", "Screen off after", Icons.computer, "idle timeout dpms");
        add("power", "When idle", "Sleep after", Icons.sleep, "suspend idle");
        add("power", "Battery", "Closing the lid", Icons.power, "laptop suspend");
        add("power", "Battery", "Charge up to", Icons.batteryLimit, "battery limit health");
        add("input", "Keyboard", "Layouts", Icons.keyboard, "language keys");
        add("input", "Keyboard", "Shortcuts", Icons.search, "keys bindings");
        add("input", "Keyboard", "Key repeat", Icons.speed, "delay rate");
        if (KeyboardOptions.available)
            add("input", "Layouts", "Add a layout", Icons.keyboard, "language keys", "Add a layout", "Layouts");
        add("input", "Mouse", "Scroll with the content", Icons.play, "natural direction");
        add("input", "Touchpad", "Natural scrolling", Icons.play, "direction");
        add("input", "Touchpad", "Tap to click", Icons.check, "tap");
        add("input", "Touchpad", "Off while typing", Icons.keyboard, "palm");
        add("general", "Language and region", "Language", Icons.globe, "locale", "Language", "Language and region");
        add("general", "Language and region", "Region", Icons.globe, "formats dates", "Region", "Language and region");
        add("general", "Language and region", "Week starts on", Icons.calculate, "calendar monday sunday", "Week starts on", "Language and region");
        for (const app of ["Browser", "Files", "Images", "Video", "Text", "Terminal"])
            add("general", "Default apps", app, Icons.apps, "default application", "Default " + (app === "Terminal" ? "terminal" : app), "Default apps");
        add("general", "Start with the session", "Add an app", Icons.play, "autostart login", "Add an app", "Start with the session");
        add("general", "Desktop tools", "Add a calendar", Icons.calculate, "ical events", "Add a calendar", "Calendars");
        add("general", "Desktop tools", "Clear it now", Icons.clear, "delete copy history", "Clear it now", "Clear the clipboard");
        add("about", "Sula", "Software update", Icons.bolt, "update install version check", "Software update");
        for (const name of ["Sula", "Hyprland", "Quickshell", "Kernel", "Graphics"])
            add("about", "System", name, Icons.computer, "system revision version");
        return list;
    }
    readonly property bool followsColors: matugen.loaded
    FileView {   // without it, the apps have no colours to follow
        id: matugen
        path: Quickshell.env("HOME") + "/.config/matugen/config.toml"
        blockLoading: true
        printErrors: false
    }


    property string found: ""
    property Item wanted: null
    Timer { id: forget; interval: Theme.settingsFound; onTriggered: settings.found = "" }
    function go(entry) {
        select(entry.page);
        if (entry.card) opened = entry.card;
        mark(entry.genericName ? entry.id : "");
    }
    function mark(key) {
        found = "";
        found = key;
        if (key !== "") forget.restart();
    }
    function reveal(item) { wanted = item; Qt.callLater(flick.reveal); }

    property string opened: ""
    property string unfolded: ""
    onOpenedChanged: { unfolded = ""; search.listen(); }
    onUnfoldedChanged: if (unfolded === "") search.listen()
    function inSight(item) { flick.inSight(item); }

    function dismiss() {
        if (search.searching) search.clear();
        else if (unfolded !== "") unfolded = "";
        else if (opened !== "") opened = "";
        else return false;
        return true;
    }

    property var past: []
    property var future: []
    function select(page) {
        search.clear();
        Settings.anchor = "";
        if (page === Settings.page) return;
        past.push(Settings.page);
        future = [];
        Settings.page = page;
    }
    Connections {
        target: Settings
        function onPageChanged() {
            settings.wanted = null;
            settings.found = "";
            flick.follow = null;
            flick.resetPosition();
            settings.opened = "";
            settings.unfolded = "";
            pageIn.target = 0;
            pageIn.snap();
            pageIn.target = 1;
        }
        function onAnchorChanged() { settings.showAnchor(); }
    }
    Component.onCompleted: showAnchor()
    function showAnchor() {
        if (Settings.anchor === "Calendars") opened = Settings.anchor;
        mark(Settings.anchor);
    }
    Spring { id: pageIn; target: 1 }

    Label {
        x: pad * 2
        height: headerHeight
        text: AppNames.settingsName
        font.pixelSize: Theme.largeFontSize
        font.weight: Theme.strongWeight
    }
    CloseButton {
        id: cross
        z: 6
        anchors { right: parent.right; rightMargin: pad + Theme.contextPadding }
        y: (headerHeight - height) / 2
        shown: true
        onClicked: settings.closed()
    }

    Flickable {
        id: sidebar
        x: 0
        y: headerHeight + pad * 2
        height: Math.max(0, settings.height - y - pad)
        width: Math.max(Theme.contextWidth, longest.implicitWidth + Theme.menuIndent + pad * 4)
        contentHeight: links.height
        acceptedButtons: Qt.NoButton
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        Label {
            id: longest
            text: "Keyboard & Mouse"
            font.weight: Theme.strongWeight
            visible: false
        }
        function keepSelectedVisible() {
            const row = routes.itemAt(settings.pages.indexOf(settings.current));
            if (!row) return;
            if (row.y < contentY) contentY = row.y;
            else if (row.y + row.height > contentY + height)
                contentY = Math.max(0, Math.min(contentHeight - height, row.y + row.height - height));
        }
        Component.onCompleted: Qt.callLater(keepSelectedVisible)
        onHeightChanged: Qt.callLater(keepSelectedVisible)
        Connections {
            target: settings
            function onCurrentChanged() { Qt.callLater(sidebar.keepSelectedVisible); }
        }
        Spring {
            id: slide
            target: {
                const index = settings.pages.indexOf(settings.current);
                return index * settings.rowHeight + settings.pages.slice(0, index + 1).filter(page => page.groupStart).length * pad;
            }
        }
        Spring { id: whiteRow; target: Updates.state === "available" ? 1 : 0 }
        Rectangle {
            x: pad
            y: slide.value + Theme.contextPadding
            width: sidebar.width - 2 * pad
            height: settings.rowHeight - 2 * Theme.contextPadding
            radius: Theme.tileRadius
            color: Theme.settingsTileColor
        }
        Column {
            id: links
            x: pad
            width: sidebar.width - 2 * pad
            Repeater {
                id: routes
                model: settings.pages
                delegate: Item {
                    id: entry
                    required property var modelData
                    readonly property bool selected: modelData.id === Settings.page
                    readonly property bool isAbout: modelData.id === "about"
                    readonly property color ink: isAbout ? BarTone.mix(Theme.text, Theme.inverse, whiteRow.value) : Theme.text
                    width: links.width
                    height: settings.rowHeight + (modelData.groupStart ? pad : 0)

                    Rectangle {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: settings.rowHeight
                        radius: Theme.settingsRadius
                        color: Qt.alpha(Theme.text, hover.value * Theme.hairline.a)
                        Spring { id: hover; target: hit.containsMouse && !entry.selected ? 1 : 0 }
                        PressSpring { id: press; held: hit.pressed; heldScale: Theme.menuPressScale }
                        transform: Scale { origin.y: settings.rowHeight / 2; yScale: press.factor }
                        Rectangle {
                            anchors.centerIn: parent
                            width: parent.width
                            height: parent.height - 2 * Theme.contextPadding
                            radius: Theme.tileRadius
                            visible: entry.isAbout && whiteRow.value > 0
                            color: Qt.alpha(Theme.text, whiteRow.value * Theme.text.a)
                        }
                        Icon {
                            x: pad
                            anchors.verticalCenter: parent.verticalCenter
                            path: entry.modelData.icon
                            color: entry.ink
                        }
                        Label {
                            x: pad + Theme.menuIndent
                            height: parent.height
                            text: entry.modelData.name
                            color: entry.ink
                            font.weight: entry.selected ? Theme.strongWeight : Theme.normalWeight
                        }
                        Label {
                            anchors { right: parent.right; rightMargin: pad }
                            height: parent.height
                            visible: entry.isAbout && opacity > 0
                            opacity: whiteRow.value
                            text: "Update"
                            color: entry.ink
                            font.weight: Theme.strongWeight
                        }
                        MouseArea {
                            id: hit
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: { Cove.tap(); settings.select(entry.modelData.id); }
                        }
                    }
                }
            }
        }
    }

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
            const top = item.mapToItem(contentItem, 0, 0).y;
            if (top >= contentY && end <= contentY + height) return;
            scroll.value = contentY;
            scroll.target = Math.max(0, top < contentY || end - top > height ? top - pad
                : Math.min(end, contentHeight) - height);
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
        x: sidebar.width
        y: headerHeight
        width: settings.width - x
        height: settings.height - y
        contentHeight: body.y + body.height + Theme.settingsGap
        opacity: pageIn.value * (1 - search.shown)
        visible: opacity > 0
        enabled: !search.searching
        function resetPosition() { cancelFlick(); scroll.stop(); contentY = 0; }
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
                readonly property real reach: Math.min(0.5, Theme.settingsMargin / Math.max(1, height))
                gradient: Gradient {
                    GradientStop { position: 0; color: Qt.alpha("white", 1 - Math.max(0, Math.min(1, above.value))) }
                    GradientStop { position: shade.reach; color: "white" }
                    GradientStop { position: 1 - shade.reach; color: "white" }
                    GradientStop { position: 1; color: Qt.alpha("white", 1 - Math.max(0, Math.min(1, below.value))) }
                }
            }
        }
        Column {
            id: body
            x: Theme.settingsMargin
            y: Theme.settingsInset
            width: flick.width - 2 * x
            spacing: pad

            Label {
                x: Theme.settingsInset
                text: settings.current.name
                font.pixelSize: Theme.largeFontSize
                font.weight: Theme.strongWeight
            }
            Loader {
                width: parent.width
                active: Settings.page === "appearance"
                visible: active
                sourceComponent: SettingsPreview { density: flick.density }
            }
            Loader {
                id: content
                width: parent.width
                sourceComponent: settings.current.content
                onLoaded: Qt.callLater(flick.reveal)
            }
        }
    }

    SettingsSearch {
        id: search
        z: 5
        anchors.fill: parent
        entries: settings.findable
        active: true
        margin: Theme.settingsMargin
        listX: sidebar.width + margin
        listY: headerHeight + Theme.settingsInset
        field { x: cross.x - pad - Theme.contextPadding - search.field.width; y: (headerHeight - search.field.height) / 2 }
        onChosen: entry => settings.go(entry)
    }

    MouseArea {
        anchors.fill: parent
        z: 10
        acceptedButtons: Qt.BackButton | Qt.ForwardButton
        onPressed: mouse => {
            const back = mouse.button === Qt.BackButton;
            if (back && search.searching) search.clear();
            else {
                const from = back ? settings.past : settings.future;
                const to = back ? settings.future : settings.past;
                if (!from.length) return;
                to.push(Settings.page);
                Settings.page = from.pop();
            }
            Cove.tap();
        }
    }

    Component { id: appearance; PageAppearance { view: settings } }
    Component { id: general; PageGeneral { view: settings } }
    Component { id: barDock; PageBarDock { view: settings } }
    Component { id: sound; PageSound { view: settings } }
    Component { id: accessibility; PageAccessibility { view: settings } }
    Component { id: displays; PageDisplays { view: settings } }
    Component { id: notifications; PageNotifications { view: settings } }
    Component { id: power; PagePower { view: settings } }
    Component { id: input; PageInput { view: settings } }
    Component { id: about; PageAbout { view: settings } }
}
