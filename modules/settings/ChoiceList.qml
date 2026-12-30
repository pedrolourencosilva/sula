import QtQuick
import qs.common
import qs.pieces
import qs.services
import qs.common.state

// The answers of a choice from a long or open list: the current one stronger than the others and with a tick,
// a field to filter them when there are many, the rest scrolls.
Item {
    id: list
    property var options: []        // { value, name, icon: of an app }
    property var current: undefined
    property bool searchable: true   // a field to filter a long list; not for numbers
    signal chosen(var value)
    property Item lit: null   // the one the arrows are on
    property bool closes: true   // when something is chosen
    property var taken: undefined   // chosen, and it blinks before the list closes
    function choose(value) {
        if (blink.running) return;
        Cove.tap();
        if (!closes) { chosen(value); return; }
        taken = value;
        blink.begin();
    }
    Blink { id: blink; onDone: list.chosen(list.taken) }
    onVisibleChanged: if (!visible) blink.cancel()

    readonly property bool long_: searchable && options.length > 7
    readonly property var shown: options.filter(o => o.name.toLowerCase().includes(typed.text.toLowerCase()))
    readonly property bool pictured: options.some(o => !!o.icon)
    readonly property int row: Theme.menuRowHeight + (pictured ? 6 : 0)
    readonly property int head: long_ ? Theme.menuRowHeight + 6 : 0
    readonly property real cap: 2 * Math.round(row * (Math.floor(Theme.menuListHeight / row - 0.5) + 0.5) / 2)   // half a row hints at more; whole pixels at a scale of 1.5
    function reset() { blink.cancel(); typed.text = ""; view.positionViewAtBeginning(); if (long_) typed.forceActiveFocus(); }
    implicitHeight: head + Math.min(cap, row * Math.max(1, options.length))
    height: implicitHeight

    Rectangle {
        id: filter
        // For the arrows (MenuKeys)
        property bool picked: false
        readonly property bool takesKeys: true
        readonly property Item field: typed
        function press() { typed.forceActiveFocus(); }
        visible: list.long_
        width: parent.width
        height: Theme.menuRowHeight
        radius: Theme.contextRowRadius
        color: Theme.highlight
        Icon {
            id: lens
            x: Theme.settingsTileGap
            anchors.verticalCenter: parent.verticalCenter
            path: Icons.search
            size: Theme.smallIconSize
            color: Theme.dimmed
        }
        TextInput {
            id: typed
            anchors {
                left: lens.right
                leftMargin: Theme.contextPadding
                right: parent.right
                rightMargin: Theme.settingsTileGap
                top: parent.top
                bottom: parent.bottom
            }
            verticalAlignment: TextInput.AlignVCenter
            clip: text !== ""
            color: Theme.text
            selectionColor: Theme.settingsSelection(Theme.highlight)
            selectedTextColor: Theme.text
            renderType: TextInput.CurveRendering
            font.family: Theme.fontFamily
            font.pixelSize: Theme.fontSize
            font.weight: Theme.normalWeight
            font.variableAxes: TextLine.usual
            cursorDelegate: TextCursor { field: typed }
            onAccepted: {
                const first = list.lit?.modelData ?? (text !== "" ? list.shown[0] : null);
                if (first) list.choose(first.value);
            }
        }
    }
    ListView {
        id: view
        acceptedButtons: Qt.NoButton   // a press is a click, also just after the wheel
        y: list.head
        width: parent.width
        height: Math.min(list.cap, list.row * Math.max(1, list.options.length))
        clip: true
        interactive: contentHeight > height
        boundsBehavior: Flickable.StopAtBounds
        layer.enabled: edges.active
        layer.textureSize: edges.texture
        layer.effect: edges.effect
        ScrollEdges { id: edges; viewport: view; zoom: Settings.zoom }
        model: list.shown
        delegate: Item {
            id: option
            required property var modelData
            width: ListView.view.width
            height: list.row
            readonly property bool current: list.current === modelData.value
            // For the arrows (MenuKeys)
            property bool picked: false
            onPickedChanged: if (picked) list.lit = option; else if (list.lit === option) list.lit = null
            readonly property bool takesKeys: true
            readonly property bool pointed: pointer.containsMouse && !Menus.keyed || picked
            readonly property Item field: list.long_ ? typed : null   // what is typed still filters
            function press() { list.choose(modelData.value); }
            SelectionBox {
                id: highlight
                anchors.fill: parent
                radius: Theme.contextRowRadius
                opacity: glow.value
                QuickSpring { id: glow; atOnce: true; target: (list.taken === option.modelData.value ? blink.lights(option.pointed) : option.pointed && !blink.on) ? 1 : 0 }
                
            }
            AppIcon {
                id: art
                visible: list.pictured
                x: Theme.settingsTileGap
                anchors.verticalCenter: parent.verticalCenter
                width: Theme.largeIconSize
                height: width
                zoom: Settings.zoom
                source: option.modelData.icon ? Launch.iconOf(option.modelData.icon) : ""
            }
            Label {
                anchors {
                    left: parent.left
                    leftMargin: Theme.settingsTileGap + (list.pictured ? art.width + Theme.settingsLinePad : 0)
                    right: parent.right
                    rightMargin: Theme.settingsTileGap + tick.width + Theme.contextPadding
                }
                height: parent.height
                text: option.modelData.name
                font.weight: option.current ? Theme.strongWeight : Theme.normalWeight
                color: option.current ? Theme.text : BarTone.lit(glow.value)
                horizontalAlignment: Text.AlignLeft
                elide: Text.ElideRight
            }
            Tick {
                id: tick
                anchors { right: parent.right; rightMargin: Theme.settingsTileGap; verticalCenter: parent.verticalCenter }
                on: option.current
            }
            MouseArea {
                id: pointer
                anchors.fill: parent
                hoverEnabled: true
                onClicked: option.press()
            }
        }
    }
}
