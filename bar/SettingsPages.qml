import QtQuick
import Quickshell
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
        if (!search.searching) return [];
        const list = pages.filter(p => p.id !== "power" || capabilities.power).map(p => ({ id: p.name, name: p.name, page: p.id, icon: p.icon, genericName: "", keywords: [] }));
        const add = (page, section, name, icon, words, key, card) => {
            const id = key ?? name;
            if (!capabilities.available(id)) return;
            let connector = "";
            if (page === "displays" && section !== "Night light") {
                const fits = o => capabilities.display(id, o);
                const preferred = displayed?.id === "displays" ? content.item?.output : Displays.focusedOutput;
                const output = fits(preferred) ? preferred : Displays.outputs.find(fits);
                if (!output) return;
                connector = output.connector;
            }
            const category = pages.find(p => p.id === page).name;
            list.push({
                id: id, connector: connector, name: name, page: page, card: card, icon: icon,
                genericName: section ? category + " · " + section : category,
                keywords: words.split(" ")
            });
        };
        add("appearance", "", "Material", Icons.palette, "color colour liquid glass dark solid tone theme tint");
        add("appearance", "Bar and menus", "Bar style", Icons.apps, "connected detached floating transparent strip layout");
        add("appearance", "Bar and menus", "Glass clarity", Icons.eye, "frosted clear transparency opacity blur diffusion soft see through");
        add("appearance", "Bar and menus", "Transparency", Icons.eye, "opacity solid clear see through glass");
        add("appearance", "Bar and menus", "Blur", Icons.apps, "glass soft background");
        add("appearance", "Text", "Font", Icons.text, "type letters family");
        add("general", "Startup", "Startup apps", Icons.play, "autostart login startup");
        add("general", "", "Open settings as", Icons.tune, "window menu");
        add("general", "Calendar", "Calendars", Icons.calculate, "events agenda ical");
        add("general", "Screenshots", "Save screenshots", Icons.save, "captures pictures clipboard copy file");
        add("general", "Screenshots", "Screenshots folder", Icons.folder, "captures pictures");
        add("general", "Clipboard", "Clear clipboard history", Icons.clear, "history delete copy");
        add("general", "Clipboard", "Keep clipboard history", Icons.file, "copy paste");
        add("accessibility", "", "Text size", Icons.text, "large small font");
        add("accessibility", "", "Pointer size", Icons.mouse, "cursor size");
        add("accessibility", "Effects", "Reduce motion", Icons.play, "animations");
        add("accessibility", "Effects", "Reduce transparency", Icons.eye, "solid glass");
        add("accessibility", "Effects", "Increase contrast", Icons.brightness, "text edges");
        add("bar-dock", "", "Edit desktop", Icons.tune, "bar modules pieces move widgets clock calendar music system stats add remove join");
        add("bar-dock", "Bar", "Bar position", Icons.tune, "side top bottom left right vertical edge panel");
        add("bar-dock", "Dock", "Dock position", Icons.tune, "side top bottom left right vertical edge");
        add("bar-dock", "Dock", "Dock background", Icons.widgets, "icons glass tall shelf", "Dock background");
        add("bar-dock", "Dock", "Keep Dock visible", Icons.pin, "dock show hide auto keep");
        add("bar-dock", "Dock", "Reserve screen space", Icons.makeRoom, "dock space reserve push");
        add("bar-dock", "", "Switcher background", Icons.apps, "window switcher alt tab super");
        add("displays", "Arrangement", "Mirror built-in display", Icons.devices, "monitor duplicate");
        add("displays", "Arrangement", "Enable display", Icons.power, "monitor off");
        add("displays", "Selected display", "Brightness", Icons.brightness, "light backlight");
        add("displays", "Selected display", "Resolution", Icons.computer, "pixels monitor");
        add("displays", "Selected display", "Refresh rate", Icons.speed, "hertz hz");
        add("displays", "Selected display", "Scale", Icons.search, "size zoom");
        add("displays", "", "Rotation", Icons.devices, "portrait turn");
        add("displays", "Night light", "Night light", Icons.sleep, "warm blue evening");
        add("displays", "Night light", "Colour temperature", Icons.temperature, "night colour temperature");
        add("appearance", "Wallpaper", "Change wallpaper", Icons.image, "background image picture");
        add("appearance", "Wallpaper", "Wallpaper rotation", Icons.coffee, "rotate hourly daily");
        add("appearance", "Wallpaper", "Wallpaper options", Icons.tune, "pictures background");
        add("appearance", "Wallpaper", "Wallpaper folder", Icons.folder, "wallpapers pictures", "Wallpaper folder", "Wallpaper options");
        add("appearance", "Wallpaper", "Fade between wallpapers", Icons.play, "transition animation background", "Fade between wallpapers", "Wallpaper options");
        add("appearance", "Wallpaper", "Wallpaper per display", Icons.computer, "monitor different", "Wallpaper per display", "Wallpaper options");
        for (const app of capabilities.themeApps)
            add("appearance", "App appearance", capabilities.themeName(app), Icons.apps,
                "material theme " + (app === "kitty" ? "terminal" : app === "code" ? "editor" : ""), "app-theme-" + app, "App appearance");
        add("appearance", "", "Match wallpaper brightness", Icons.brightness, "automatic light dark mode theme");
        add("appearance", "", "App appearance", Icons.apps, "applications material theme colours");
        add("appearance", "App appearance", "Theme", Icons.palette, "apps applications light dark wallpaper follow", "App theme", "App appearance");
        add("appearance", "Wallpaper", "Wallpaper colours in apps", Icons.palette, "colors matugen theme follow", "Wallpaper colours in apps", "Wallpaper options");
        add("notifications", "", "Popup position", Icons.bell, "position left right centre popup");
        add("notifications", "Popups", "Popup display", Icons.computer, "screen monitor popup");
        add("notifications", "Popups", "Popup duration", Icons.coffee, "duration time seconds");
        add("notifications", "Popups", "Hide notification content", Icons.eyeOff, "private privacy");
        add("notifications", "Interruptions", "Do not disturb", Icons.bellOff, "silence quiet");
        add("notifications", "Interruptions", "Do not disturb while sharing", Icons.computer, "silence presentation");
        add("notifications", "Interruptions", "App notifications", Icons.apps, "silence mute");
        add("notifications", "Sula", "Update notifications", Icons.bolt, "updates version new");
        add("sound", "Devices", "Output device", Icons.speaker, "speakers headphones");
        add("sound", "Devices", "Input device", Icons.microphone, "microphone");
        add("sound", "Sound effects", "Interface sounds", Icons.volumeUp, "audio clicks mute cove");
        add("sound", "Sound effects", "Notification sound", Icons.bell, "audio chime");
        add("sound", "Sound effects", "Sound effects volume", Icons.volumeDown, "sounds loudness");
        add("power", "Power", "Power profile", Icons.speed, "performance battery saver");
        add("power", "Idle timers", "Lock screen after", Icons.lock, "idle timeout");
        add("power", "Idle timers", "Turn off display after", Icons.computer, "idle timeout dpms");
        add("power", "Idle timers", "Sleep after", Icons.sleep, "suspend idle");
        add("power", "Battery", "Battery charge limit", Icons.batteryLimit, "battery limit health");
        add("input", "Keyboard", "Keyboard layouts", Icons.keyboard, "language keys");
        add("input", "Keyboard", "Keyboard shortcuts", Icons.search, "keys bindings");
        add("input", "Keyboard", "Key repeat", Icons.speed, "delay rate");
        add("input", "Keyboard layouts", "Add a layout", Icons.keyboard, "language keys", "Add a layout", "Keyboard layouts");
        add("input", "Mouse", "Natural scrolling", Icons.play, "mouse wheel direction", "Mouse natural scrolling");
        add("input", "Touchpad", "Natural scrolling", Icons.play, "touchpad direction");
        add("input", "Touchpad", "Tap to click", Icons.check, "tap");
        add("input", "Touchpad", "Disable while typing", Icons.keyboard, "palm");
        add("general", "Calendar", "Week starts on", Icons.calculate, "calendar monday sunday");
        add("general", "Startup apps", "Add an app", Icons.play, "autostart login", "Add an app", "Startup apps");
        add("general", "Calendar", "Add a calendar", Icons.calculate, "ical events", "Add a calendar", "Calendars");
        add("general", "Clipboard", "Clear history", Icons.clear, "delete copy history", "Clear history", "Clear clipboard history");
        add("about", "Sula", "Software update", Icons.bolt, "update install version check", "Software update");
        for (const name of ["Sula", "Hyprland", "Quickshell", "Kernel", "Graphics"])
            add("about", "System", name, Icons.computer, "system revision version");
        return list;
    }
    readonly property alias support: capabilities
    SettingsSupport { id: capabilities; searching: search.searching }

    property string found: ""
    property Item wanted: null
    property var pendingEntry: null
    Timer { id: forget; interval: Theme.settingsFound; onTriggered: settings.mark("") }
    function go(entry) {
        select(entry.page);
        if (displayed !== current) {
            pendingEntry = entry;
            return;
        }
        openEntry(entry);
    }
    function openEntry(entry) {
        if (entry.connector && content.item) content.item.pick(entry.connector);
        if (entry.card) opened = entry.card;
        mark(entry.genericName ? entry.id : "");
    }
    function mark(key) {
        wanted = null;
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
            settings.pendingEntry = null;
            if (search.shown === 1) settings.showPage();
        }
        function onAnchorChanged() { settings.showAnchor(); }
    }
    // Change pages at the midpoint of the fade so the new controls are ready promptly.
    // Selecting the visible page again reverses the same spring from its current speed.
    property var displayed: null
    Component.onCompleted: {
        displayed = current;
        showAnchor();
    }
    function showPage() {
        if (displayed === current) return;
        mark("");
        flick.follow = null;
        flick.resetPosition();
        opened = "";
        unfolded = "";
        displayed = current;
        const entry = pendingEntry;
        pendingEntry = null;
        if (entry) openEntry(entry);
        else showAnchor();
    }
    function showAnchor() {
        if (displayed !== current) return;
        if (Settings.anchor === "Calendars") opened = Settings.anchor;
        mark(Settings.anchor);
    }
    Spring {
        id: pageIn
        target: !settings.displayed || settings.displayed === settings.current ? 1 : 0
        onValueChanged: if (value <= 0.5) settings.showPage()
    }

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
        layer.enabled: ends.active
        layer.effect: ends.effect
        ScrollEdges { id: ends; viewport: sidebar }

        Label {
            id: longest
            text: "Keyboard & Mouse"
            font.weight: Theme.strongWeight
            visible: false
        }
        function keepSelectedVisible() {
            const row = routes.itemAt(settings.pages.indexOf(settings.current));
            if (!row) return;
            if (row.y - ends.depth < contentY) contentY = Math.max(0, row.y - ends.depth);
            else if (row.y + row.height + ends.depth > contentY + height)
                contentY = Math.max(0, Math.min(contentHeight - height, row.y + row.height + ends.depth - height));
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
        readonly property real updateInk: Math.max(0, Math.min(1, whiteRow.value))
        readonly property real highlightHeight: settings.rowHeight - 2 * Theme.contextPadding
        Rectangle {
            x: links.x
            y: slide.value + Theme.contextPadding
            width: links.width
            height: sidebar.highlightHeight
            radius: Theme.tileRadius
            color: Theme.settingsSelection(Theme.settingsTileColor)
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
                    readonly property color ink: isAbout ? BarTone.mix(Theme.text, Theme.inverse, sidebar.updateInk) : Theme.text
                    width: links.width
                    height: settings.rowHeight + (modelData.groupStart ? pad : 0)

                    Item {
                        anchors.bottom: parent.bottom
                        width: parent.width
                        height: settings.rowHeight
                        PressSpring { id: press; held: hit.pressed; heldScale: Theme.menuPressScale }
                        transform: Scale { origin.y: settings.rowHeight / 2; yScale: press.factor }
                        Rectangle {
                            id: hoverBox
                            anchors.centerIn: parent
                            width: parent.width
                            height: sidebar.highlightHeight
                            radius: Theme.tileRadius
                            color: Qt.alpha(Theme.settingsTileColor, Theme.settingsTileColor.a * Theme.dimmed.a)
                            opacity: Math.max(0, Math.min(1, hover.value))
                            Spring { id: hover; target: hit.containsMouse && !entry.selected ? 1 : 0 }
                        }
                        Rectangle {
                            anchors.fill: hoverBox
                            radius: hoverBox.radius
                            visible: entry.isAbout && sidebar.updateInk > 0
                            color: Qt.alpha(Theme.text, sidebar.updateInk * Theme.text.a)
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
                            opacity: sidebar.updateInk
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
        readonly property real scrollEnd: Math.max(0, contentHeight - height)
        // Track the positioners that place the result, including after a page loads.
        readonly property real wantedTop: {
            let top = 0;
            for (let item = settings.wanted; item && item !== contentItem; item = item.parent)
                top += item.y;
            return top;
        }
        readonly property real wantedHeight: settings.wanted?.height ?? 0
        onWantedTopChanged: if (settings.wanted) Qt.callLater(reveal)
        onWantedHeightChanged: if (settings.wanted) Qt.callLater(reveal)
        function reveal() {
            const item = settings.wanted;
            if (!item || !content.item || height <= 0) return;
            const top = wantedTop;
            const end = top + wantedHeight + Theme.settingsGap;
            const from = scroll.running ? scroll.target : contentY;
            const target = Math.max(0, Math.min(scrollEnd, top < from || end - top > height ? top - pad
                : Math.max(from, end - height)));
            if (target === from) return;
            if (!scroll.running) {
                scroll.target = contentY;
                scroll.snap();
            }
            scroll.target = target;
        }
        // What unfolds under the fold is brought up as it grows: moved in the same step as the
        // growth, with no spring of its own, or the two would disagree and the page would jump.
        property Item follow: null
        property real was: 0
        function inSight(item) { settings.wanted = null; scroll.stop(); follow = item; }
        function catchUp() {
            const before = was;
            was = contentHeight;
            const item = follow, end = contentHeight - height;
            if (contentHeight <= before || !item || settings.wanted || end <= contentY) return;
            const top = item.mapToItem(contentItem, 0, 0).y;
            // At the foot of the page it stays there; else only as far as what grows needs.
            const stuck = before > height && contentY >= before - height - 1;
            const want = Math.min(stuck ? end : top + item.height + Theme.settingsGap - height, end, top - Theme.settingsAction);
            if (want > contentY) contentY = want;
        }
        // Folding away what was at the end does not leave the page past it.
        onScrollEndChanged: {
            if (contentY > scrollEnd) contentY = scrollEnd;
            if (settings.wanted) Qt.callLater(reveal);
        }
        onHeightChanged: if (settings.wanted) Qt.callLater(reveal)
        onContentHeightChanged: catchUp()
        Spring { id: scroll; onValueChanged: flick.contentY = Math.max(0, Math.min(flick.scrollEnd, value)) }
        onMovementStarted: { settings.wanted = null; scroll.stop(); }
        x: sidebar.width
        y: headerHeight
        width: settings.width - x
        height: settings.height - y
        contentHeight: body.y + body.height + Theme.settingsGap
        opacity: Math.max(0, Math.min(1, pageIn.value)) * (1 - search.shown)
        visible: opacity > 0
        enabled: !search.searching && settings.displayed === settings.current
        function resetPosition() { cancelFlick(); scroll.stop(); contentY = 0; }
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        readonly property real density: Math.max(1, settings.scale) * settings.outputScale
        layer.enabled: edges.active
        layer.textureSize: Qt.size(Math.ceil(width * density), Math.ceil(height * density))
        layer.effect: edges.effect
        ScrollEdges { id: edges; viewport: flick }
        Column {
            id: body
            x: Theme.settingsMargin
            y: Theme.settingsInset
            width: flick.width - 2 * x
            spacing: Theme.settingsGap

            Label {
                text: settings.displayed?.name ?? ""
                font.pixelSize: Theme.largeFontSize
                font.weight: Theme.strongWeight
            }
            Loader {
                width: parent.width
                active: settings.displayed?.id === "appearance"
                visible: active
                sourceComponent: SettingsPreview {}
            }
            Loader {
                id: content
                width: parent.width
                sourceComponent: settings.displayed?.content ?? null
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
