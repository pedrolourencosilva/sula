import QtQuick
import qs.common
import qs.common.options
import qs.services

// What a device that pairs with a code asks: the number to compare, to type on it or to write here.
// Alone in a menu when the other side starts, or in the Bluetooth menu in place of its lists (`turn`).
Item {
    id: page
    property real turn: 1        // 0: the lists show, 1: this does
    property real startY: 10     // where the name leaves from
    property real startInk: Theme.text.a   // and how strong it is there
    readonly property real shift: (startY - 10) * (Accessibility.reduceMotion ? 0 : 1 - turn)
    readonly property real shown: Math.max(0, Math.min(1, turn * 2 - 1))   // after the lists: never two texts over each other

    readonly property string kind: BluetoothLink.kind
    readonly property string phase: BluetoothLink.phase
    readonly property bool writes: kind === "pin" || kind === "passkey"
    readonly property bool plain: kind === "authorize"   // nothing to compare: only the buttons
    readonly property bool wantsKeyboard: writes && phase === "ask"
    onWantsKeyboardChanged: field.begin()
    // The check stays while it goes away, until something else is asked.
    property bool done: false
    onPhaseChanged: if (phase === "accepted") done = true; else if (phase !== "") done = false
    Component.onCompleted: BluetoothLink.shown = true
    Component.onDestruction: closing()
    // Called by MenuHost, which may open again before all of it went away.
    property bool live: true
    function closing() {   // put away without an answer, it is a no
        if (!live) return;
        live = false;
        if (phase === "ask") BluetoothLink.cancel();
        BluetoothLink.shown = false;
    }
    function reopened() { live = true; BluetoothLink.shown = true; }

    implicitWidth: Math.round(280 * Theme.grow)   // as the text
    implicitHeight: buttons.y + buttons.height + 10
    visible: turn > 0.001
    enabled: phase !== ""

    Connections {
        target: BluetoothLink
        function onRefused() {
            shake.velocity = -Theme.shakeSpeed;
            shake.start();
            glow.flash();
        }
    }
    Spring { id: shake; target: 0; stiffness: Theme.shakeStiffness; damping: Theme.shakeDamping }
    Spring { id: drawn; target: page.done ? 1 : 0 }

    Item {
        id: head
        x: 16
        y: 10 + page.shift
        width: parent.width - 32
        height: Theme.menuRowHeight
        transform: Translate { x: page.plain ? shake.value : 0 }

        Icon {
            anchors.verticalCenter: parent.verticalCenter
            opacity: page.shown
            path: BluetoothLink.iconOf(BluetoothLink.asker)
        }
        Label {   // the line's own name, on its way up
            x: Theme.menuIndent
            width: parent.width - x - (page.plain ? Theme.smallIconSize + 10 : 0)
            height: parent.height
            elide: Text.ElideRight
            text: BluetoothLink.asker?.name ?? "Unknown device"
            color: Qt.alpha(Theme.text, page.startInk + (Theme.text.a - page.startInk) * Math.max(0, Math.min(1, page.turn)))
        }
    }
    Label {
        id: detail
        x: 16 + Theme.menuIndent
        y: head.y + head.height
        width: parent.width - x - 16
        wrapMode: Text.Wrap
        color: Theme.dimmed
        opacity: page.shown * Math.max(0, 1 - 2 * drawn.value)
        text: page.kind === "show" ? "Type this on it, then Enter"
            : page.writes ? "Write the code of this device"
            : page.plain ? "Pair with this computer?"
            : BluetoothLink.incoming ? "Wants to pair. Same number there?" : "Is it the same number there?"
    }

    Label {
        x: detail.x
        y: detail.y
        color: Theme.dimmed
        opacity: page.shown * Math.max(0, Math.min(1, 2 * drawn.value - 1))
        text: "Paired"
    }

    Rectangle {
        id: plate
        visible: !page.plain
        x: 16
        y: detail.y + detail.height + 10
        width: parent.width - 32
        height: page.plain ? 0 : Math.max(Theme.settingsItem, number.implicitHeight + 12)
        radius: Theme.tileRadius
        color: Theme.highlight
        opacity: page.shown
        transform: Translate { x: shake.value }

        RefusedGlow { id: glow }

        Row {
            id: number
            anchors.centerIn: parent
            visible: !page.writes
            opacity: Math.max(0, 1 - drawn.value)
            spacing: 3
            Repeater {
                model: page.writes ? "" : BluetoothLink.code.split("")
                Label {
                    id: digit
                    required property int index
                    required property string modelData
                    // On a keyboard that tells its keys, each one typed lights the next figure.
                    readonly property bool typed: BluetoothLink.entered < 0 || index < BluetoothLink.entered
                    rightPadding: index === 2 && BluetoothLink.code.length === 6 ? 8 : 0
                    text: modelData
                    font.pixelSize: BluetoothLink.code.length > 8 ? Theme.largeFontSize : Theme.codeFontSize
                    font.weight: Theme.strongWeight
                    color: Qt.alpha(Theme.text, Theme.disabled.a + (Theme.text.a - Theme.disabled.a) * Math.max(0, Math.min(1, lit.value)))
                    QuickSpring { id: lit; atOnce: true; target: digit.typed ? 1 : 0 }
                }
            }
        }
        PasswordInput {
            id: field
            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
            visible: page.writes
            enabled: page.wantsKeyboard
            opacity: Math.max(0, 1 - drawn.value)
            hidden: false
            horizontalAlignment: TextInput.AlignHCenter
            font.pixelSize: Theme.codeFontSize
            font.weight: Theme.strongWeight
            maximumLength: page.kind === "passkey" ? 6 : 16
            validator: RegularExpressionValidator { regularExpression: page.kind === "passkey" ? /[0-9]*/ : /[0-9A-Za-z]*/ }
            Component.onCompleted: begin()
            function begin() { if (page.wantsKeyboard) { text = ""; forceActiveFocus(); } }
            property int written: 0   // its length at the last edit, to tell deleting from writing
            onTextEdited: { Cove.typed(text === "" || text.length < written); written = text.length; }
            onTextChanged: if (text === "") written = 0
            onAccepted: page.agree()
            Keys.onEscapePressed: BluetoothLink.cancel()
        }
    }
    Icon {   // in the place of the number, or beside the name where there is none
        path: Icons.check
        size: page.plain ? Theme.smallIconSize : Theme.largeIconSize
        x: page.plain ? head.x + head.width - width : plate.x + (plate.width - width) / 2
        y: page.plain ? head.y + (head.height - height) / 2 : plate.y + (plate.height - height) / 2
        visible: drawn.value > 0.01
        opacity: Math.min(1, drawn.value) * page.shown
        scale: 0.5 + 0.5 * drawn.still(1)
    }
    Wheel {
        x: page.plain ? head.x + head.width - width : plate.x + plate.width - width - 12
        y: page.plain ? head.y + (head.height - height) / 2 : plate.y + (plate.height - height) / 2
        turning: page.phase === "wait"
    }

    function agree() {
        if (phase !== "ask") return;
        if (!writes) BluetoothLink.accept();
        else if (field.text !== "") BluetoothLink.answer(field.text);
    }
    Row {
        id: buttons
        anchors { right: parent.right; rightMargin: 16 }
        y: (page.plain ? detail.y + detail.height : plate.y + plate.height) + 10
        spacing: 4
        opacity: page.shown
        Button {
            text: BluetoothLink.incoming && page.kind !== "show" ? "Ignore" : "Cancel"
            here: page.phase === "ask" || page.phase === "wait"
            onClicked: BluetoothLink.cancel()
        }
        Button {
            visible: page.kind !== "show"
            text: "Pair"
            strong: true
            here: page.phase === "ask"
            ready: !page.writes || field.text !== ""
            onClicked: page.agree()
        }
    }

    component Button: Item {
        id: button
        property string text: ""
        property bool strong: false
        property bool here: true    // fades in its place: nothing beside it moves
        property bool ready: true
        signal clicked()

        implicitWidth: label.implicitWidth + 24
        implicitHeight: Theme.menuRowHeight + 2
        enabled: here && ready
        opacity: Math.max(0, Math.min(1, present.value))
        Spring { id: present; target: button.here ? 1 : 0 }

        HoverHandler { id: hover }
        Rectangle {
            anchors.fill: parent
            radius: 7
            color: Theme.highlight
            opacity: Math.max(0, Math.min(1, lit.value)) * push.shade
            transform: Scale { origin.y: button.height / 2; yScale: push.factor }
            QuickSpring { id: lit; quick: true; target: hover.hovered && button.enabled ? 1 : button.strong && button.ready ? 0.6 : 0 }
            PressSpring { id: push; held: mouse.pressed; heldScale: Theme.menuPressScale }
        }
        Label {
            id: label
            anchors.centerIn: parent
            text: button.text
            font.weight: button.strong ? Theme.strongWeight : Theme.normalWeight
            color: !button.ready ? Theme.disabled : button.strong ? Theme.text : Theme.dimmed
        }
        MouseArea {
            id: mouse
            anchors.fill: parent
            onClicked: { Cove.tap(); button.clicked(); }
        }
    }
}
