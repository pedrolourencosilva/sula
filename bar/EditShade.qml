import QtQuick
import QtQuick.Effects
import QtQuick.Shapes
import Quickshell
import Quickshell.Wayland
import qs.common

// While the bar is edited: the dark over the rest of the screen, the modules taken out just under the
// bar, "Done", and what is being carried. Nothing exists otherwise.
Scope {
    id: host
    required property var screen
    required property var row          // the bar's BarModules
    readonly property bool editing: Arrange.screen === screen.name
    Spring { id: shade; target: host.editing ? 1 : 0 }
    readonly property real shown: Math.max(0, Math.min(1, shade.value))

    // The box of what is off: the menu's tone, much faded, and a dashed line.
    component Off: Item {
        id: off
        property bool lit: false
        height: 32
        Shape {
            anchors.fill: parent
            preferredRendererType: Shape.CurveRenderer
            ShapePath {
                strokeColor: off.lit ? Theme.dimmed : Theme.disabled
                strokeWidth: 1.2
                strokeStyle: ShapePath.DashLine
                dashPattern: [4, 3]
                fillColor: Qt.alpha(BarTone.menu, Theme.editOutAlpha)
                PathRectangle { x: 1; y: 1; width: Math.max(0, off.width - 2); height: Math.max(0, off.height - 2); radius: 9 }
            }
        }
    }

    LazyLoader {
        active: host.editing || shade.value > 0
        PanelWindow {
            screen: host.screen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Normal   // the bar stays lit
            exclusiveZone: 0
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Top
            WlrLayershell.namespace: "sula-shade"
            WlrLayershell.keyboardFocus: host.editing ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None
            mask: Region { item: host.editing ? dark : null }
            Shortcut { sequence: "Escape"; onActivated: Arrange.stop() }
            ClickGuard {}
            Rectangle {
                id: dark
                anchors.fill: parent
                color: Qt.alpha("black", Theme.editShade * host.shown)
                MouseArea { anchors.fill: parent; onClicked: Arrange.stop() }
            }
            Row {   // what is out of the bar, each on its own
                anchors.horizontalCenter: parent.horizontalCenter
                y: 14 - 20 * (1 - host.shown)
                spacing: 8
                opacity: host.shown
                Off { visible: !Arrange.layout.removed.some(Arrange.usable); width: 96 }   // where to drop one
                Repeater {
                    model: Arrange.keys
                    Off {
                        id: chip
                        required property string modelData
                        readonly property bool out: Arrange.layout.removed.includes(modelData) && Arrange.usable(modelData)
                        visible: out || chipMouse.pressed   // pressed, it keeps the pointer
                        opacity: out && Arrange.ghost !== modelData ? 1 : 0
                        width: name.implicitWidth + 28
                        lit: chipMouse.containsMouse
                        function tell() {   // where it is (without the slide), for what lands on it
                            const at = Qt.point(parent.x + x + width / 2, parent.y + y + height / 2);
                            Arrange.slots = Object.assign({}, Arrange.slots, { [modelData]: Qt.point(at.x, at.y + Theme.barHeight) });
                        }
                        // The row moves its boxes at once; one already there slides instead.
                        readonly property real across: (parent?.x ?? 0) + x
                        property real before: 0
                        property bool settled: false
                        Component.onCompleted: { before = across; Qt.callLater(() => chip.settled = true); }
                        onAcrossChanged: {
                            if (settled && opacity > 0) {
                                slide.value += before - across;
                                slide.span = Math.abs(slide.value);
                                slide.start();
                            } else slide.snap();
                            before = across;
                        }
                        Spring { id: slide }
                        transform: Translate { x: slide.value }
                        onXChanged: if (visible) Qt.callLater(tell)
                        readonly property real rowAt: parent?.x ?? 0   // the row is centred: it moves as boxes come and go
                        onRowAtChanged: if (visible) Qt.callLater(tell)
                        onVisibleChanged: if (visible) Qt.callLater(tell)
                        Label { id: name; anchors.centerIn: parent; text: Arrange.names[chip.modelData]; color: chipMouse.containsMouse ? Theme.text : Theme.dimmed }
                        MouseArea {
                            id: chipMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.OpenHandCursor
                            onPositionChanged: e => {
                                if (!pressed) return;
                                const p = mapToItem(null, e.x, e.y), at = Qt.point(p.x, p.y + Theme.barHeight);
                                if (Arrange.held !== chip.modelData) {
                                    const c = chip.mapToItem(null, chip.width / 2, chip.height / 2);
                                    if (!(chip.modelData in Arrange.shots))   // until its picture comes, the real one stays unseen
                                        Arrange.shots = Object.assign({}, Arrange.shots, { [chip.modelData]: null });
                                    Arrange.lift(chip.modelData, Qt.point(c.x, c.y + Theme.barHeight), at);
                                }
                                host.row.carry(chip.modelData, at);
                            }
                            onReleased: Arrange.release()
                            onCanceled: Arrange.release()
                        }
                    }
                }
            }
            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                y: parent.height - 170
                width: Theme.editDoneWidth
                height: Theme.editDoneHeight
                radius: height / 2
                color: Theme.text
                opacity: (over.containsMouse ? 0.88 : 1) * host.shown
                scale: 1 - (1 - Theme.pressScale) * 0.4 * press.value
                PressSpring { id: press; held: over.pressed }
                Label { anchors.centerIn: parent; text: "Done"; color: Theme.inverse; font.pixelSize: Theme.largeFontSize; font.weight: Theme.strongWeight }
                MouseArea { id: over; anchors.fill: parent; hoverEnabled: true; onClicked: Arrange.stop() }
            }
        }
    }

    // What is carried is one object from the press to where it rests, drawn over bar and screen.
    LazyLoader {
        active: host.editing && Arrange.ghost !== ""
        PanelWindow {
            screen: host.screen
            anchors { top: true; bottom: true; left: true; right: true }
            exclusionMode: ExclusionMode.Ignore
            color: "transparent"
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "sula-ghost"
            mask: Region {}
            Rectangle {
                id: ghost
                readonly property string key: Arrange.ghost
                readonly property var shot: Arrange.shots[key] ?? null
                readonly property bool held: Arrange.held === key
                readonly property bool out: Arrange.layout.removed.includes(key)
                readonly property bool below: held ? Arrange.pointer.y >= Theme.barHeight + 8 : out
                readonly property real inBar: Math.max(28, (host.row.sizes[key] || host.row.full[key] || 60) - host.row.leadOf(key))
                readonly property real asBox: name.implicitWidth + 28
                readonly property point home: {   // where it goes when let go
                    if (out) return Arrange.slots[key] ?? Arrange.pointer;
                    const x = host.row.positions[key] ?? 0;
                    return Qt.point(x + host.row.leadOf(key) + inBar / 2, Theme.barHeight / 2 + 2 * plate.value);
                }
                readonly property point to: held ? Qt.point(Arrange.pointer.x + Arrange.grab.x, Arrange.pointer.y + Arrange.grab.y) : home
                Spring { id: cx; target: ghost.to.x; onTargetChanged: if (ghost.held) snap() }
                Spring { id: cy; target: ghost.to.y; onTargetChanged: if (ghost.held) snap() }
                Spring { id: morph; target: ghost.below ? 1 : 0 }
                Spring { id: up; target: ghost.held ? 1 : 0; Component.onCompleted: { value = 0; start(); } }
                // Landing in the bar, the plate goes as the piece has it there: gone, unless the pointer is on it.
                Spring { id: plate; target: ghost.held || Arrange.hovered === ghost.key ? 1 : 0; Component.onCompleted: snap() }
                readonly property real plated: Math.max(0, Math.min(1, plate.value))
                // No room: the shake and the red of a refused password.
                Spring { id: shake; target: 0; stiffness: Theme.shakeStiffness; damping: Theme.shakeDamping }
                RefusedGlow { id: glow; z: 1 }
                Connections {
                    target: Arrange
                    function onRefusal() { shake.velocity = -Theme.shakeSpeed; shake.start(); glow.flash(); }
                }
                Timer {   // settled: the real one takes over
                    running: !ghost.held && !shake.running && !cx.running && !cy.running && !morph.running && !up.running && !plate.running
                    interval: 30
                    onTriggered: Arrange.ghost = ""
                }
                x: cx.value - width / 2 + shake.value
                y: cy.value - height / 2
                width: inBar + (asBox - inBar) * morph.value
                height: 24 + 8 * morph.value
                radius: 7 + 2 * morph.value
                scale: 1 + 0.06 * up.value
                // From the plate of a piece of the bar to the faded, dashed box of what is off.
                readonly property real gone: Math.max(0, Math.min(1, morph.value))
                color: Qt.alpha(Theme.lightGlass ? Theme.paperPopup : Theme.darkPopup, Theme.editPlate.a * plated * (1 - gone) + Theme.editOutAlpha * gone)
                RectangularShadow {
                    z: -1
                    anchors.fill: parent
                    radius: parent.radius
                    blur: 16
                    offset.y: 4
                    color: Qt.alpha("black", Theme.shadowStrength)
                    opacity: Math.max(0, Math.min(1, up.value))
                }
                Rectangle {
                    anchors.fill: parent
                    radius: parent.radius
                    color: "transparent"
                    border { width: 1; color: Theme.outline }
                    opacity: ghost.plated * (1 - ghost.gone)
                }
                Off { anchors.fill: parent; opacity: ghost.gone }
                Image {
                    anchors.centerIn: parent
                    width: ghost.shot ? ghost.inBar : 0
                    height: Theme.barHeight
                    fillMode: Image.PreserveAspectFit
                    source: ghost.shot?.url ?? ""
                    opacity: 1 - ghost.gone
                }
                Label {
                    id: name
                    anchors.centerIn: parent
                    text: Arrange.names[ghost.key] ?? ""
                    opacity: ghost.shot ? ghost.gone : 1
                }
            }
        }
    }
}
