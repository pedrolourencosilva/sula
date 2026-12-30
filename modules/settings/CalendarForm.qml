import QtQuick
import qs.common
import qs.services

// The address of a calendar. Enter or "Add"; while it is checked a wheel turns, and one that is
// refused shakes, as a wrong password does. The name comes from the calendar itself.
Item {
    id: form
    signal done()
    property bool waiting: false
    property bool helping: false
    property string from: "Google"
    readonly property var steps: ({
        "Google": ["On a computer, open calendar.google.com and go to Settings.", "Under “Settings for my calendars”, pick the calendar.", "In “Integrate calendar”, copy the “Secret address in iCal format”."],
        "Outlook": ["On outlook.com, open Settings, then Calendar, then Shared calendars.", "In “Publish a calendar”, pick it and publish.", "Copy the ICS link."],
        "iCloud": ["In the Calendar app or on icloud.com, open the calendar’s sharing.", "Turn on “Public Calendar”.", "Copy its link (it starts with webcal://)."],
        "Other": ["Any link to an iCal (.ics) calendar: a timetable, a team, holidays.", "It must start with https://, http:// or webcal://.", "Files on this computer and account sign-ins do not work."] })

    height: ask.y + ask.height + (help.height + 10) * Math.max(0, shown.grown())
    clip: true
    MenuSpring { id: shown; target: form.helping ? 1 : 0 }
    Spring { id: shake; target: 0; stiffness: Theme.shakeStiffness; damping: Theme.shakeDamping }

    function refuse() {
        shake.velocity = -Theme.shakeSpeed;
        shake.start();
        glow.flash();
        address.forceActiveFocus();
    }
    function submit() {
        if (address.text === "" || waiting) return;
        Cove.tap();
        if (!Agenda.add(address.text)) { refuse(); return; }
        waiting = true;
    }
    Connections {
        target: Agenda
        function onBusyChanged() {
            if (!form.waiting || Agenda.busy) return;
            form.waiting = false;
            if (Agenda.error === "") form.done();
            else form.refuse();
        }
    }
    Component.onCompleted: address.forceActiveFocus()

    Rectangle {
        // For the arrows (MenuKeys)
        property bool picked: false
        onPickedChanged: if (picked) address.forceActiveFocus()
        readonly property bool takesKeys: true
        readonly property Item field: address
        function press() { form.submit(); }
        width: parent.width - add.width - 8
        height: Theme.settingsAction
        radius: Theme.tileRadius
        color: Theme.highlight
        transform: Translate { x: shake.value }
        RefusedGlow { id: glow }
        Label { x: 16; height: parent.height; verticalAlignment: Text.AlignVCenter; visible: address.text === ""; text: "Calendar URL"; color: Theme.dimmed }
        PasswordInput {
            id: address
            anchors { fill: parent; leftMargin: 16; rightMargin: 44 }
            readOnly: form.waiting
            selectionColor: Theme.settingsSelection(Theme.highlight)   // as the other fields of the settings
            onAccepted: form.submit()
        }
        Wheel { anchors { right: parent.right; rightMargin: 16; verticalCenter: parent.verticalCenter } turning: form.waiting }
    }
    Item {
        id: add
        anchors.right: parent.right
        width: caption.implicitWidth + 2 * Theme.settingsInset
        height: Theme.settingsAction
        property bool picked: false
        readonly property bool takesKeys: true
        function press() { form.submit(); }
        Rectangle {
            anchors.fill: parent
            PickRing { on: add.picked }
            radius: Theme.tileRadius
            color: address.text === "" ? Theme.highlight : Theme.text
            scale: press.factor
            opacity: press.shade
            Label { id: caption; anchors.centerIn: parent; text: "Add"; font.weight: Theme.strongWeight; color: address.text === "" ? Theme.disabled : Theme.inverse }
        }
        PressSpring { id: press; held: over.pressed; contentSize: add.width }
        MouseArea { id: over; anchors.fill: parent; onClicked: form.submit() }
    }
    Item {   // the help, only when asked for
        id: ask
        y: Theme.settingsAction + 8
        width: 2 * Theme.settingsInset + words.width + Theme.contextPadding + chevron.width
        height: Theme.settingsButton
        property bool picked: false
        readonly property bool takesKeys: true
        function press() { Cove.tap(); form.helping = !form.helping; }
        Rectangle {
            id: helpHighlight
            anchors.fill: parent
            radius: Theme.settingsButtonRadius
            color: Theme.highlight
            opacity: helpGlow.value * helpPush.shade
            transform: Scale { origin.y: helpHighlight.height / 2; yScale: helpPush.factor }
            QuickSpring { id: helpGlow; quick: true; target: at.containsMouse || at.pressed || ask.picked ? 1 : 0 }
            PressSpring { id: helpPush; held: at.pressed; heldScale: Theme.menuPressScale }
        }
        Label { id: words; x: Theme.settingsInset; anchors.verticalCenter: parent.verticalCenter; text: "Find a calendar URL"; color: Theme.dimmed }
        Icon {
            id: chevron
            anchors { left: words.right; leftMargin: Theme.contextPadding; verticalCenter: parent.verticalCenter }
            path: Icons.chevronRight
            size: Theme.smallIconSize
            rotation: way.value
            MenuSpring { id: way; moves: true; target: form.helping ? 90 : 0 }
            color: Theme.dimmed
        }
        MouseArea { id: at; anchors.fill: parent; hoverEnabled: true; onClicked: ask.press() }
    }
    Column {
        id: help
        y: ask.y + ask.height + 10
        x: 16
        width: parent.width - 32
        spacing: 10
        opacity: Math.max(0, Math.min(1, shown.value))
        visible: opacity > 0.01
        ChoiceList {
            width: parent.width
            options: Object.keys(form.steps).map(n => ({ value: n, name: n }))
            current: form.from
            searchable: false
            closes: false
            onChosen: value => form.from = value
        }
        Repeater {
            model: form.steps[form.from]
            Item {
                required property string modelData
                required property int index
                width: help.width
                height: step.implicitHeight
                Label { text: form.from === "Other" ? "·" : parent.index + 1; color: Theme.dimmed }
                Label { id: step; x: 20; width: parent.width - x; text: parent.modelData; wrapMode: Text.WordWrap }
            }
        }
        Label { width: parent.width; text: "Anyone with the URL can view the calendar."; color: Theme.dimmed; wrapMode: Text.WordWrap }
    }
}
