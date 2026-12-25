import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Hyprland
import Quickshell.Wayland
import Quickshell.Widgets
import qs.common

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
    readonly property bool fullscreen: (groups.length > 0 || welcome) && Notices.fullscreenOn(screen)
    // A menu that needs the room: they go back up until it closes.
    readonly property bool blocked: menus.some(menu => menu.joined && (loose ? position === Place.bar && menu.joinLeft < screen.height / 2
        : menu.joinRight + 2 * Theme.menuRadius > joinLeft && menu.joinLeft - 2 * Theme.menuRadius < joinRight))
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
        active: popup.groups.length > 0 || popup.greeting

        PanelWindow {
            id: panel
            readonly property int margin: Theme.shadowReach + Theme.shadowDrop   // for the shadow
            // With Reduce motion the glass fades with the last notice, or the first
            readonly property real veil: {
                if (!Accessibility.reduceMotion) return 1;
                let most = hello.item?.seen ?? 0;
                for (let i = 0; i < rows.count; i++) most = Math.max(most, rows.itemAt(i)?.seen ?? 0);
                return most;
            }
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
            readonly property bool detached: popup.loose || Options.detachedMenus && !popup.fullscreen
            implicitHeight: Theme.menuMaxHeight + margin + glass.offset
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
                offset: popup.loose ? Theme.menuRadius : detached ? Options.menuOffset : 0   // loose, as far from the top as from the side
                anchors.fill: parent
                screen: panel.screen
                across: popup.joinLeft - panel.margin
                down: panel.from
                l: panel.margin
                r: l + Theme.noticeWidth
                b: panel.glassHeight
                opacity: panel.veil
                c: panel.corner
            }

            Item {
                id: area
                y: popup.side === "bottom" ? parent.height - glass.offset - height : glass.offset
                x: panel.margin
                width: Theme.noticeWidth
                height: panel.glassHeight
                clip: true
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
                            shown: popup.welcome && !popup.blocked && !popup.fullscreen && Arrange.screen !== popup.screen.name
                            low: popup.side === "bottom"
                            onGone: if (!popup.welcome) popup.greeting = false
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
                HoverHandler { id: pointed; onHoveredChanged: if (hovered) row.opened = true }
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
                            row.notice.open();
                            Notices.dismiss(row.modelData);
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
                                    Label {   // how many the app sent
                                        property int count: 1
                                        Binding on count { when: !row.modelData.leaving; value: row.modelData.list.length; restoreMode: Binding.RestoreNone }
                                        visible: count > 1
                                        text: count
                                        color: BarTone.lit(glow.value)
                                    }
                                    MoreButton {
                                        shown: (pointed.hovered || commands.open && commands.notice === row.notice) && !swipe.out
                                        onClicked: { const p = mapToItem(null, width / 2, popup.side === "bottom" ? -8 : height + 8); row.offer(p.x, p.y); }
                                    }
                                    CloseButton {
                                        Layout.rightMargin: 5   // the circle ends 12 px inside the hover shade, as in the list
                                        shown: pointed.hovered && !swipe.out
                                        onClicked: swipe.throwOut()
                                    }
                                }
                                Label {
                                    Layout.fillWidth: true
                                    visible: text !== ""
                                    text: row.modelData.popupBody
                                    color: BarTone.lit(glow.value)
                                    wrapMode: Text.Wrap
                                    elide: Text.ElideRight
                                    maximumLineCount: row.opened ? 8 : 2
                                }
                            }
                            ClippingRectangle {
                                visible: row.modelData.popupImage !== "" && picture.status !== Image.Error
                                Layout.alignment: Qt.AlignTop
                                Layout.preferredWidth: 40
                                Layout.preferredHeight: 40
                                radius: 8
                                color: Theme.highlight
                                Image {
                                    id: picture
                                    anchors.fill: parent
                                    source: row.modelData.popupImage
                                    sourceSize: Qt.size(80, 80)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                }
                            }
                        }

                        Unfold {
                            open: row.opened && row.modelData.popupActions.length > 0
                            contentHeight: 8 + Theme.menuRowHeight
                            Row {
                                id: buttons
                                readonly property int count: Math.min(3, row.modelData.popupActions.length)
                                x: 8 + Theme.menuIndent
                                y: 8
                                width: parent.width - x - 8
                                spacing: 6
                                Repeater {
                                    model: row.modelData.popupActions.slice(0, 3)
                                    Button {
                                        group: row.modelData
                                        width: (buttons.width - (buttons.count - 1) * buttons.spacing) / buttons.count
                                    }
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

            component Button: Rectangle {
                id: button
                required property var modelData   // the action
                property var group
                height: Theme.menuRowHeight
                radius: 7
                color: Theme.highlight
                Rectangle {
                    anchors.fill: parent
                    radius: 7
                    color: Theme.highlight
                    opacity: lit.value
                    Spring { id: lit; target: buttonMouse.containsMouse ? 1 : 0 }
                }
                Label {
                    anchors { fill: parent; leftMargin: 8; rightMargin: 8 }
                    horizontalAlignment: Text.AlignHCenter
                    text: button.modelData?.text ?? ""
                    elide: Text.ElideRight
                }
                MouseArea {
                    id: buttonMouse
                    anchors.fill: parent
                    enabled: !button.group.leaving
                    hoverEnabled: true
                    onClicked: { Cove.tap(); button.modelData.invoke(); Notices.dismiss(button.group); }
                }
            }
        }
    }
}
