// Nothing here uses the theme of the platform: 20 MB less, as in polkit.qml.
//@ pragma Env QT_QPA_PLATFORMTHEME=
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Networking
import Quickshell.Services.Mpris
import Quickshell.Services.Pam
import Quickshell.Services.UPower
import Quickshell.Wayland
import Quickshell.Widgets
import qs.common
import qs.common.options

// The lock screen. A process of its own, started by scripts/lock-quickshell, so that a crash of sula cannot take it down.
// If this one falls, the compositor keeps the session locked and that script starts hyprlock in its place.
// The look and the numbers are those of scripts/lock-screen (hyprlock) and system/sddm/Main.qml (the login).
ShellRoot {
    id: root
    settings.watchFiles: false

    // What scripts/lock-quickshell found out before it started this
    readonly property string picture: Quickshell.env("SULA_LOCK_PICTURE") ?? ""   // the wallpaper, small, blurred and darkened
    readonly property string face: Quickshell.env("SULA_LOCK_FACE") ?? ""
    readonly property string font: Quickshell.env("SULA_LOCK_FONT") || "sans-serif"
    readonly property string timeFont: Quickshell.env("SULA_LOCK_TIME_FONT") || font
    readonly property bool bright: Quickshell.env("SULA_LOCK_BRIGHT") === "1"      // a very light wallpaper

    // Always over a dark picture: white, whatever the Material
    readonly property color text: Theme.ink(Theme.strong ? 1 : 0.92, 1, 0)
    readonly property color dimmed: Theme.ink(Theme.strong ? 0.92 : bright ? 0.75 : 0.60, 1, 0)
    readonly property color disabled: Theme.ink(Theme.strong ? 0.68 : 0.35, 1, 0)
    readonly property color highlight: Theme.ink(0.14, 1, 0)
    readonly property color outline: Theme.ink(Theme.strong ? 0.30 : 0.12, 1, 0)

    readonly property int edge: 96         // from the sides of the screen
    readonly property int bottom: 72       // from its bottom
    readonly property int fieldWidth: 320  // the time is as wide, in ink
    readonly property int inset: 20        // the text in the field; the first dot is centred there
    readonly property int nameSize: Math.round(17 * Theme.textScale)
    readonly property int fieldSize: Math.round(15 * Theme.textScale)
    readonly property int smallSize: Theme.fontSize

    // The password

    property string typed: ""      // the same in the field of every screen
    property string question: ""   // what PAM asks beyond the password (a second factor)
    property string said: ""       // what it says beyond "wrong": a locked account
    property bool checking: false
    property bool leaving: false
    signal refused()

    PamContext {
        id: password
        config: "hyprlock"   // the same rules as the lock it stands in for
        property string answer: ""
        property bool answered: false
        onPamMessage: {
            if (!responseRequired) {
                if (message.trim() !== "") root.said = message.trim();
            } else if (!answered) {
                answered = true;
                respond(answer);
                answer = "";
            } else {
                root.question = message.trim().replace(/:$/, "");
                root.checking = false;
            }
        }
        onCompleted: result => {
            answer = "";
            root.question = "";
            if (result === PamResult.Success) return root.accept();
            root.checking = false;
            root.refuse();
        }
        // Anything but yes or no from the modules counts as no, as in hyprlock. Without PAM itself, hyprlock has to try.
        onError: error => {
            console.warn("the password could not be checked:", PamError.toString(error));
            if (error !== PamError.TryAuthFailed) return root.fall();
            answer = "";
            root.question = "";
            root.checking = false;
            root.refuse();
        }
    }
    function submit() {
        if (typed === "" || checking || leaving) return;
        checking = true;
        said = "";
        if (password.active) password.respond(typed);
        else {
            password.answer = typed;
            password.answered = false;
            if (!password.start()) fall();
        }
        typed = "";
    }
    function refuse() {
        tell(["refused"]);
        refused();
    }
    function accept() {
        if (leaving) return;
        leaving = true;
        checking = false;
        typed = "";
        said = "";
        finger.abort();
        tell(["accepted"]);
        shown.target = 0;
        late.start();
    }
    // Ends with the session still locked: scripts/lock-quickshell sees that, and hyprlock takes over
    function fall() { Qt.exit(1); }

    // The finger, beside the password. fprintd gives up after a while with nobody there; any key or movement of the pointer asks again.

    property bool reader: false    // there is one, and it waits for a finger
    property int misses: 0         // fingers refused in a row
    property real since: Date.now()
    PamContext {
        id: finger
        configDirectory: Quickshell.shellDir + "/system/lock/pam"
        config: "fingerprint"
        onPamMessage: if (!messageIsError) root.reader = true
        onCompleted: result => {
            if (result === PamResult.Success) return root.accept();
            if (result === PamResult.Failed || result === PamResult.MaxTries) {
                root.since = Date.now();
                root.misses++;
                root.refuse();
                if (root.misses < 5) again.restart();
                else root.reader = false;
            } else waitMore();
        }
        onError: waitMore()   // nobody came in its time, or there is no reader: that one never said that it waits
        function waitMore() {
            if (root.reader && Date.now() - root.since < 180000) again.restart();
            else root.reader = false;
        }
    }
    Timer { id: again; interval: 200; onTriggered: if (!root.leaving) finger.start() }
    // Somebody is there
    function stir() {
        const now = Date.now();
        if (now - since < 2000) return;
        since = now;
        clock.read();   // after a sleep
        if (!finger.active && !again.running && misses < 5) again.restart();
    }

    // Back from sleep: the time is old, and the reader has lost who was waiting
    Process {
        running: true
        command: ["sh", "-c", "w=; command -v setpriv >/dev/null && w='setpriv --pdeathsig TERM'; "   // ends with this one
            + "exec $w gdbus monitor --system --dest org.freedesktop.login1 --object-path /org/freedesktop/login1"]
        stdout: SplitParser {
            onRead: line => {
                if (!line.endsWith("org.freedesktop.login1.Manager.PrepareForSleep (false,)")) return;
                clock.read();
                finger.abort();
                root.since = Date.now();
                if (root.misses < 5) again.restart();
            }
        }
    }

    // The desktop goes dark under `cover`, and then it locks: between the lock and its first frame Hyprland shows black, and so
    // nothing is seen of that. What is on the lock comes out of the dark, and goes back into it before the desktop does.

    readonly property color dark: "black"   // Hyprland's own, or there would be a step
    Spring { id: cover; onValueChanged: if (value > 0.97 && !root.leaving) root.close() }
    Spring { id: shown; onValueChanged: if (root.leaving && value < 0.03) root.open() }
    function close() { if (!leaving) lock.locked = true; }
    function open() {
        if (!lock.locked) return;
        lock.locked = false;
        cover.target = 0;
        last.restart();
    }
    // With the screens off nothing moves: it locks, unlocks and ends all the same
    Timer { running: true; interval: 500; onTriggered: root.close() }
    Timer { id: late; interval: 500; onTriggered: root.open() }
    Timer { id: last; interval: 500; onTriggered: Qt.quit() }

    WlSessionLock {
        id: lock
        surface: Component { WlSessionLockSurface { color: root.dark; Face { anchors.fill: parent } } }
        onSecureChanged: if (secure) { shown.target = 1; again.restart(); }
    }
    Variants {
        model: Quickshell.screens
        PanelWindow {
            required property var modelData
            screen: modelData
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            visible: !lock.secure || root.leaving   // no memory for it while locked; there again before it unlocks
            mask: root.leaving ? nowhere : null
            Region { id: nowhere }
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "sula-lock"
            AfterDrawn { id: drawn }
            onBackingWindowVisibleChanged: if (backingWindowVisible && !root.leaving) drawn.then(() => cover.target = 1)
            Rectangle { anchors.fill: parent; color: root.dark; opacity: Math.max(0, Math.min(1, cover.value)) }
        }
    }

    // Tells sula what happens, for its sounds. Nothing happens if sula is not running.
    function tell(words) { Quickshell.execDetached(["qs", "ipc", "-c", "sula", "call", "prompt", ...words]); }

    // The time, and what else the corner shows

    Timer {
        id: clock
        property date now: new Date()
        function read() {
            now = new Date();
            interval = 60000 - now.getSeconds() * 1000 - now.getMilliseconds() + 50;
            restart();
            notices.running = true;
        }
        onTriggered: read()
        Component.onCompleted: read()
    }
    readonly property string network: {
        const on = Networking.devices.values.filter(d => d.connected);
        if (on.some(d => d.type === DeviceType.Wired)) return "Wired";
        return on.find(d => d.type === DeviceType.Wifi)?.networks.values.find(n => n.connected)?.name ?? "";
    }
    readonly property var battery: UPower.displayDevice
    readonly property string charge: battery?.ready && battery.isPresent
        ? Math.round(battery.percentage * 100) + " %" + (battery.state === UPowerDeviceState.Charging ? ", charging" : "") : ""
    property int kept: 0
    Process {
        id: notices
        command: ["qs", "ipc", "-c", "sula", "call", "notices", "count"]
        stdout: StdioCollector { onStreamFinished: root.kept = parseInt(text) || 0 }
    }
    readonly property string machine: [network, charge, kept === 1 ? "1 notification" : kept > 1 ? kept + " notifications" : ""]
        .filter(part => part !== "").join("  ·  ")
    readonly property var player: Mpris.players.values.find(p => p.isPlaying && !p.dbusName.endsWith("playerctld")) ?? null

    // The ink of "00:00", in em of its line, for the font of the time: measured large, as it comes in whole pixels

    TextMetrics {
        id: timeInk
        text: "00:00"
        font { family: root.timeFont; weight: Theme.strongWeight; pixelSize: 1000; features: { "tnum": 1 } }
    }
    FontMetrics { id: timeLine; font { family: root.timeFont; weight: Theme.strongWeight; pixelSize: 1000 } }
    readonly property rect ink: timeInk.tightBoundingRect
    readonly property real em: fieldWidth / (Math.max(1, ink.width) / 1000)

    component T: Label {
        font.family: root.font
        color: root.text
    }

    component Side: T {
        anchors { right: parent.right; rightMargin: root.edge; bottom: parent.bottom }
        width: Math.min(implicitWidth, parent.width - 3 * root.edge - root.fieldWidth)
        elide: Text.ElideRight
        color: root.dimmed
        font.pixelSize: root.smallSize
    }

    component Face: Item {
        id: face

        MouseArea {   // no pointer
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.BlankCursor
            onPositionChanged: root.stir()
            onPressed: { root.stir(); field.forceActiveFocus(); }
        }

        Image {
            anchors.fill: parent
            source: root.picture ? "file://" + root.picture : ""
            fillMode: Image.PreserveAspectCrop
            smooth: true   // small and blurred already: scaling it up blurs it more, for free
            opacity: Math.max(0, Math.min(1, shown.value))
        }

        Item {
            id: all
            anchors.fill: parent
            opacity: Math.max(0, Math.min(1, shown.value))
            scale: 0.96 + 0.04 * shown.still(1)

            Rectangle {
                id: tile
                x: root.edge + shake.value
                y: parent.height - root.bottom - height
                width: root.fieldWidth
                height: Theme.tileHeight
                radius: Theme.tileRadius
                color: root.highlight

                Spring { id: shake; stiffness: Theme.shakeStiffness; damping: Theme.shakeDamping }
                RefusedGlow { id: glow }
                Connections {
                    target: root
                    function onRefused() { shake.velocity = -Theme.shakeSpeed; shake.start(); glow.flash(); }
                    function onTypedChanged() { if (field.text !== root.typed) field.text = root.typed; }
                }

                PasswordInput {
                    id: field
                    anchors { fill: parent; leftMargin: root.inset - pitch / 2; rightMargin: 12 + mark.width + 8 }
                    dot: 8
                    ink: root.text
                    cursorDelegate: Item {}   // as on the login; and a pulse would draw every screen for as long as it is locked
                    focus: true
                    readOnly: root.checking || root.leaving
                    property int written: 0   // its length at the last edit, to tell deleting from writing
                    onTextEdited: {
                        root.tell(["typed", String(text === "" || text.length < written)]);
                        root.typed = text;
                    }
                    onTextChanged: written = text.length
                    onAccepted: root.submit()
                    Keys.onPressed: event => { root.stir(); if (event.key === Qt.Key_Escape) root.typed = ""; }
                    Component.onCompleted: { text = root.typed; forceActiveFocus(); }
                }
                T {
                    anchors { left: parent.left; leftMargin: root.inset; verticalCenter: parent.verticalCenter }
                    visible: field.text === "" && !root.checking
                    text: root.question || "Password"
                    color: root.disabled
                    font.pixelSize: root.fieldSize
                }
                Icon {
                    id: mark
                    anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                    path: Icons.fingerprint
                    size: 20
                    color: root.dimmed
                    opacity: Math.max(0, Math.min(1, ready.value))
                    visible: opacity > 0.01
                    Spring { id: ready; target: root.reader && !root.checking ? 1 : 0 }
                }
                Wheel {   // while PAM checks
                    anchors { right: parent.right; rightMargin: 12 + (mark.width - width) / 2; verticalCenter: parent.verticalCenter }
                    ink: root.dimmed
                    turning: root.checking
                }
            }
            T {
                x: root.edge
                y: tile.y + tile.height + 10
                width: root.fieldWidth * 2
                text: root.said
                color: Theme.refused
                font.pixelSize: root.smallSize
                wrapMode: Text.Wrap
                maximumLineCount: 2
            }

            T {   // the time, its ink as wide as the field
                id: time
                x: root.edge - Math.round(root.em * root.ink.x / 1000)
                y: tile.y - 36 - Math.round(root.em * (timeLine.ascent + root.ink.y + root.ink.height) / 1000)
                text: root.clockText(clock.now, "HH:mm")
                verticalAlignment: Text.AlignTop
                font { family: root.timeFont; weight: Theme.strongWeight; pixelSize: Math.round(root.em) }
            }
            T {
                id: date
                x: name.x
                y: time.y + Math.round(root.em * (timeLine.ascent + root.ink.y) / 1000) - 30 - height
                text: root.clockText(clock.now, "dddd, d MMMM")
                color: root.dimmed
                font.pixelSize: root.nameSize
            }
            T {
                id: name
                x: root.edge + (photo.visible ? photo.width + 12 : 0)
                y: date.y - 26
                text: Quickshell.env("USER") ?? ""
                font { weight: Theme.strongWeight; pixelSize: root.nameSize }
            }
            ClippingRectangle {
                id: photo
                x: root.edge
                y: Math.round((name.y + date.y + date.height - height) / 2)
                width: 44
                height: width
                radius: width / 2
                color: "transparent"
                border { width: 1; color: root.outline }
                contentUnderBorder: true
                visible: portrait.status === Image.Ready
                Image {
                    id: portrait
                    anchors.fill: parent
                    source: root.face ? "file://" + root.face : ""
                    sourceSize: Qt.size(128, 128)
                    fillMode: Image.PreserveAspectCrop
                    mipmap: true
                }
            }

            // The other corner: what is playing, and the state of the machine on the line of the field's bottom
            Side {
                anchors.bottomMargin: root.bottom + 43
                text: root.player?.trackTitle ?? ""
                color: root.text
                font.pixelSize: root.fieldSize
            }
            Side { anchors.bottomMargin: root.bottom + 23; text: root.player?.trackArtist ?? "" }
            Side { anchors.bottomMargin: root.bottom - 4; text: root.machine }
        }
    }
    function clockText(date, format) { return date.toLocaleString(Qt.locale("en_GB"), format); }
}
