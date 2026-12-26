import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.common
import qs.modules.menus
import qs.common.options
import qs.pieces
import qs.services
import qs.common.state

// The notifications that just arrived: one piece of glass that flows out of the bar (at
// the right end, or where the settings say), and grows as more come. With an upright bar it is loose, in the top corner. Nothing exists while there are none.
Scope {
    id: popup
    required property var screen
    property var menus: []   // of the bar, if there is one: its MenuHost and the settings

    readonly property var groups: Notices.shown.filter(g => g.screenName === screen.name)
    readonly property bool welcome: FirstUse.welcoming && FirstUse.screen === screen.name
    property bool greeting: welcome   // and until the card has gone
    onWelcomeChanged: if (welcome) greeting = true
    readonly property bool usage: Telemetry.asks && FirstUse.screen === screen.name   // comes as the one before leaves
    property bool asking: usage
    onUsageChanged: if (usage) asking = true
    readonly property bool standing: !blocked && !fullscreen && Arrange.screen !== screen.name
    readonly property bool fullscreen: (groups.length > 0 || welcome || usage) && Notices.fullscreenOn(screen)
    // A menu that needs the room: they go back up until it closes.
    readonly property bool blocked: menus.some(menu => menu.joined && over(menu))
    function over(menu) {
        return loose ? position === Place.bar && menu.joinLeft < screen.height / 2
            : menu.joinRight + 2 * Theme.menuRadius > joinLeft && menu.joinLeft - 2 * Theme.menuRadius < joinRight;
    }
    // The glass of a menu is drawn with a picture of the screen, taken as it is made: one that comes here waits until these are
    // out of sight, or they would stay in it, as a stain, while it is open.
    readonly property bool asideFor: Options.liquid && loader.item !== null && menus.some(menu => menu.made && over(menu))
    readonly property bool clears: asideFor && !loader.item.unseen
    readonly property bool loose: Place.upright
    readonly property string side: loose ? "top" : Place.bar

    // Where the glass meets the bar, for the bar's bottom line.
    readonly property bool joined: !loose && loader.item !== null && (!blocked || loader.item.glassHeight > 0)
    readonly property string position: Notices.popupPosition
    readonly property real joinLeft: position === "left" ? Theme.menuRadius + (Place.bar === "left" ? Place.edge(screen) : 0)
        : position === "center" ? Math.round((screen.width - Theme.noticeWidth) / 2)
        : screen.width - Theme.menuRadius - Theme.noticeWidth - (Place.bar === "right" ? Place.edge(screen) : 0)
    readonly property real joinRight: joinLeft + Theme.noticeWidth
    readonly property real joinCorner: loader.item?.corner ?? 0

    LazyLoader {
        id: loader
        active: popup.groups.length > 0 || popup.greeting || popup.asking

        PanelWindow {
            id: panel
            readonly property int margin: Theme.shadowReach + Theme.shadowDrop   // for the shadow
            // With Reduce motion the glass fades with the last notice, or the first
            readonly property real veil: {
                if (!Accessibility.reduceMotion) return 1;
                let most = Math.max(hello.item?.seen ?? 0, question.item?.seen ?? 0);
                for (let i = 0; i < rows.count; i++) most = Math.max(most, rows.itemAt(i)?.seen ?? 0);
                return most;
            }
            QuickSpring { id: sight; quick: true; target: popup.asideFor ? 0 : 1 }
            property int blank: 0   // frames drawn with nothing in them
            readonly property bool unseen: glassHeight <= 0 || sight.value <= 0 && blank >= 2
            Connections {
                target: area.Window.window
                enabled: popup.asideFor && !panel.unseen
                function onFrameSwapped() {
                    if (sight.value > 0) return;
                    panel.blank++;
                    area.Window.window.update();
                }
            }
            Connections { target: popup; function onAsideForChanged() { panel.blank = 0; } }
            readonly property real grown: Math.max(0, Math.min(1, column.height / Theme.noticeGap / 4))
            readonly property real glassHeight: column.height + Theme.noticeGap * grown
            readonly property real corner: Math.min(Theme.menuRadius, glassHeight / 2)
            readonly property bool hovered: hover.hovered
            readonly property bool deserted: !hovered && !commands.open

            visible: true
            color: "transparent"
            screen: popup.screen
            anchors { top: popup.side === "top"; bottom: popup.side === "bottom"; left: true }
            readonly property real from: popup.fullscreen || popup.loose ? 0 : Place.edge(screen)
            margins { left: popup.joinLeft - margin; top: from; bottom: from }   // room for the shadow at each side
            implicitWidth: 2 * margin + Theme.noticeWidth
            readonly property real apart: popup.loose ? 1 : popup.fullscreen ? 0 : Place.apart
            readonly property bool detached: apart > 0.5
            implicitHeight: Theme.menuMaxHeight + margin + (popup.loose ? Theme.menuRadius : Theme.contextPadding)
            // Over a full screen window the bar is not there: it comes out of the edge.
            exclusionMode: ExclusionMode.Ignore
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "sula-menu"   // looks like one, so it shares the blur rule
            WlrLayershell.keyboardFocus: commands.open ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None   // its grab gives it the keys; Exclusive ends the grab
            MenuShortcuts { on: commands.open; onPressed: name => commands.take(name) }
            mask: Region { item: area }
            ClickGuard {}

            MenuGlass {
                id: glass
                side: popup.side
                detached: panel.detached
                apart: panel.apart
                offset: popup.loose ? Theme.menuRadius : Theme.contextPadding * clear   // loose, as far from the top as from the side
                anchors.fill: parent
                screen: panel.screen
                across: popup.joinLeft - panel.margin
                down: panel.from
                l: panel.margin
                r: l + Theme.noticeWidth
                b: panel.glassHeight
                opacity: panel.veil * Math.max(0, sight.value)
                c: panel.corner
            }

            Item {
                id: area
                y: popup.side === "bottom" ? parent.height - glass.offset - height : glass.offset
                x: panel.margin
                width: Theme.noticeWidth
                height: panel.glassHeight
                clip: true
                opacity: Math.max(0, sight.value)
                HoverHandler { id: hover }

                Column {
                    id: column
                    y: Theme.noticeGap / 2 * panel.grown
                    width: parent.width
                    Repeater {
                        id: rows
                        model: ScriptModel { values: popup.groups }   // keeps the rows that stay
                        Group {}
                    }
                    Loader {   // under what arrives, and it stays
                        id: hello
                        width: parent.width
                        active: popup.greeting
                        sourceComponent: WelcomeCard {
                            screen: popup.screen
                            shown: popup.welcome && popup.standing
                            low: popup.side === "bottom"
                            onGone: if (!popup.welcome) popup.greeting = false
                        }
                    }
                    Loader {
                        id: question
                        width: parent.width
                        active: popup.asking
                        sourceComponent: UsageCard {
                            shown: popup.usage && popup.standing
                            low: popup.side === "bottom"
                            onGone: if (!popup.usage) popup.asking = false
                        }
                    }
                }
            }

            NoticeCommands {
                id: commands
                area: panel.contentItem
                side: popup.side
                origin: Qt.point(popup.joinLeft - panel.margin, popup.side === "bottom" ? panel.screen.height - panel.from - panel.height : panel.from)
            }
            QtObject {   // for the other menus: one at a time
                id: closer
                readonly property bool open: commands.open
                function close() { commands.waiting = null; commands.open = false; }
            }
            DesktopCatcher { id: desk; screen: panel.screen; active: commands.open; onPressed: commands.open = false }
            HyprlandFocusGrab {
                active: commands.open
                windows: [panel, commands, desk.item].filter(window => window)
                onCleared: commands.open = false
            }

            component Group: Item {
                id: row
                required property var modelData
                readonly property var notice: modelData.face
                property bool opened: false   // it was pointed at: shows everything
                // It unfolds under the pointer, and with the bar at the bottom its buttons come up right where that is: they are not
                // for a click until the pointer moves again. Before that, it opens the notification, as it would have.
                property bool armed: false
                property point rested: Qt.point(-1, -1)
                onOpenedChanged: if (!opened) { armed = false; rested = Qt.point(-1, -1); }
                function follow(at) {
                    if (armed || !opened || full.running || presence.running) return;
                    if (rested.x < 0) rested = at;
                    else if (Math.abs(at.x - rested.x) + Math.abs(at.y - rested.y) > 3) armed = true;
                }

                width: column.width
                height: Math.max(0, presence.grown() * full.value)
                clip: true

                readonly property real seen: Math.max(0, Math.min(1, presence.value))
                property bool arrived: false
                Component.onCompleted: Qt.callLater(() => row.arrived = true)
                Spring {
                    id: presence
                    target: row.arrived && !row.modelData.leaving && !popup.blocked && (!popup.fullscreen || row.notice.critical) ? 1 : 0
                    onValueChanged: row.checkGone()
                }
                Spring {
                    id: full; moves: true
                    target: content.implicitHeight + Theme.noticeGap
                    onTargetChanged: if (presence.value < 0.1) snap()
                }
                function checkGone() {
                    if (modelData.leaving && presence.value < 0.005) Qt.callLater(Notices.gone, modelData);
                }
                Connections { target: row.modelData; function onLeavingChanged() { row.checkGone(); } }
                Binding { target: row.modelData; property: "held"; value: panel.hovered || popup.blocked || commands.open }

                function offer(x, y) {
                    Menus.opened(closer);
                    commands.offer(row.notice, x, y, () => row && swipe.throwOut());
                }
                Binding { target: row.modelData; property: "pointed"; value: panel.hovered || commands.open }
                HoverHandler {
                    id: pointed
                    onHoveredChanged: if (hovered) row.opened = true
                    onPointChanged: if (hovered) row.follow(point.scenePosition)
                }
                Connections {   // it has unfolded: from here
                    target: full
                    function onRunningChanged() {
                        if (full.running) { row.armed = false; row.rested = Qt.point(-1, -1); }
                        else if (pointed.hovered) row.follow(pointed.point.scenePosition);
                    }
                }
                // All fold together, when the pointer leaves the glass: nothing moves under it.
                Connections { target: panel; function onDesertedChanged() { if (panel.deserted) row.opened = false; } }

                Item {   // comes down with the glass
                    x: swipe.offset
                    y: popup.side === "bottom" ? 0 : row.height - full.value
                    width: parent.width
                    height: full.value
                    opacity: Math.max(0, Math.min(1, presence.value * 1.6 - 0.6)) * swipe.fade

                    Rectangle {
                        anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                        radius: Theme.tileRadius
                        color: Theme.highlight
                        opacity: glow.value * 0.6
                        Spring { id: glow; target: pointed.hovered ? 1 : 0 }
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: !row.modelData.leaving
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onClicked: e => {
                            if (e.button === Qt.MiddleButton) { swipe.throwOut(); return; }
                            if (e.button === Qt.RightButton) {
                                const p = mapToItem(null, e.x, e.y);
                                row.offer(p.x, p.y);
                                return;
                            }
                            Cove.tap();
                            Notices.leave(row.modelData);   // the others of its app were not opened: they stay in the list
                            row.notice.open();
                        }
                    }

                    ColumnLayout {
                        id: content
                        x: 16
                        y: Theme.noticeGap / 2
                        width: parent.width - 32
                        spacing: 0

                        RowLayout {
                            spacing: 10
                            Loader {
                                Layout.alignment: Qt.AlignTop
                                Layout.preferredWidth: Theme.iconSize
                                Layout.preferredHeight: Theme.iconSize
                                transform: Translate { y: title.parent.y + title.y + (title.height - Theme.iconSize) / 2 }   // the middle of the title
                                sourceComponent: row.notice.critical ? bell : row.modelData.popupOwn ? mark : row.modelData.popupIcon !== "" ? appIcon : bell
                                Component { id: mark; Icon { path: Icons.sula } }
                                Component { id: appIcon; MonoIcon { size: Theme.iconSize; source: row.modelData.popupIcon } }
                                Component {
                                    id: bell
                                    Icon {
                                        path: row.notice.critical ? Icons.warning : Icons.bell
                                        color: row.notice.critical ? Theme.alert : Theme.text
                                    }
                                }
                            }
                            ColumnLayout {
                                Layout.alignment: Qt.AlignTop
                                spacing: 2
                                RowLayout {
                                    spacing: 10
                                    Label {
                                        id: title
                                        Layout.fillWidth: true
                                        text: row.modelData.popupTitle
                                        font.weight: Theme.strongWeight
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }
                                    Item {   // how many the app sent, or "more" and the cross under the pointer
                                        id: end
                                        readonly property bool lit: (pointed.hovered || commands.open && commands.notice === row.notice) && !swipe.out
                                        readonly property real wide: 2 * Theme.iconSize + 13
                                        Spring { id: room; moves: true; target: end.lit ? 1 : 0 }
                                        visible: implicitWidth > 0.5
                                        readonly property real rest: many.count > 1 ? many.implicitWidth : 0
                                        implicitWidth: rest + (Math.max(rest, wide) - rest) * Math.max(0, room.value)
                                        implicitHeight: title.implicitHeight
                                        Label {
                                            id: many
                                            property int count: 1
                                            Binding on count { when: !row.modelData.leaving; value: row.modelData.list.length; restoreMode: Binding.RestoreNone }
                                            anchors.right: parent.right
                                            visible: count > 1
                                            opacity: 1 - dots.opacity
                                            text: count
                                            color: BarTone.lit(glow.value)
                                        }
                                        MoreButton {
                                            id: dots
                                            anchors { right: parent.right; rightMargin: Theme.iconSize + 8; verticalCenter: parent.verticalCenter }
                                            shown: end.lit
                                            onClicked: { const p = mapToItem(null, width / 2, popup.side === "bottom" ? -8 : height + 8); row.offer(p.x, p.y); }
                                        }
                                        CloseButton {
                                            anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }   // the circle ends 12 px inside the hover shade, as in the list
                                            shown: pointed.hovered && !swipe.out
                                            onClicked: swipe.throwOut()
                                        }
                                    }
                                }
                                RowLayout {
                                    spacing: 10
                                    visible: body.text !== "" || picture.there
                                    NoticeWords {
                                        id: body
                                        Layout.fillWidth: true
                                        Layout.alignment: Qt.AlignTop
                                        lead: row.modelData.popupSender
                                        said: row.modelData.popupBody
                                        color: BarTone.lit(glow.value)
                                        wrapMode: Text.Wrap
                                        maximumLineCount: row.opened ? 8 : 2
                                    }
                                    ClippingRectangle {   // under the title: the cross is in the same corner in all of them
                                        id: frame
                                        visible: picture.there
                                        Layout.alignment: Qt.AlignTop
                                        Layout.topMargin: 2
                                        Layout.preferredWidth: 40
                                        Layout.preferredHeight: 40
                                        radius: 8
                                        color: Theme.highlight
                                        Image {
                                            id: picture
                                            readonly property bool there: row.modelData.popupImage !== "" && status !== Image.Error
                                            anchors.fill: parent
                                            source: row.modelData.popupImage
                                            sourceSize: Qt.size(80, 80)
                                            fillMode: Image.PreserveAspectCrop
                                            asynchronous: true
                                        }
                                    }
                                }
                            }
                        }

                        Unfold {
                            open: row.opened && row.modelData.popupActions.length > 0
                            contentHeight: 8 + buttons.implicitHeight
                            NoticeActions {
                                id: buttons
                                x: 8 + Theme.menuIndent
                                y: 8
                                width: parent.width - x - 8
                                enabled: row.armed   // else the press goes on to the notification
                                usable: row.armed && !row.modelData.leaving
                                actions: row.modelData.popupActions
                                onChosen: action => {
                                    const notice = row.notice;
                                    Notices.leave(row.modelData);
                                    notice.run(action);
                                    notice.dismiss();
                                }
                            }
                        }
                    }
                }

                Swipe {
                    id: swipe
                    anchors.fill: parent
                    enabled: !row.modelData.leaving
                    onThrown: Notices.dismiss(row.modelData)
                }
            }
        }
    }
}
