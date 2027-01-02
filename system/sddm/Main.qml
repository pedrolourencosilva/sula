import QtQuick
import QtQuick.Shapes
import Qt.labs.folderlistmodel
import QtQuick.Effects

// sula's login screen: the same look as its lock screen (scripts/lock-screen), so logging in and
// unlocking feel like one thing. A greeter cannot import Quickshell, so the values of
// common/Theme.qml and the spring of common/Spring.qml are copied here.
// Sizes are in sula's units times the scale Hyprland gives this screen: SDDM runs on X11, which
// has no scales and other names for the screens, so lock-screen leaves them in /var/lib/sula/<user>/scales
// as names of empty files: "<width>x<height>@<scale>@<model>". Without them, scale 1. Each person has
// their own folder (made by root for them), with their scales and their wallpaper: the login shows
// those of the person chosen, and their fonts (below).
Rectangle {
    id: root
    width: 1920
    height: 1080
    color: "#0c1012"   // under the wallpaper, and in its place when there is none

    readonly property color text: Qt.rgba(1, 1, 1, 0.92)
    readonly property color dimmed: Qt.rgba(1, 1, 1, 0.60)
    readonly property color disabled: Qt.rgba(1, 1, 1, 0.35)
    readonly property color highlight: Qt.rgba(1, 1, 1, 0.14)
    readonly property color alert: "#ff6961"
    // The system's font, as fontconfig gives it to the chosen person: the greeter runs
    // as another user, who does not see their fontconfig, so lock-screen leaves the families in
    // /var/lib/sula/<user>/font as names of empty files: "text@<family>", and "display@<family>" for the
    // time. Without them, this user's own.
    property string font: "sans-serif"
    property string timeFont: font
    FolderListModel {
        id: fonts
        folder: root.person ? "file:///var/lib/sula/" + root.person.login + "/font" : ""
        showDirs: false
        onFolderChanged: root.findFonts()
        onStatusChanged: if (status === FolderListModel.Ready) root.findFonts()
        onCountChanged: if (status === FolderListModel.Ready) root.findFonts()
    }
    function findFonts() {
        let text = "", display = "";
        for (let i = 0; i < fonts.count; i++) {
            const name = fonts.get(i, "fileName");
            const at = name.indexOf("@");
            if (at < 0) continue;
            if (name.slice(0, at) === "text") text = name.slice(at + 1);
            if (name.slice(0, at) === "display") display = name.slice(at + 1);
        }
        font = text || "sans-serif";
        timeFont = display || font;
    }
    // The ink of "00:00" in tabular figures, in em of its line, for the time's font: the time is as wide
    // as the field in ink, whatever the font
    TextMetrics {
        id: timeInk
        text: "00:00"
        font { family: root.timeFont; weight: Font.DemiBold; pixelSize: 1000; features: { "tnum": 1 } }
    }
    FontMetrics {
        id: timeLine
        font { family: root.timeFont; weight: Font.DemiBold; pixelSize: 1000 }
    }
    // (measured at 1000 px: the ink rectangle comes in whole pixels)
    readonly property real timeWidth: Math.max(1, timeInk.tightBoundingRect.width) / 1000
    readonly property real timeLeft: timeInk.tightBoundingRect.x / 1000
    readonly property real timeTop: (timeLine.ascent + timeInk.tightBoundingRect.y) / 1000
    readonly property real timeBottom: (timeLine.ascent + timeInk.tightBoundingRect.y + timeInk.tightBoundingRect.height) / 1000

    // The layout, as in lock-screen
    readonly property real edge: 96 * s        // from the sides
    readonly property real bottomGap: 72 * s      // from the bottom
    readonly property real fieldWidth: 320 * s
    readonly property real fieldHeight: 40 * s   // Theme.tileHeight
    readonly property real inset: 20 * s       // the text in the field; the first dot is centred there
    readonly property real dot: 8 * s

    // This screen's scale, in the units this greeter draws in. On X11 those are the screen's own
    // pixels; in the test mode, under Hyprland, they are already scaled. So: the scale of the file
    // times how many of these units one pixel of the screen is.
    property real unitsPerPixel: 1
    readonly property real s: sized.value * unitsPerPixel
    // Changing to a person with other scales resizes everything with the spring
    Spring { id: sized; value: 1; target: 1 }
    property bool scaled: false   // the first scale is taken as it is, not grown into
    function px(v) { return Math.round(v * s); }
    FolderListModel {
        id: scales
        folder: root.person ? "file:///var/lib/sula/" + root.person.login + "/scales" : ""
        showDirs: false
        onStatusChanged: if (status === FolderListModel.Ready) root.findScale()
        onCountChanged: if (status === FolderListModel.Ready) root.findScale()
    }
    // By model (the names of the screens differ between X11 and Wayland), else by size
    function findScale() {
        let found = null;
        for (let i = 0; i < scales.count; i++) {
            const [res, value, model] = scales.get(i, "fileName").split("@");
            const [w, h] = res.split("x").map(Number);
            if (!(Number(value) > 0) || !(w > 0)) continue;
            const entry = { scale: Number(value), width: w };
            if (model && model === Screen.model) { found = entry; break; }
            if (!found && w === Screen.width && h === Screen.height) found = entry;
        }
        const scale = found ? found.scale : 1;
        if (found) unitsPerPixel = Screen.width / found.width;
        if (!scaled) { sized.value = scale; scaled = true; }
        sized.target = scale;
    }

    // Who logs in: the last one, and the others in turn when the name is clicked
    property int user: userModel.lastIndex >= 0 ? userModel.lastIndex : 0
    readonly property var person: people.count ? people.itemAt(user) : null
    Repeater {
        id: people
        model: userModel
        Item { readonly property string login: model.name; readonly property string icon: model.icon }
    }

    // What starts after the login: the last session used, or another chosen from its menu (or with Left/Right)
    property int session: sessionModel.lastIndex >= 0 ? sessionModel.lastIndex : 0
    Repeater {
        id: sessions
        model: sessionModel
        Item { readonly property string label: model.name }
    }
    // The middle of the capitals, in em from the top of a line: a symbol and the text beside it share it (common/TextLine.qml)
    TextMetrics { id: capital; text: "H"; font { family: root.font; weight: Font.Medium; pixelSize: 1000 } }
    FontMetrics { id: capitalLine; font: capital.font }
    readonly property real textMiddle: (capitalLine.ascent + capital.tightBoundingRect.y + capital.tightBoundingRect.height / 2) / 1000

    // Moves `value` towards `target` like a spring (common/Spring.qml): 0.4 s, almost no bounce.
    // Runs only while moving.
    component Spring: FrameAnimation {
        id: spring
        property real target: 0
        property real value: 0
        property real velocity: 0
        property real from: 0
        property real stiffness: 247   // Theme.springStiffness
        property real damping: 28      // Theme.springDamping
        onTargetChanged: { from = value; start(); }
        onTriggered: {
            const dt = Math.min(frameTime, 0.032) / 4;
            for (let i = 0; i < 4; i++) {
                velocity += (spring.stiffness * (target - value) - spring.damping * velocity) * dt;
                value += velocity * dt;
            }
            const tiny = Math.min(0.5, 0.002 * Math.max(1, Math.abs(target - from)));
            if (Math.abs(target - value) < tiny && Math.abs(velocity) < tiny * 10) {
                stop(); velocity = 0; value = target;
            }
        }
    }
    Spring { id: shown; target: 1 }   // everything comes in together, and goes out on success
    // The field, after a wrong password: the shake people know, with its own spring (Theme.shake*)
    Spring { id: shake; stiffness: 1936; damping: 17 }
    Spring { id: blush }              // the red that passes through it with the shake (common/RefusedGlow.qml)
    Spring { id: bump }               // the name, when it changes to another person
    Spring { id: sessionBump }        // the session, when it changes to another
    Spring { id: waiting; target: root.checking ? 1 : 0 }   // the wheel, while PAM checks

    property bool checking: false
    property string menu: ""   // the one that is open: "power" or "session"
    onMenuChanged: if (menu === "") password.forceActiveFocus()

    component T: Text {
        color: root.text
        renderType: Text.CurveRendering
        font.family: root.font
        font.weight: Font.Medium
        font.features: { "tnum": 1 }
    }

    // The choices, as sula's right click menus (ContextMenu, MenuReveal, Blink): over what was clicked, all there at once,
    // and they fade as they go. The line that was clicked blinks first. In a list to choose from, the chosen one has a tick.
    component Choices: Rectangle {
        id: choices
        property Item from
        property bool open: false
        property bool list: false
        property int chosen: -1    // its place in the list: not in the options, which would make every line anew
        property var options: []   // { label, run }
        // Over the middle of a symbol. A list ends with the text that opens it, its tick under the same edge:
        // that edge stays when another choice makes the text longer or shorter.
        readonly property real origin: list ? width - root.px(6 + 10) : width / 2
        readonly property real widest: {
            let most = 0;
            for (const option of options) most = Math.max(most, ruler.advanceWidth(option.label));
            return most * root.px(15) / 1000;
        }
        FontMetrics { id: ruler; font { family: root.font; weight: choices.list ? Font.DemiBold : Font.Medium; pixelSize: 1000 } }
        Spring {
            id: reveal
            stiffness: 730   // Theme.fadeStiffness
            damping: 54      // Theme.fadeDamping
            target: choices.open ? 1 : 0
            onTargetChanged: if (target > 0) { stop(); velocity = 0; value = target; }
        }
        // The one that was clicked goes off and on again, and then it is done
        property int taken: -1
        property bool off: false
        onOpenChanged: { blink.stop(); off = false; if (open) taken = -1; }
        function take(index) { taken = index; off = true; blink.restart(); }
        Timer {
            id: blink
            interval: choices.off ? 70 : 45   // Theme.blinkOff, Theme.blinkOn
            onTriggered: {
                if (choices.off) { choices.off = false; restart(); return; }
                const run = choices.options[choices.taken].run;
                root.menu = "";
                run();
            }
        }
        x: from.x + (list ? from.width : from.width / 2) - origin
        anchors.bottom: power.top
        anchors.bottomMargin: root.px(16)
        width: Math.min(Math.ceil(widest), root.px(320)) + root.px(20 + 12) + (list ? root.px(15 + 16) : 0)
        height: lines.implicitHeight + root.px(12)
        radius: root.px(12)
        color: root.highlight
        border { width: Math.max(1, root.px(1)); color: Qt.rgba(1, 1, 1, 0.12) }   // Theme.outline
        opacity: Math.max(0, Math.min(1, reveal.value))
        visible: opacity > 0.005

        Column {
            id: lines
            x: root.px(6); y: root.px(6)
            Repeater {
                model: choices.options
                Item {
                    id: line
                    required property var modelData
                    required property int index
                    readonly property bool chosen: choices.list && index === choices.chosen
                    width: choices.width - root.px(12)
                    height: root.px(30)
                    Rectangle {
                        anchors.fill: parent
                        radius: root.px(7)
                        color: Qt.rgba(1, 1, 1, 0.07)   // Theme.selection
                        border { width: Math.max(1, root.px(1)); color: Qt.rgba(1, 1, 1, 0.18) }   // Theme.selectionLine
                        visible: choices.taken < 0 ? mouse.containsMouse : choices.taken === line.index && !choices.off
                    }
                    T {
                        id: label
                        x: root.px(10)
                        y: line.height / 2 - root.textMiddle * font.pixelSize
                        width: line.width - root.px(20) - (choices.list ? root.px(15 + 16) : 0)
                        elide: Text.ElideRight
                        text: line.modelData.label
                        color: !choices.list || line.chosen || mouse.containsMouse ? root.text : root.dimmed
                        font.weight: line.chosen ? Font.DemiBold : Font.Medium
                        font.pixelSize: root.px(15)
                    }
                    Shape {
                        opacity: Math.max(0, Math.min(1, tick.value))
                        visible: opacity > 0.01
                        Spring { id: tick; target: line.chosen ? 1 : 0 }
                        x: line.width - root.px(10) - width
                        y: (line.height - height) / 2
                        width: root.px(15)
                        height: width
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            fillColor: root.text
                            strokeWidth: -1
                            scale: Qt.size(root.px(15) / 24, root.px(15) / 24)
                            PathSvg { path: "m9.55 15.15l8.475-8.475q.3-.3.7-.3t.7.3t.3.713t-.3.712l-9.175 9.2q-.3.3-.7.3t-.7-.3L4.55 13q-.3-.3-.288-.712t.313-.713t.713-.3t.712.3z" }   // Icons.check
                        }
                    }
                    MouseArea {
                        id: mouse
                        anchors.fill: parent
                        enabled: choices.open && choices.taken < 0
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: choices.take(line.index)
                    }
                }
            }
        }
    }

    // The chosen person's wallpaper, written by their sula: small, blurred and darkened already.
    // Two images, so that changing person fades the new one in over the old one; the old one stays
    // under it until it is fully there, and goes if the new person has none (the colour shows).
    readonly property string wallpaper: person ? "file:///var/lib/sula/" + person.login + "/login-wallpaper.jpg" : ""
    property int front: 0
    onWallpaperChanged: {
        front = 1 - front;
        const wall = walls.itemAt(front);
        if (wall) wall.source = wallpaper;   // else the image takes it when it is made
    }
    Item {   // its own, so that the images' z orders only them
        anchors.fill: parent
        Repeater {
            id: walls
            model: 2
            Image {
                id: wall
                required property int index
                readonly property bool onTop: root.front === index
                readonly property Item other: walls.count === 2 ? walls.itemAt(1 - index) : null
                readonly property real level: fade.value   // not `shown`: that is the id of root's spring
                anchors.fill: parent
                fillMode: Image.PreserveAspectCrop
                asynchronous: true
                smooth: true   // the image is small and already blurred: scaling it up blurs it more, for free
                z: onTop ? 1 : 0
                opacity: fade.value
                Component.onCompleted: if (onTop) source = root.wallpaper
                Spring {
                    id: fade
                    target: wall.status !== Image.Ready ? 0
                        : wall.onTop ? 1
                        : wall.other && (wall.other.status === Image.Loading
                            || (wall.other.status === Image.Ready && wall.other.level < 1)) ? 1 : 0
                }
            }
        }
    }

    Item {
        anchors.fill: parent
        opacity: shown.value
        scale: 0.96 + 0.04 * shown.value

        // The corner: the person, the date, the time, the field
        Item {
            id: corner
            x: root.edge
            width: root.fieldWidth
            height: parent.height - root.bottomGap

            Rectangle {
                id: field
                x: shake.value * root.s
                anchors.bottom: parent.bottom
                width: root.fieldWidth
                height: root.fieldHeight
                radius: root.px(10)   // Theme.tileRadius
                color: root.highlight

                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: root.alert
                    opacity: 0.4 * Math.max(0, Math.min(1, blush.value))   // Theme.refusedTint
                    visible: opacity > 0.002
                }
                TextInput {   // takes the keys; what it holds shows as the dots
                    id: password
                    anchors.fill: parent
                    opacity: 0
                    echoMode: TextInput.Password
                    cursorVisible: false
                    cursorDelegate: Item {}
                    focus: true
                    readOnly: root.checking
                    property int written: 0   // its length at the last edit, to tell deleting from writing
                    onTextEdited: { if (typing.item) typing.item.play(text === "" || length < written); written = length; }
                    onTextChanged: if (text === "") written = 0
                    onAccepted: {
                        if (root.menu !== "") { root.menu = ""; return; }
                        if (text === "" || !root.person || root.checking) return;
                        root.checking = true;
                        sddm.login(root.person.login, text, root.session);
                    }
                    // A count as the model would make every dot anew at each key: they stay once made, at no size
                    onLengthChanged: { while (dots.count < length) dots.append({}); }
                    Keys.onEscapePressed: root.menu = ""
                    Keys.onUpPressed: root.menu === "session" ? root.start(root.session - 1) : root.next(-1)
                    Keys.onDownPressed: root.menu === "session" ? root.start(root.session + 1) : root.next(1)
                    Keys.onLeftPressed: root.start(root.session - 1)
                    Keys.onRightPressed: root.start(root.session + 1)
                }
                Row {   // as hyprlock draws them: 8 across, 4.8 apart, the first centred on the text
                    x: root.inset - root.dot / 2
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: Math.floor(root.dot * 0.6)
                    Repeater {
                        model: ListModel { id: dots }
                        Rectangle {
                            id: mark
                            required property int index
                            width: root.dot
                            height: root.dot
                            radius: width / 2
                            color: root.text
                            scale: Math.max(0, size.value)   // not `visible`: the row would close up
                            Spring { id: size; stiffness: 6000; damping: 155; target: mark.index < password.length ? 1 : 0 }   // Theme.quick*
                        }
                    }
                }
                T {
                    x: root.inset
                    anchors.verticalCenter: parent.verticalCenter
                    visible: password.text === "" && !root.checking   // while PAM checks, only the wheel
                    text: "Password"
                    color: root.disabled
                    font.pixelSize: root.px(15)
                }
                // The wheel, while PAM checks: it turns at an even pace (a state that lasts, not a
                // change) and comes and goes with the spring.
                Shape {
                    id: wheel
                    width: root.px(16)
                    height: width
                    anchors.right: parent.right
                    anchors.rightMargin: root.px(12)
                    anchors.verticalCenter: parent.verticalCenter
                    opacity: waiting.value
                    scale: 0.6 + 0.4 * waiting.value
                    visible: opacity > 0.01
                    preferredRendererType: Shape.CurveRenderer
                    FrameAnimation {
                        running: wheel.visible
                        onTriggered: wheel.rotation = (wheel.rotation + 360 * frameTime) % 360   // a turn a second
                    }
                    ShapePath {
                        strokeColor: root.dimmed
                        strokeWidth: Math.max(1, root.px(2))
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        PathAngleArc {
                            centerX: wheel.width / 2
                            centerY: wheel.height / 2
                            radiusX: wheel.width / 2 - root.px(1)
                            radiusY: radiusX
                            startAngle: 0
                            sweepAngle: 270
                        }
                    }
                }
            }

            // The time, in tabular figures, its ink as wide as the field
            T {
                id: clock
                readonly property real em: root.fieldWidth / root.timeWidth
                x: -Math.round(em * root.timeLeft)
                y: field.y - root.px(36) - Math.round(em * root.timeBottom)
                font.family: root.timeFont
                font.weight: Font.DemiBold
                font.pixelSize: Math.round(em)
                verticalAlignment: Text.AlignTop
            }
            T {
                id: date
                x: corner.textX
                y: clock.y + Math.round(clock.em * root.timeTop) - root.px(30) - height
                color: root.dimmed
                font.pixelSize: root.px(17)
            }
            // The person's picture, left of the name and the date, as on the lock screen. SDDM's own
            // grey face stands for "none": then nothing, and the text starts at the edge.
            readonly property bool hasPhoto: photo.status === Image.Ready
            readonly property real textX: hasPhoto ? root.px(44 + 12) : 0
            Item {
                width: root.px(44)
                height: width
                y: Math.round(name.y + (date.y + date.height - name.y - height) / 2)
                visible: corner.hasPhoto
                Image {
                    id: photo
                    anchors.fill: parent
                    source: root.person && !root.person.icon.endsWith("/.face.icon") ? root.person.icon : ""
                    sourceSize: Qt.size(width * 2, height * 2)
                    fillMode: Image.PreserveAspectCrop
                    smooth: true
                    mipmap: true
                    visible: false
                }
                Rectangle { id: circle; anchors.fill: parent; radius: width / 2; visible: false; layer.enabled: true; layer.smooth: true }
                MultiEffect { anchors.fill: parent; source: photo; maskEnabled: true; maskSource: circle; maskThresholdMin: 0.5; maskSpreadAtMin: 1 }
                Rectangle {   // Theme.outline
                    anchors.fill: parent
                    radius: width / 2
                    color: "transparent"
                    border { width: Math.max(1, root.px(1)); color: Qt.rgba(1, 1, 1, 0.12) }
                }
            }
            // The person. With more than one it changes to the next on a click (or Up/Down), and an arrow beside it says so.
            T {
                id: name
                x: corner.textX
                y: date.y - root.px(26) + root.px(6) * bump.value
                opacity: 1 - 0.6 * bump.value
                text: root.person ? root.person.login : ""
                color: people.count < 2 || pick.containsMouse ? root.text : root.dimmed   // dimmed only when it can be clicked
                font.weight: Font.DemiBold
                font.pixelSize: root.px(17)
                MouseArea {
                    id: pick
                    anchors.fill: parent
                    anchors.margins: -root.px(8)
                    anchors.rightMargin: -root.px(8 + 6 + 17)   // the arrow too
                    enabled: people.count > 1
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.next(1)
                }
                Shape {
                    visible: people.count > 1
                    anchors { left: parent.right; leftMargin: root.px(6); verticalCenter: parent.verticalCenter }
                    width: root.px(17)
                    height: width
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: name.color
                        strokeWidth: -1
                        scale: Qt.size(root.px(17) / 24, root.px(17) / 24)
                        PathSvg { path: "M7.41 8.29 12 12.88l4.59-4.59L18 9.71l-6 6-6-6z" }   // Icons.chevronRight, turned
                    }
                }
            }
        }
        // Once a minute, on the minute
        Timer {
            running: true
            triggeredOnStart: true
            onTriggered: {
                const now = new Date();
                clock.text = now.toLocaleTimeString(Qt.locale("C"), "HH:mm");
                date.text = now.toLocaleDateString(Qt.locale("en_GB"), "dddd, d MMMM");
                interval = 60000 - now.getSeconds() * 1000 - now.getMilliseconds() + 50;
                restart();
            }
        }

        // The other corner: the power symbol, its bottom on the bottom of the field (the symbol ends 2
        // units above the bottom of its 24-unit grid). A click opens the choices above it: one click
        // alone never turns the computer off.
        Shape {
            id: power
            visible: sddm.canPowerOff || sddm.canReboot
            anchors.right: parent.right
            anchors.rightMargin: root.edge
            anchors.bottom: parent.bottom
            anchors.bottomMargin: root.bottomGap - height * 2 / 24   // not rounded: it would leave the line of the field
            width: root.px(20)
            height: width
            preferredRendererType: Shape.CurveRenderer
            // It grows under the pointer and gives a little when pressed, both on a spring (Theme.quick*, the usual one)
            scale: 1 + 0.12 * hover.value - 0.1 * push.value
            Spring { id: hover; stiffness: 6000; damping: 155; target: press.containsMouse || root.menu === "power" ? 1 : 0 }
            Spring { id: push; target: press.pressed ? 1 : 0 }
            ShapePath {
                fillColor: press.containsMouse || root.menu === "power" ? root.text : root.dimmed
                strokeWidth: -1
                scale: Qt.size(power.width / 24, power.width / 24)
                PathSvg { path: "M12 22q-2.075 0-3.9-.788t-3.175-2.137T2.788 15.9T2 12q0-1.825.613-3.463T4.3 5.6q.275-.35.663-.325t.662.275t.363.65t-.263.825q-.8 1.025-1.263 2.288T4 12q0 3.35 2.325 5.675T12 20t5.675-2.325T20 12q0-1.425-.462-2.687t-1.263-2.288q-.35-.425-.262-.825t.362-.65t.663-.275t.662.325q1.075 1.3 1.688 2.938T22 12q0 2.075-.788 3.9t-2.137 3.175t-3.175 2.138T12 22m-.712-9.287Q11 12.425 11 12V3q0-.425.288-.712T12 2t.713.288T13 3v9q0 .425-.288.713T12 13t-.712-.288" }
            }
            MouseArea {
                id: press
                anchors.fill: parent
                anchors.margins: -root.px(10)
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.menu = "power"
            }
        }

        // What will start, left of the power symbol. Only with more than one session to choose from.
        T {
            id: starts
            visible: sessions.count > 1
            x: (power.visible ? power.x - root.px(20) : power.x + power.width) - width
            y: power.y + power.height / 2 - root.textMiddle * font.pixelSize + root.px(6) * sessionBump.value
            width: Math.min(implicitWidth, root.px(320))
            elide: Text.ElideRight
            opacity: 1 - 0.6 * sessionBump.value
            text: sessions.count > root.session ? sessions.itemAt(root.session).label : ""
            color: which.containsMouse || root.menu === "session" ? root.text : root.dimmed
            font.pixelSize: root.px(15)
            MouseArea {
                id: which
                anchors.fill: parent
                anchors.margins: -root.px(8)
                enabled: !root.checking
                hoverEnabled: true
                cursorShape: Qt.PointingHandCursor
                onClicked: root.menu = "session"
            }
        }

        MouseArea {   // while the choices are open, a click anywhere else only closes them
            anchors.fill: parent
            enabled: root.menu !== ""
            onClicked: root.menu = ""
        }

        Choices {
            from: power
            open: root.menu === "power"
            options: [
                { label: "Restart", can: sddm.canReboot, run: () => sddm.reboot() },
                { label: "Shut Down", can: sddm.canPowerOff, run: () => sddm.powerOff() }
            ].filter(option => option.can)
        }
        Choices {
            from: starts
            open: root.menu === "session"
            list: true
            chosen: root.session
            options: {
                const all = [];
                for (let i = 0; i < sessions.count; i++)
                    all.push({ label: sessions.itemAt(i)?.label ?? "", run: () => root.start(i) });
                return all;
            }
        }
    }

    function start(index) {
        if (sessions.count < 2 || checking) return;
        const to = (index + sessions.count) % sessions.count;
        if (to === session) return;
        session = to;
        sessionBump.value = 1;   // the new name rises into place, as the person's does
        sessionBump.start();
    }
    function next(step) {
        if (people.count < 2 || checking) return;
        user = (user + step + people.count) % people.count;
        bump.value = 1;   // the new name rises into place
        bump.start();
        password.forceActiveFocus();
    }

    // Keep multimedia optional. Only the screen that submitted the request plays.
    Loader {
        id: refusal
        active: false
        source: "Refusal.qml"
        onLoaded: item.play()
    }
    Loader { id: typing; source: "Typing.qml" }   // ready before the first key
    Connections {
        target: sddm
        function onLoginFailed() {
            if (root.checking) {
                if (refusal.item) refusal.item.play();
                else refusal.active = true;
            }
            root.checking = false;
            password.text = "";
            shake.velocity = -620;   // Theme.shakeSpeed: three swings in about 0.4 s
            shake.start();
            blush.velocity = 40;   // Theme.refusedSpeed
            blush.start();
        }
        function onLoginSucceeded() { root.checking = false; shown.target = 0; }
    }

    Component.onCompleted: { shown.value = 0; shown.start(); password.forceActiveFocus(); }
}
