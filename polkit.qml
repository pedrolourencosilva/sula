// Light on purpose (measured on 2026-12-11, PSS after the first request): without the theme of the
// platform 20 MB less, and drawn by the CPU, without loading the graphics driver, 40 MB less. It
// looks the same.
//@ pragma Env QT_QPA_PLATFORMTHEME=
//@ pragma Env QT_QUICK_BACKEND=software
import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Polkit
import Quickshell.Wayland
import qs.common
import qs.bar

// Asks for the password when an app needs root (mounting a disk, restarting into another system).
// A process of its own, started by a user unit, so that a crash of sula cannot take it down. Glass
// that flows down from the middle of the bar, on the focused screen. Nothing exists while closed.
ShellRoot {
    id: root
    settings.watchFiles: false

    PolkitAgent { id: agent }
    // Hyprland and the windows are read from the start: asked for the first time only when a
    // request comes, they are still empty, and the glass would go to the first screen.
    readonly property var focused: Hyprland.focusedMonitor
    readonly property var windows: ToplevelManager.toplevels
    readonly property var flow: agent.flow

    // Kept while the glass goes back up, when the flow is already gone.
    property string message: ""
    property string screenName: ""
    // A right password: the glass stays a moment while a check draws itself, then goes back up.
    // The app has its answer already; only the glass waits.
    property bool accepted: false   // stays until the next request, so the check goes up with the glass
    property bool holding: false    // the moment the glass waits
    signal refused()
    property bool sent: false       // a password went to PAM and has no answer yet
    readonly property bool checking: sent && open && !accepted
    readonly property bool open: (flow !== null && !flow.isCompleted) || holding
    readonly property bool asking: open && !accepted
    Timer { id: hold; interval: Theme.authHold; onTriggered: root.holding = false }

    onFlowChanged: {
        if (!flow) return;
        message = flow.message;
        accepted = false;
        holding = false;
        sent = false;
        hold.stop();
        if (reveal.value < 0.005) screenName = root.focused?.name ?? "";
    }
    Connections {
        target: root.flow
        function onAuthenticationFailed() {
            root.tell(["refused"]);
            root.sent = false;
            nudge.velocity = -Theme.shakeSpeed;   // the field shakes, as everywhere
            nudge.start();
            root.refused();
        }
        // Measured 2026-12-14: on a right password the flow ends first and only then turns
        // isSuccessful, in the same moment, before it is gone; no authenticationSucceeded comes.
        function onIsSuccessfulChanged() {
            if (!root.flow?.isSuccessful) return;
            root.tell(["accepted"]);
            root.accepted = true;
            root.holding = true;
            hold.restart();
        }
    }

    Spring { id: reveal; target: root.open ? 1 : 0 }
    onOpenChanged: if (!open) tell(["closed"])

    // Tells sula where the glass hangs, so that the bar bends its line around it. Nothing
    // happens if sula is not running.
    function tell(words) {
        const call = teller.createObject(root, { command: ["qs", "ipc", "-c", "sula", "call", "prompt", ...words] });
        call.exited.connect(() => call.destroy());
        call.running = true;
    }
    Component { id: teller; Process {} }
    Spring { id: nudge; target: 0; stiffness: Theme.shakeStiffness; damping: Theme.shakeDamping }

    LazyLoader {
        active: root.open || reveal.value > 0.005

        PanelWindow {
            id: panel
            readonly property int margin: Theme.shadowReach + Theme.shadowDrop   // for the shadow
            readonly property real glassHeight: Math.max(0, tall.value * reveal.value)
            readonly property real corner: Math.min(Theme.menuRadius, glassHeight / 2)
            // Over a full screen window the bar is not there: it comes out of the edge.
            property bool overFullscreen: false
            // Any window full screen there, not only the focused one, and not just maximised.
            Component.onCompleted: {
                overFullscreen = (Hyprland.monitorFor(screen)?.activeWorkspace?.hasFullscreen ?? false)
                    && ToplevelManager.toplevels.values.some(t => t.fullscreen && t.screens.includes(screen));
                if (!overFullscreen && !loose) root.tell(["opened", screen.name, String(Math.round(tall.target))]);
            }

            visible: true
            color: "transparent"
            screen: Quickshell.screens.find(s => s.name === root.screenName) ?? Quickshell.screens[0]
            readonly property bool loose: Place.upright   // as the launcher: in the middle of the screen
            readonly property string side: loose ? "top" : Place.bar
            readonly property real from: loose ? Math.max(0, Math.round((screen.height - content.implicitHeight) / 2) - margin) : 0
            anchors { top: side === "top"; bottom: side === "bottom" }
            margins.top: from
            implicitWidth: Theme.authWidth + 2 * margin
            readonly property bool detached: loose || Options.detachedMenus && !panel.overFullscreen
            implicitHeight: content.implicitHeight + margin + glass.offset
            exclusionMode: overFullscreen || loose ? ExclusionMode.Ignore : ExclusionMode.Normal   // no zone set: that would make it Normal
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "sula-prompt"   // a flat plate (MenuGlass): its blur is Hyprland's, by a rule of its own in Blur
            WlrLayershell.keyboardFocus: root.asking ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
            mask: Region { item: area }

            // Its height follows the content (an error line), never in a jump.
            Spring { id: tall; target: content.implicitHeight }

            MenuGlass {
                id: glass
                side: panel.side
                detached: panel.detached
                offset: panel.loose ? panel.margin : detached ? Options.menuOffset : 0
                high: true
                anchors.fill: parent
                screen: panel.screen
                across: (panel.screen.width - panel.width) / 2
                down: panel.loose ? panel.from : panel.overFullscreen ? 0 : Theme.barHeight
                l: panel.margin
                r: l + Theme.authWidth
                b: panel.glassHeight
                c: panel.corner
            }

            Item {
                id: area
                y: panel.side === "bottom" ? parent.height - glass.offset - height : glass.offset
                x: panel.margin
                width: Theme.authWidth
                height: panel.glassHeight
                clip: true

                ClickGuard {}

                ColumnLayout {
                    id: content
                    // Comes down with the glass.
                    anchors { left: parent.left; right: parent.right; bottom: panel.side === "bottom" ? undefined : parent.bottom; leftMargin: 16; rightMargin: 16 }
                    opacity: Math.max(0, Math.min(1, reveal.value * 1.6 - 0.6))
                    enabled: root.asking
                    spacing: 0

                    RowLayout {
                        Layout.topMargin: 14
                        Layout.fillWidth: true
                        spacing: 10
                        Icon {
                            path: Icons.lock
                            Layout.preferredWidth: width
                            Layout.preferredHeight: height
                        }
                        Label {
                            text: "Authentication required"
                            font.weight: Theme.strongWeight
                            Layout.fillWidth: true
                        }
                    }

                    Label {   // what the app asks for, under the text of the line above
                        text: root.message
                        color: Theme.dimmed
                        wrapMode: Text.Wrap
                        lineHeight: 1.15
                        Layout.topMargin: 4
                        Layout.leftMargin: Theme.menuIndent
                        Layout.fillWidth: true
                    }

                    // Who signs, when more than one may: a click goes to the next.
                    Item {
                        readonly property var identities: root.flow?.identities ?? []
                        visible: identities.length > 1
                        Layout.topMargin: 10
                        Layout.fillWidth: true
                        implicitHeight: Theme.menuRowHeight
                        Label {
                            anchors.verticalCenter: parent.verticalCenter
                            x: Theme.menuIndent
                            text: "As " + (root.flow?.selectedIdentity?.displayName ?? "")
                        }
                        TapHandler {
                            onTapped: {
                                const all = parent.identities;
                                const at = all.indexOf(root.flow.selectedIdentity);
                                root.flow.selectedIdentity = all[(at + 1) % all.length];
                            }
                        }
                    }

                    Rectangle {   // the field
                        Layout.topMargin: 14
                        Layout.fillWidth: true
                        implicitHeight: Theme.tileHeight
                        radius: Theme.tileRadius
                        color: Theme.highlight
                        transform: Translate { x: nudge.value }

                        RefusedGlow {
                            id: glow
                            Connections { target: root; function onRefused() { glow.flash(); } }
                        }

                        PasswordInput {
                            id: field
                            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                            focus: true
                            hidden: !(root.flow?.responseVisible ?? false)
                            Component.onCompleted: forceActiveFocus()
                            property int written: 0   // its length at the last edit, to tell deleting from writing
                            onTextEdited: { root.tell(["typed", String(text === "" || text.length < written)]); written = text.length; }
                            onTextChanged: if (text === "") written = 0
                            onAccepted: panel.submit()
                            Keys.onEscapePressed: root.flow?.cancelAuthenticationRequest()
                        }
                        Icon {   // the check grows in, as icons change (a clip does not hold in a moving field here)
                            anchors { left: parent.left; leftMargin: 10; verticalCenter: parent.verticalCenter }
                            path: Icons.check
                            visible: drawn.value > 0.01
                            opacity: Math.min(1, drawn.value)
                            scale: 0.5 + 0.5 * drawn.value
                            Spring { id: drawn; target: root.accepted ? 1 : 0 }
                        }
                        Wheel {   // while PAM checks
                            anchors { right: parent.right; rightMargin: 12; verticalCenter: parent.verticalCenter }
                            turning: root.checking
                        }
                        Label {
                            anchors { fill: parent; leftMargin: 12; rightMargin: 12 }
                            elide: Text.ElideRight
                            color: Theme.disabled
                            visible: field.text === "" && !root.accepted && !root.checking
                            text: (root.flow?.inputPrompt ?? "").replace(/:\s*$/, "") || "Password"
                        }
                    }

                    Label {   // what PAM says (a locked account); a wrong password only shakes and glows
                        readonly property string said: root.flow?.supplementaryMessage ?? ""
                        readonly property bool alert: root.flow?.supplementaryIsError ?? false
                        visible: text !== ""
                        text: said
                        color: alert ? Theme.alert : Theme.dimmed
                        wrapMode: Text.Wrap
                        Layout.topMargin: 8
                        Layout.leftMargin: 12
                        Layout.fillWidth: true
                    }

                    RowLayout {
                        Layout.topMargin: 12
                        Layout.bottomMargin: 12
                        Layout.alignment: Qt.AlignRight
                        spacing: 4
                        Button {
                            text: "Cancel"
                            onClicked: root.flow?.cancelAuthenticationRequest()
                        }
                        Button {
                            text: "Authenticate"
                            strong: true
                            ready: field.text !== "" && (root.flow?.isResponseRequired ?? false)
                            onClicked: panel.submit()
                        }
                    }
                }
            }

            function submit() {
                if (field.text === "" || !root.flow?.isResponseRequired) return;
                root.sent = true;
                root.flow.submit(field.text);
                field.text = "";
            }
            // The keyboard comes with the window; ask for it again in case something took it.
            onBackingWindowVisibleChanged: if (backingWindowVisible) field.forceActiveFocus()
        }
    }

    component Button: Item {
        id: button
        property string text: ""
        property bool strong: false
        property bool ready: true
        signal clicked()

        implicitWidth: label.implicitWidth + 24
        implicitHeight: Theme.menuRowHeight + 2

        HoverHandler { id: hover }
        TapHandler { enabled: button.ready; onTapped: button.clicked() }
        Rectangle {
            anchors.fill: parent
            radius: 7
            color: Theme.highlight
            opacity: lit.value
            Spring { id: lit; target: hover.hovered && button.ready ? 1 : 0 }
        }
        Label {
            id: label
            anchors.centerIn: parent
            text: button.text
            font.weight: button.strong ? Theme.strongWeight : Theme.normalWeight
            color: !button.ready ? Theme.disabled : button.strong ? Theme.text : Theme.dimmed
        }
    }
}
