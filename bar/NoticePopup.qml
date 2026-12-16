import QtQuick
import QtQuick.Layouts
import Quickshell
import Quickshell.Wayland
import Quickshell.Widgets
import qs.common

// The notifications that just arrived: one piece of glass that flows down from the right end of
// the bar, and grows as more come. Nothing exists while there are none.
Scope {
    id: popup
    required property var screen
    property var menus: null   // the MenuHost of the bar, if there is one

    readonly property var groups: Notices.shown.filter(g => g.screenName === screen.name)
    readonly property bool fullscreen: groups.length > 0 && Notices.fullscreenOn(screen)
    // A menu that needs the room: they go back up until it closes.
    readonly property bool blocked: menus !== null && menus.joined && menus.joinRight + 2 * Theme.menuRadius > joinLeft

    // Where the glass meets the bar, for the bar's bottom line.
    readonly property bool joined: loader.item !== null && (!blocked || loader.item.glassHeight > 0)
    readonly property real joinLeft: joinRight - Theme.noticeWidth
    readonly property real joinRight: screen.width - Theme.menuRadius
    readonly property real joinCorner: loader.item?.corner ?? 0

    LazyLoader {
        id: loader
        active: popup.groups.length > 0

        PanelWindow {
            id: panel
            readonly property int margin: Theme.shadowReach + Theme.shadowDrop   // for the shadow
            readonly property real grown: Math.max(0, Math.min(1, column.height / Theme.noticeGap / 4))
            readonly property real glassHeight: column.height + Theme.noticeGap * grown
            readonly property real corner: Math.min(Theme.menuRadius, glassHeight / 2)
            readonly property bool hovered: hover.hovered

            visible: true
            color: "transparent"
            screen: popup.screen
            anchors { top: true; right: true }
            implicitWidth: margin + Theme.noticeWidth + Theme.menuRadius
            implicitHeight: Theme.menuMaxHeight + margin
            // Over a full screen window the bar is not there: it comes out of the edge.
            exclusionMode: popup.fullscreen ? ExclusionMode.Ignore : ExclusionMode.Normal
            exclusiveZone: 0
            WlrLayershell.layer: WlrLayer.Overlay
            WlrLayershell.namespace: "kyma-menu"   // looks like one, so it shares the blur rule
            mask: Region { item: area }
            ClickGuard {}

            MenuGlass {
                anchors.fill: parent
                screen: panel.screen
                across: panel.screen.width - panel.width
                down: popup.fullscreen ? 0 : Theme.barHeight
                l: panel.margin
                r: l + Theme.noticeWidth
                b: panel.glassHeight
                c: panel.corner
            }

            Item {
                id: area
                property bool paper: true   // see Ink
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
                        model: ScriptModel { values: popup.groups }   // keeps the rows that stay
                        Group {}
                    }
                }
            }

            component Group: Item {
                id: row
                required property var modelData
                readonly property var notice: modelData.face
                property bool opened: false   // it was pointed at: shows everything

                width: column.width
                height: Math.max(0, presence.value * full.value)
                clip: true

                property bool arrived: false
                Component.onCompleted: Qt.callLater(() => row.arrived = true)
                Spring {
                    id: presence
                    target: row.arrived && !row.modelData.leaving && !popup.blocked && (!popup.fullscreen || row.notice.critical) ? 1 : 0
                    onValueChanged: row.checkGone()
                }
                Spring {
                    id: full
                    target: content.implicitHeight + Theme.noticeGap
                    onTargetChanged: if (presence.value < 0.1) snap()
                }
                function checkGone() {
                    if (modelData.leaving && presence.value < 0.005) Qt.callLater(Notices.gone, modelData);
                }
                Connections { target: row.modelData; function onLeavingChanged() { row.checkGone(); } }
                Binding { target: row.modelData; property: "held"; value: panel.hovered || popup.blocked }

                HoverHandler { id: pointed; onHoveredChanged: if (hovered) row.opened = true }
                // All fold together, when the pointer leaves the glass: nothing moves under it.
                Connections { target: panel; function onHoveredChanged() { if (!panel.hovered) row.opened = false; } }

                Item {   // comes down with the glass
                    x: swipe.offset
                    y: row.height - full.value
                    width: parent.width
                    height: full.value
                    opacity: Math.max(0, Math.min(1, presence.value * 1.6 - 0.6)) * swipe.fade

                    Rectangle {
                        anchors { fill: parent; leftMargin: 6; rightMargin: 6 }
                        radius: Theme.tileRadius
                        color: Ink.of(this).highlight
                        opacity: glow.value * 0.6
                        Spring { id: glow; target: pointed.hovered ? 1 : 0 }
                    }
                    MouseArea {
                        anchors.fill: parent
                        enabled: !row.modelData.leaving
                        acceptedButtons: Qt.LeftButton | Qt.RightButton | Qt.MiddleButton
                        onClicked: e => {
                            if (e.button !== Qt.LeftButton) { swipe.throwOut(); return; }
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
                                sourceComponent: row.notice.icon !== "" && !row.notice.critical ? appIcon : bell
                                Component { id: appIcon; MonoIcon { size: Theme.iconSize; source: row.notice.icon } }
                                Component {
                                    id: bell
                                    Icon {
                                        path: row.notice.critical ? Icons.warning : Icons.bell
                                        color: row.notice.critical ? Ink.of(this).alert : Ink.of(this).text
                                    }
                                }
                            }
                            ColumnLayout {
                                Layout.alignment: Qt.AlignTop
                                spacing: 2
                                RowLayout {
                                    spacing: 10
                                    Label {
                                        Layout.fillWidth: true
                                        text: row.notice.title
                                        font.weight: Theme.strongWeight
                                        elide: Text.ElideRight
                                        maximumLineCount: 1
                                    }
                                    Label {   // how many the app sent
                                        property int count: 1
                                        Binding on count { when: !row.modelData.leaving; value: row.modelData.list.length; restoreMode: Binding.RestoreNone }
                                        visible: count > 1
                                        text: count
                                        color: Ink.of(this).dimmed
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
                                    text: row.notice.body
                                    color: Ink.of(this).dimmed
                                    wrapMode: Text.Wrap
                                    elide: Text.ElideRight
                                    maximumLineCount: row.opened ? 8 : 2
                                }
                            }
                            ClippingRectangle {
                                visible: row.notice.image !== "" && picture.status !== Image.Error
                                Layout.alignment: Qt.AlignTop
                                Layout.preferredWidth: 40
                                Layout.preferredHeight: 40
                                radius: 8
                                color: Ink.of(this).highlight
                                Image {
                                    id: picture
                                    anchors.fill: parent
                                    source: row.notice.image
                                    sourceSize: Qt.size(80, 80)
                                    fillMode: Image.PreserveAspectCrop
                                    asynchronous: true
                                }
                            }
                        }

                        Unfold {
                            open: row.opened && row.notice.actions.length > 0
                            contentHeight: 8 + Theme.menuRowHeight
                            Row {
                                id: buttons
                                readonly property int count: Math.min(3, row.notice.actions.length)
                                x: 8 + Theme.menuIndent
                                y: 8
                                width: parent.width - x - 8
                                spacing: 6
                                Repeater {
                                    model: row.notice.actions.slice(0, 3)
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
                color: Ink.of(this).highlight
                Rectangle {
                    anchors.fill: parent
                    radius: 7
                    color: Ink.of(this).highlight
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
