import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.common
import qs.common.options
import qs.services

// The keys of one shortcut, as a key to click. A click waits for the new keys (the modifiers show as
// they go down); Escape or another click gives up. Keys that are refused shake the key, with a soft red
// glow, and say why under the name. The checking is Shortcuts', which never changes anything until
// the keys are free. Backspace leaves it with none, as in GNOME; so does the button beside it (CardShortcuts).
Item {
    id: chip
    required property string actionId
    property string value
    property var ownerName: collision => "another shortcut"   // who has the keys asked for
    property bool waiting: false
    property string held: ""           // the modifiers down now
    property string note: ""
    implicitWidth: label.implicitWidth + 24
    implicitHeight: Theme.settingsButton

    // For the arrows (MenuKeys)
    property bool picked: false
    readonly property bool takesKeys: true
    function press() { toggle(); }

    function toggle() {
        if (waiting) { stop(); return; }
        Cove.tap();
        waiting = true;
        held = "";
        note = "";
        forceActiveFocus();
    }
    function stop() { waiting = false; held = ""; note = ""; Shortcuts.cancel(); }
    function none() { if (Shortcuts.clear(actionId)) stop(); else refuse("Could not save it. Try again"); }
    function refuse(text) { note = text; shake.velocity = -Theme.shakeSpeed; shake.start(); glow.flash(); }
    function mods(m) {
        return [m & Qt.MetaModifier ? "Super" : "", m & Qt.ControlModifier ? "Ctrl" : "", m & Qt.AltModifier ? "Alt" : "",
                m & Qt.ShiftModifier ? "Shift" : ""].filter(t => t !== "");
    }

    onActiveFocusChanged: if (!activeFocus && waiting) stop()
    Keys.onShortcutOverride: event => event.accepted = waiting
    Keys.onPressed: event => {
        if (!waiting) return;
        event.accepted = true;
        if (event.key === Qt.Key_Backspace && event.modifiers === Qt.NoModifier) { none(); return; }
        const result = Shortcuts.validate(actionId, event.key, event.modifiers, event.nativeScanCode, event.isAutoRepeat);
        if (result === "cancelled") stop();
        else if (result === "ignored") held = mods(event.modifiers).join(" + ");
        else if (result === "needs-modifier") refuse("Add Super, Ctrl or Alt");
        else if (result === "reserved" || result === "unsupported" || result === "invalid-action") refuse("Those keys cannot be used");
    }
    Keys.onReleased: event => { if (waiting) held = mods(event.modifiers).join(" + "); }
    ShortcutInhibitor { window: chip.QsWindow.window; enabled: chip.waiting }   // or Hyprland keeps its own

    Connections {
        target: Shortcuts
        enabled: chip.waiting
        function onValidated(result) {
            if (result.actionId !== chip.actionId) return;
            if (result.status === "free") {
                if (Shortcuts.assign()) chip.stop(); else chip.refuse("Could not save it. Try again");
            } else if (result.status === "same") {
                chip.stop();
            } else if (result.status === "unavailable") {
                chip.refuse("Could not read the shortcuts");
            } else {
                chip.refuse("Used by " + chip.ownerName(result.collisions[0]));
            }
        }
    }

    Spring { id: shake; target: 0; stiffness: Theme.shakeStiffness; damping: Theme.shakeDamping }
    Spring { id: glowLevel; target: over.containsMouse || over.pressed || chip.waiting || chip.picked ? 1 : 0 }
    PressSpring { id: push; held: over.pressed; contentSize: chip.width }
    Item {
        anchors.fill: parent
        scale: push.factor
        transform: Translate { x: shake.value }
        Rectangle {
            anchors.fill: parent
            radius: Theme.settingsButtonRadius
            color: Qt.alpha(Theme.settingsTileColor,
                Theme.settingsTileColor.a + (Theme.highlight.a - Theme.settingsTileColor.a) * Math.max(0, Math.min(1, glowLevel.value)))
            border { width: chip.waiting ? 1 : 0; color: Theme.text }
            RefusedGlow { id: glow }
            PickRing { on: chip.picked && !chip.waiting }
        }
        Label {
            id: label
            anchors.centerIn: parent
            text: !chip.waiting ? chip.value : chip.held !== "" ? chip.held + " + …" : "Press the new keys"
            color: chip.waiting ? Theme.text : Theme.dimmed
        }
    }
    MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; onClicked: chip.toggle() }
}
