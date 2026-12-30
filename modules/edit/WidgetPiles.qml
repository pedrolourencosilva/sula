import QtQuick
import QtQuick.Effects
import Quickshell
import qs.common
import qs.common.options
import qs.services
import qs.common.state
import qs.modules.widgets

// The widgets to add, under the desktop being edited, or over it with the bar at the bottom (`edit.hung`): a pile of small plates for each kind. A click spreads its
// versions out over it, and one dragged from there, or off the pile, goes to the desktop.
Item {
    id: piles
    required property var edit
    required property real room    // the height it has, at the bottom or the top
    required property real shown   // 0 to 1, with the desktop
    required property date now
    readonly property real k: Theme.editPile
    readonly property int face: Math.round(Theme.widgetCell * k)
    property string pointed: ""     // the kind of the pile under the pointer
    readonly property real unseen: 0.0015   // as GlassReady: too faint to see, but drawn
    readonly property int peek: 6   // of each plate behind
    // The middle, between two as wide as "Done"
    readonly property real free: width - 2 * (Theme.editDoneWidth + 3 * Theme.widgetGap)
    readonly property int count: Widgets.catalog.length
    property int there: 0   // of them, made (EditDesktop)
    readonly property real gap: Math.max(Theme.widgetGap, Math.min(3 * Theme.widgetGap, (free - count * face) / (count - 1)))
    readonly property real line: edit.whole((edit.hung ? 0 : height - room) + Theme.widgetGap + 2 * peek)
    readonly property real around: edit.whole(2 * Theme.widgetGap)   // room for what is outside a plate, in its picture

    component Picture: Item {   // drawn once, pixel for pixel: at rest it must be on whole ones, or it is soft
        layer.enabled: true
        layer.smooth: true
        layer.textureSize: Qt.size(Math.round(width * piles.edit.density), Math.round(height * piles.edit.density))
    }

    function light(like) { return Qt.alpha(Theme.paperPopup, like.a); }   // over the dark, with every material

    component Mini: Item {   // a widget drawn small
        id: mini
        property var look
        property rect place   // for its glass
        width: Widgets.span(Widgets.sizes[look.size][0]) * piles.k
        height: Widgets.span(Widgets.sizes[look.size][1]) * piles.k
        WidgetPlate {
            x: -pad * piles.k
            y: -pad * piles.k
            transformOrigin: Item.TopLeft
            scale: piles.k
            widget: mini.look
            screen: piles.edit.screen
            place: Qt.rect(mini.place.x, mini.place.y, mini.width / piles.k, mini.height / piles.k)
            now: piles.now
        }
    }
    component Hand: MouseArea {   // takes a version to the desktop
        id: hand
        property Item mini
        property Item home       // where it goes back to
        property point grab
        property bool taken: false
        hoverEnabled: true
        cursorShape: pressed ? Qt.ClosedHandCursor : Qt.OpenHandCursor
        onPressed: e => grab = Qt.point(e.x, e.y)
        onPositionChanged: e => {
            if (!pressed) return;
            if (!taken) {
                if (Math.hypot(e.x - grab.x, e.y - grab.y) < 6 || piles.edit.fresh !== "") return;
                piles.edit.begin(mini.look, mini, Qt.point(grab.x / width, grab.y / height));
                taken = true;
                Arrange.pile = "";
            }
            piles.edit.carry(mapToItem(piles, e.x, e.y));
        }
        function letGo() { if (taken) { piles.edit.drop(home); taken = false; } }
        onReleased: letGo()
        onCanceled: letGo()
    }

    // Each pile is one picture, drawn before it is asked for (never quite unseen) and again only when something in it changes: put
    // together as they came in, their glass and text stopped the first frame of the move for 40 ms (measured).
    // Not one for all of them: fading the others drew every plate again on every frame.
    Item {
        id: strip
        readonly property real from: piles.edit.whole(piles.line - 60)   // whole pixels, or the picture is soft
        readonly property real above: piles.line - from
        width: piles.width
        height: piles.edit.whole(piles.room + 60)
        y: piles.shown < 1 ? from + (piles.edit.hung ? -20 : 20) * (1 - piles.shown) : from
        opacity: piles.edit.ready ? Math.max(0.0015, piles.shown) : 1
        Repeater {
            model: ScriptModel { values: Widgets.catalog.slice(0, piles.there) }
            Item {
                id: pile
                required property var modelData
                required property int index
                readonly property bool open: Arrange.pile === modelData.kind
                x: piles.edit.whole((piles.width - piles.count * piles.face - (piles.count - 1) * piles.gap) / 2 + index * (piles.face + piles.gap))
                y: strip.above
                width: piles.face
                height: piles.face
                // Under the pointer the front one rises and the plates behind come out a little, as they do all the way with a click:
                // no light on it as elsewhere: with Light that is dark, and the plate looked turned off
                Spring { id: lit; target: over.containsMouse && !over.taken ? 1 : 0 }
                Spring { id: dim; target: Arrange.pile === "" || pile.open ? 1 : Theme.disabled.a }

                Picture {   // as one when it fades: no plate through another
                    x: -piles.around
                    y: -piles.around
                    width: piles.edit.whole(parent.width + 2 * piles.around)
                    height: piles.edit.whole(parent.height + 2 * piles.around)
                    opacity: dim.value
                    Item {
                        x: piles.around
                        y: piles.around
                        width: piles.face
                        height: piles.face
                        Item {
                            anchors.fill: parent
                            scale: push.factor
                            opacity: push.shade
                            PressSpring { id: push; held: over.pressed && !over.taken; contentSize: piles.face }
                            Repeater {   // the edges of the other versions
                                model: 2
                                Rectangle {
                                    required property int index
                                    readonly property int step: 2 - index   // the farthest first
                                    width: parent.width
                                    height: parent.height
                                    x: step * piles.peek * (1 + 0.8 * lit.value)
                                    y: -x
                                    scale: 1 - 0.04 * step
                                    radius: Theme.menuRadius * piles.k
                                    color: Qt.tint(Options.light ? Theme.paperPopup : Theme.darkPopup, Qt.alpha(Options.light ? Theme.dark : Theme.paperPopup, 0.1 * step))
                                    border { width: 1; color: Theme.outline }
                                }
                            }
                            Mini {
                                id: front
                                look: Widgets.look(pile.modelData.kind, pile.modelData.versions[0])
                                place: Qt.rect(pile.x + piles.x, piles.line + piles.y, 0, 0)
                                scale: 1 + 0.05 * lit.value
                            }
                        }
                        Label {
                            anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom; topMargin: 6 }
                            text: pile.modelData.name
                            color: piles.light(Theme.text)
                        }
                    }
                }
                Hand {
                    id: over
                    anchors.fill: parent
                    mini: front
                    home: front
                    onContainsMouseChanged: if (containsMouse) piles.pointed = pile.modelData.kind; else if (piles.pointed === pile.modelData.kind) piles.pointed = ""
                    onClicked: { Cove.tap(); Arrange.pile = pile.open ? "" : pile.modelData.kind; }
                }
            }
        }
    }

    property int made: 0   // of those below, one after another once all is still
    Timer { running: piles.shown === 1 && Arrange.pile === "" && piles.made < piles.count; repeat: true; interval: 150; onTriggered: piles.made++ }
    Repeater {   // the versions, over every pile
        id: fans
        model: Widgets.catalog
        Loader {
            id: loader
            required property var modelData
            required property int index
            readonly property bool open: Arrange.pile === modelData.kind
            property bool busy: false   // one of them is held
            anchors.fill: parent
            active: open || spread.value > 0 || busy || pointed || index < piles.made   // made before the click, which only moves it
            readonly property bool pointed: piles.pointed === modelData.kind
            Spring { id: spread; target: loader.open ? 1 : 0 }
            readonly property real reveal: Math.max(0, spread.value)
            sourceComponent: Item {
                id: fan
                readonly property var versions: loader.modelData.versions
                readonly property point start: Qt.point((piles.width - piles.count * piles.face - (piles.count - 1) * piles.gap) / 2 + loader.index * (piles.face + piles.gap), piles.line)
                readonly property int edge: Theme.widgetGap + 2
                readonly property int between: 20
                readonly property var widths: versions.map(one => Widgets.span(Widgets.sizes[one.size][0]) * piles.k)
                readonly property real tall: Math.max(...versions.map(one => Widgets.span(Widgets.sizes[one.size][1]) * piles.k))
                readonly property real wide: widths.reduce((sum, width) => sum + width, 0) + (widths.length - 1) * between + 2 * edge
                readonly property real high: tall + 2 * edge + 20
                readonly property real fit: Math.min(1, (piles.width - 2 * Theme.widgetGap) / wide)   // a narrow screen
                readonly property rect box: Qt.rect((piles.width - wide) / 2, piles.edit.hung ? piles.room : piles.line - 2 * piles.peek - Theme.widgetGap / 2 - high, wide, high)
                transform: Scale { origin.x: piles.width / 2; origin.y: fan.box.y + (piles.edit.hung ? 0 : fan.high); xScale: fan.fit; yScale: fan.fit }

                MouseArea {   // between them, nothing
                    x: fan.box.x
                    y: fan.box.y
                    width: fan.wide
                    height: fan.high
                    visible: loader.open   // not `enabled`: a MouseArea turned off still gives its cursor, over the piles before it
                }
                Repeater {
                    model: fan.versions
                    Item {
                        id: one
                        required property var modelData
                        required property int index
                        // One after another, a little
                        readonly property real late: 0.05 * index
                        readonly property real s: Math.max(0, (loader.reveal - late) / (1 - late))
                        readonly property real moved: Accessibility.reduceMotion ? 1 : s   // it only fades in
                        readonly property real toX: piles.edit.whole(fan.box.x + fan.edge + index * fan.between + fan.widths.slice(0, index).reduce((sum, width) => sum + width, 0))
                        readonly property real toY: piles.edit.whole(fan.box.y + fan.edge + fan.tall - height)
                        width: small.width
                        height: small.height
                        x: fan.start.x + (piles.face - width) / 2 + (toX - fan.start.x - (piles.face - width) / 2) * moved
                        y: fan.start.y + (piles.face - height) / 2 + (toY - fan.start.y - (piles.face - height) / 2) * moved
                        scale: piles.face / width + (1 - piles.face / width) * moved
                        opacity: hand.taken ? 0 : Math.max(piles.unseen, Math.min(1, 3 * s))
                        Picture {   // with room for its shadow
                            x: -piles.around
                            y: -piles.around
                            width: piles.edit.whole(small.width + 2 * piles.around)
                            height: piles.edit.whole(small.height + 2 * piles.around)
                            Mini {
                                id: small
                                x: piles.around
                                y: piles.around
                                look: Widgets.look(loader.modelData.kind, one.modelData)
                                place: Qt.rect(one.toX + piles.x, one.toY + piles.y, 0, 0)
                            }
                        }
                        RectangularShadow {   // the name may fall on the wallpaper, on a small screen
                            anchors.fill: called
                            radius: height / 2
                            blur: Theme.widgetGap
                            color: Qt.alpha("black", Theme.dockShadowStrength)
                            opacity: called.opacity
                        }
                        Label {
                            id: called
                            anchors { horizontalCenter: parent.horizontalCenter; top: parent.bottom; topMargin: 6 }
                            text: one.modelData.name
                            color: piles.light(Theme.text)
                            opacity: Math.max(piles.unseen, 2 * one.s - 1)
                        }
                        Hand {
                            id: hand
                            anchors.fill: parent
                            visible: loader.open || taken
                            mini: small
                            home: strip.children[loader.index]
                            onTakenChanged: loader.busy = taken
                        }
                    }
                }
            }
        }
    }
}
