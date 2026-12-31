import QtQuick
import Quickshell
import qs.common
import qs.common.options
import qs.modules.menus
import qs.pieces
import qs.services
import qs.common.state

// The same navigation and pages sit on the menu's glass and in the settings window.
Item {
    id: settings
    // Of the window: that of `Screen` is rounded up (2 at 1.5), and what is drawn at another size comes out soft
    readonly property real outputScale: QsWindow.window?.devicePixelRatio ?? Screen.devicePixelRatio
    readonly property real density: Math.max(0.1, scale * outputScale)   // pixels of the display in one of its own
    function whole(v) { return Math.round(v * density) / density; }
    signal closed()

    property bool plated: false   // the side and the page are plates of the glass itself (SettingsPanel)
    readonly property var plates: [Qt.rect(0, 0, pane, height), Qt.rect(pane + 8, 0, width - pane - 8, height)]
    readonly property real pane: whole(sidebar.width)
    readonly property real pageAt: whole(sidebar.width + (Theme.contextPadding))
    readonly property int pad: Theme.settingsTileGap
    readonly property int headerHeight: Theme.settingsSwatch
    readonly property int rowHeight: Math.max(Theme.levelHeight, Theme.menuRowHeight)
    readonly property var pages: index.pages
    readonly property var contents: ({
        "general": general, "accessibility": accessibility, "appearance": appearance, "bar-dock": barDock, "notifications": notifications,
        "displays": displays, "sound": sound, "input": input, "power": power, "about": about
    })
    readonly property var current: pages.find(page => page.id === Settings.page) ?? pages[2]
    readonly property var findable: index.findable
    readonly property alias support: index.support
    SettingsIndex {
        id: index
        searching: search.searching
        output: settings.displayed?.id === "displays" ? content.item?.output ?? null : null
    }

    property string found: ""
    property Item wanted: null
    property var pendingEntry: null
    Timer { id: forget; interval: Theme.settingsFound; onTriggered: settings.mark("") }
    function go(entry) {
        if (entry.open) { entry.open(); return; }
        select(entry.page);
        if (displayed !== current) {
            pendingEntry = entry;
            return;
        }
        openEntry(entry);
    }
    function openEntry(entry) {
        if (entry.connector && content.item) content.item.pick(entry.connector);
        if (entry.card) unfold(entry.card);
        if (entry.unfold) unfold(entry.unfold, entry.card);   // and in it, what opens
        mark(entry.genericName ? entry.id : "");
    }
    function mark(key) {
        wanted = null;
        found = "";
        found = key;
        if (key !== "") forget.restart();
    }
    function reveal(item) { wanted = item; Qt.callLater(flick.reveal); }

    // The lines whose lists are out, the last one opened at the end. Any number of them, as the folders of the Finder.
    property var unfolded: []   // { key, within: the key of the line it is in }
    function isOut(key) { return unfolded.some(one => one.key === key); }
    function unfold(key, within = "") { if (!isOut(key)) unfolded = unfolded.concat({ key: key, within: within }); }
    function fold(key) {   // and what is out inside it
        if (!isOut(key)) return;
        unfolded = unfolded.filter(one => one.key !== key && one.within !== key);
        search.listen();
        arrows.back(key);
    }
    function toggle(line) {
        if (isOut(line.key)) { fold(line.key); return; }
        let up = line.parent;
        while (up && !(up.unfolds && up.key)) up = up.parent;
        unfold(line.key, up?.key);
    }

    // The keyboard: up and down go through the pages at the side, right or Tab goes into the page, and left back out of it.
    // The search field has it, and hands over what it does not need; so does what is written in on a page.
    property bool inside: false
    onInsideChanged: if (!inside) arrows.pick(null)
    MenuKeys {
        id: arrows
        on: true
        shortcuts: false
        root: settings.inside ? body : null
        function back(name) {   // to the line whose list has closed
            if (!picked) return;
            const line = stops(body).find(item => item.key === name);
            if (line) pick(line);
        }
        onPickedChanged: {
            if (!picked) return;
            settings.wanted = null;
            if (picked.field) picked.field.forceActiveFocus();
            else search.listen();
        }
    }
    HoverHandler {   // the pointer takes over again, once it really moves
        property point last: Qt.point(-1, -1)
        onPointChanged: {
            const now = point.scenePosition;
            if (hovered && last.x >= 0 && (now.x !== last.x || now.y !== last.y)) arrows.pointerMoved();
            last = Qt.point(now.x, now.y);
        }
    }
    function enter() {
        if (displayed !== current) showPage();   // the page may still be on its way
        inside = true;
        arrows.move(1);
        if (!arrows.picked) inside = false;
    }
    function turn(by) {
        const next = pages[pages.indexOf(current) + by];
        if (!next) return;
        select(next.id);
    }
    function takeKey(e) {
        const shift = (e.modifiers & Qt.ShiftModifier) !== 0;
        if (e.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)) return false;
        const field = search.typing.activeFocus ? null : arrows.stops(body).find(item => item.field?.activeFocus);
        if (field && !arrows.picked) { inside = true; arrows.pick(field); }
        switch (e.key) {
        case Qt.Key_Tab:
        case Qt.Key_Backtab: {
            const by = e.key === Qt.Key_Backtab || shift ? -1 : 1;
            if (!inside) { if (by > 0) enter(); return true; }
            const from = arrows.picked;
            arrows.move(by);
            if (by < 0 && arrows.picked === from) inside = false;
            return true;
        }
        case Qt.Key_Up:
        case Qt.Key_Down: {
            const by = e.key === Qt.Key_Up ? -1 : 1;
            if (inside) arrows.move(by); else turn(by);
            return true;
        }
        case Qt.Key_Right:
            if (field) return false;
            if (!inside) enter(); else arrows.sideways(1);
            return true;
        case Qt.Key_Left:
            if (field) return false;
            if (inside && !arrows.sideways(-1)) inside = false;
            return true;
        case Qt.Key_Return:
        case Qt.Key_Enter:
        case Qt.Key_Space:
            if (field) return false;   // for what is written
            if (!arrows.picked) { if (inside || e.key === Qt.Key_Space) return false; enter(); return true; }
            if (!e.isAutoRepeat) arrows.press();
            return true;
        }
        return false;
    }
    Keys.onPressed: e => e.accepted = !search.typing.activeFocus && takeKey(e)
    function hold(item, opens) { flick.hold(item, opens); }

    function dismiss() {
        if (search.searching) search.clear();
        else if (unfolded.length > 0) {   // all at once, or Escape would take as many presses as there are lists
            const last = unfolded[unfolded.length - 1];
            flick.letGo();
            unfolded = [];
            search.listen();
            arrows.back(last.within || last.key);
        } else return false;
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
        enabled: settings.awake
        function onPageChanged() {
            settings.pendingEntry = null;
            if (search.shown === 1) settings.showPage();
        }
        function onAnchorChanged() { settings.showAnchor(); }
        function onAskedChanged() { settings.answer(); }
    }
    // Change pages at the midpoint of the fade so the new controls are ready promptly.
    // Selecting the visible page again reverses the same spring from its current speed.
    property var displayed: null
    Component.onCompleted: { displayed = current; greet(); }
    function greet() {
        showAnchor();
        answer();
        Updates.look();   // About lights up at the side when there is one, with the notices off too
    }
    // Kept while hidden (SettingsPanel): asleep it is on the first page, as if just made, and holds nothing of the system; it
    // hears nothing of what another one is asked. As it wakes it reads again what may have changed.
    property bool awake: true
    function rest() {
        awake = false;
        search.clear();
        past = [];
        future = [];
        if (arrows.picked) arrows.pick(null);   // else it would tell another menu that the pointer is in use
        displayed = pages.find(page => page.id === "appearance");
        pageIn.snap();
        pendingEntry = null;
        inside = false;
        mark("");
        unfolded = [];
        flick.resetPosition();
    }
    function wake() {
        if (awake) return;
        awake = true;
        index.support.look();
        showPage();
        pageIn.snap();
        search.listen();
        greet();
    }
    function answer() {   // the launcher found something in here
        const entry = Settings.asked;
        if (!entry) return;
        Settings.asked = null;
        go(entry);
    }
    function showPage() {
        if (displayed === current) return;
        if (displayed) { pageIn.value = 0; pageIn.velocity = 0; pageIn.start(); }   // the new one fades in, in about 60 ms
        inside = false;
        mark("");
        flick.resetPosition();
        unfolded = [];
        displayed = current;
        const entry = pendingEntry;
        pendingEntry = null;
        if (entry) openEntry(entry);
        else showAnchor();
    }
    function showAnchor() {
        if (displayed !== current) return;
        if (Settings.anchor === "Calendars") unfold(Settings.anchor);
        mark(Settings.anchor);
    }
    readonly property bool settled: content.item?.settled ?? true
    onCurrentChanged: if (awake) Qt.callLater(showPage)   // the page before goes at once; what `go` still has to say comes first
    QuickSpring {   // also waits for what the page shows
        id: pageIn; quick: true
        target: (!settings.displayed || settings.displayed === settings.current) && settled ? 1 : 0
    }

    Rectangle {   // the side, a plate set in the same glass
        visible: !settings.plated
        x: Theme.contextPadding; y: x
        width: settings.pane - x; height: parent.height - 2 * y
        radius: Theme.menuRadius - Theme.contextPadding
        color: Qt.alpha(Theme.settingsTileColor, Theme.settingsTileColor.a * 0.7)
    }
    Label {
        x: pad * 2
        height: headerHeight
        text: AppNames.settingsName
        font.pixelSize: Theme.largeFontSize
        font.weight: Theme.strongWeight
    }
    Label {   // stays as the page scrolls
        x: settings.pageAt + body.x
        width: search.field.x - x - Theme.settingsMargin
        height: headerHeight
        text: settings.displayed?.name ?? ""
        font.pixelSize: Theme.pageFontSize
        font.weight: Theme.strongWeight
        elide: Text.ElideRight
        opacity: flick.opacity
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
        layer.textureSize: ends.texture
        layer.effect: ends.effect
        ScrollEdges { id: ends; viewport: sidebar; zoom: Settings.zoom }

        Label {
            id: longest
            text: "Keyboard & mouse"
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
        Component.onCompleted: { updateSaid = updateWord; Qt.callLater(keepSelectedVisible); }
        onHeightChanged: Qt.callLater(keepSelectedVisible)
        Connections {
            target: settings
            function onCurrentChanged() { Qt.callLater(sidebar.keepSelectedVisible); }
        }
        QuickSpring {
            id: slide; moves: true; atOnce: true
            target: {
                const index = settings.pages.indexOf(settings.current);
                return index * settings.rowHeight + settings.pages.slice(0, index + 1).filter(page => page.groupStart).length * pad;
            }
        }
        Spring { id: whiteRow; target: Updates.found || Updates.unfinished ? 1 : 0 }
        readonly property string updateWord: Updates.unfinished ? "Finish update" : Updates.found ? "Update" : ""
        property string updateSaid: ""   // the word stays while the row goes dark
        onUpdateWordChanged: if (updateWord !== "") updateSaid = updateWord
        readonly property real updateInk: Math.max(0, Math.min(1, whiteRow.value))
        readonly property real highlightHeight: settings.rowHeight - 2 * Theme.contextPadding
        SelectionBox {
            x: links.x
            y: slide.value + Theme.contextPadding
            width: links.width
            height: sidebar.highlightHeight
            tinted: true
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
                            opacity: Math.max(0, Math.min(1, hover.value)) * press.shade
                            QuickSpring { id: hover; atOnce: true; target: hit.containsMouse && !entry.selected ? 1 : 0 }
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
                            text: sidebar.updateSaid
                            color: entry.ink
                            font.weight: Theme.strongWeight
                        }
                        MouseArea {
                            id: hit
                            anchors.fill: parent
                            hoverEnabled: true
                            onClicked: { Cove.tap(); settings.inside = false; settings.select(entry.modelData.id); }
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
        readonly property real wantedTop: topOf(settings.wanted)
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
        // As in the Finder: the line that was clicked stays where it is on the screen, under the pointer, as its list comes
        // out and as it goes in, also when what was open above it folds away. The person scrolls to see the rest. In the
        // same step as the growth, with no spring of its own, or the two would disagree and the page would jump.
        property Item follow: null
        property bool lost: false   // someone scrolled: it is let go
        property bool taken: false   // for this moment: what closes now does not count
        property real seat: 0   // where it is, from the top of the page's window
        property real mine: 0   // the last place given here: further than a pixel from it (Qt rounds), someone scrolled
        // A page that gets shorter keeps its height as far as it shows, or the line would come down. What is empty then
        // goes as one scrolls up, once the page stops: a page that shrinks on the way stops the wheel.
        property real floor: 0
        function settle() { floor = Math.min(floor, contentY + height); }
        onContentYChanged: if (!moving && floor > 0) Qt.callLater(settle)   // later: the height it changes is what moved the page
        onMovementEnded: settle()
        readonly property real followTop: topOf(follow)
        onFollowTopChanged: catchUp()
        function topOf(from) {
            let top = 0;
            for (let item = from; item && item !== contentItem; item = item.parent) top += item.y;
            return top;
        }
        function take() { taken = true; Qt.callLater(() => flick.taken = false); }
        function letGo() { follow = null; floor = 0; take(); }   // closed from the keyboard: no pointer to stay under
        function hold(item, opens) {
            if (!opens && taken) return;
            if (opens) { settings.wanted = null; scroll.stop(); take(); }
            follow = null;
            lost = false;
            seat = topOf(item) - contentY;
            mine = contentY;
            floor = contentY + height;
            follow = item;
        }
        function catchUp() {
            if (!follow || lost) return;
            if (settings.wanted || Math.abs(contentY - mine) > 1) { lost = true; return; }
            contentY = Math.max(0, Math.min(scrollEnd, followTop - seat));
            mine = contentY;
        }
        // Folding away what was at the end does not leave the page past it.
        onScrollEndChanged: {
            const held = Math.abs(contentY - mine) <= 1;
            if (contentY > scrollEnd) contentY = scrollEnd;
            if (held) mine = contentY;
            catchUp();
            if (settings.wanted) Qt.callLater(reveal);
        }
        onHeightChanged: if (settings.wanted) Qt.callLater(reveal)
        onContentHeightChanged: catchUp()
        QuickSpring { id: scroll; moves: true; quick: arrows.picked !== null; onValueChanged: flick.contentY = Math.max(0, Math.min(flick.scrollEnd, value)) }
        onMovementStarted: { settings.wanted = null; scroll.stop(); }
        // It ends in whole pixels of the display: its picture is drawn as it is, not stretched by a part of one
        x: settings.pageAt
        y: settings.whole(headerHeight)
        width: settings.whole(settings.width - x)
        height: settings.whole(settings.height - y)
        contentHeight: Math.max(floor, body.y + body.height + Theme.settingsGap)
        opacity: Math.max(0, Math.min(1, pageIn.value)) * (settings.settled ? 1 : 0) * (1 - search.shown)
        visible: opacity > 0
        enabled: !search.searching && settings.displayed === settings.current
        function resetPosition() { cancelFlick(); scroll.stop(); follow = null; floor = 0; contentY = 0; }
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        clip: true

        layer.enabled: edges.active
        layer.textureSize: Qt.size(Math.round(width * settings.density), Math.round(height * settings.density))
        layer.effect: edges.effect
        ScrollEdges { id: edges; viewport: flick; elastic: !Accessibility.reduceMotion; onTaken: { settings.wanted = null; scroll.stop(); } }
        PointHandler { acceptedButtons: Qt.LeftButton; onActiveChanged: if (active) settings.inside = true }   // the arrows go on from what was clicked
        Column {
            id: body
            x: Theme.settingsMargin + Theme.iconSize + Theme.settingsLinePad   // the icons of the titles are in this margin
            y: Theme.settingsInset
            transform: Translate { y: edges.pull }
            width: flick.width - x - Theme.settingsMargin
            spacing: Theme.settingsGap

            Loader {
                width: parent.width
                active: settings.displayed?.id === "appearance"
                visible: active
                sourceComponent: SettingsPreview {
                    rasterDensity: settings.density
                    known: settings.support.themesKnown
                    apps: settings.support.themedApps.length > 0
                }
            }
            Loader {
                id: content
                width: parent.width
                sourceComponent: settings.contents[settings.displayed?.id] ?? null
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
        keys: settings.takeKey
        margin: Theme.settingsMargin
        whole: settings.whole
        listX: settings.whole(settings.pageAt + margin)
        listY: settings.whole(headerHeight + Theme.settingsInset)
        field { x: cross.x - pad - Theme.contextPadding - search.field.width; y: (headerHeight - search.field.height) / 2 }
        onChosen: entry => settings.go(entry)
    }

    MouseArea {
        anchors.fill: parent
        z: -1   // under all: over them it would give its arrow to everything, and no hand or text cursor showed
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
