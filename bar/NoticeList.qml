import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common

// The notifications kept, one entry per app. Several of the same app are one, with the last of them, and unfold on request.
// What is cleared stays drawn until its place has closed, and what arrives opens its own: nothing pops in or out.
ColumnLayout {
    id: list
    property var asked: null       // the one whose menu is open
    property string unfolded: ""   // the app whose notifications show
    signal chosen()
    signal rightClicked(var notice, real x, real y, var clear)   // from here; `clear` puts away what was clicked

    // What is drawn: those kept, and those on their way out. With none kept it stays as it was: the menu folds it whole.
    property var drawn: []
    property var apps: []   // in the order they came to be here: one that has news does not move from under the pointer
    readonly property bool empty: Notices.all.length === 0
    property bool live: false   // it was shown already: what comes now opens
    function gather() {
        const fresh = Notices.all.filter(notice => !drawn.includes(notice));
        const all = drawn.some(isKept) ? [...fresh, ...drawn] : fresh.length > 0 ? fresh : drawn;
        const keys = [...new Set(all.map(notice => notice.key))];
        apps = [...keys.filter(key => !apps.includes(key)), ...apps.filter(key => keys.includes(key))];
        drawn = all;
    }
    function isKept(notice) { return Notices.all.includes(notice); }
    function drop(gone) {
        if (empty) return;
        drawn = drawn.filter(notice => !gone.includes(notice));
        apps = apps.filter(key => drawn.some(notice => notice.key === key));
    }
    function forget() { if (empty) { drawn = []; apps = []; } }
    Connections { target: Notices; function onAllChanged() { list.gather(); } }
    Component.onCompleted: { gather(); Qt.callLater(() => list.live = true); }

    // How far what is still moving carries each one below it, and at the end what is below them all.
    function shifts(rows) {
        const all = [0];
        for (let i = 0; i < rows.count; i++) all.push(all[i] + (rows.itemAt(i)?.offset ?? 0));
        return all;
    }
    readonly property var carried: shifts(repeater)
    readonly property real offset: carried[repeater.count] ?? 0

    spacing: 0

    Repeater {
        id: repeater
        model: ScriptModel { values: list.apps }   // keeps the rows that stay

        Unfold {
            id: app
            required property string modelData
            required property int index
            readonly property var mine: list.drawn.filter(n => n.key === modelData)
            readonly property var kept: mine.filter(list.isKept)
            readonly property bool going: kept.length === 0 && !list.empty
            // On its way out it stays as it was
            property var face: null
            property int count: 1
            Binding on face { when: app.kept.length > 0; value: app.kept[0]; restoreMode: Binding.RestoreNone }
            Binding on count { when: app.kept.length > 0; value: app.kept.length; restoreMode: Binding.RestoreNone }
            readonly property bool several: count > 1

            property bool arrived: !list.live
            Component.onCompleted: if (arrived) arrived = true; else Qt.callLater(() => app.arrived = true)
            open: arrived && !going
            contentHeight: parts.implicitHeight
            opacity: Math.max(0, Math.min(1, seen.value))
            Spring { id: seen; target: app.open ? 1 : 0 }
            readonly property bool gone: going && offset < 0.5
            onGoneChanged: if (gone) Qt.callLater(() => { if (app?.gone) list.drop(app.mine); })

            readonly property var carried: list.shifts(each)
            transform: Translate { y: list.carried[app.index] ?? 0 }

            ColumnLayout {
                id: parts
                x: 8
                width: parent.width - 16
                spacing: 0

                Unfold {   // the app, with the last one
                    id: top
                    open: app.several
                    contentHeight: header.implicitHeight
                    Entry {
                        id: header
                        x: 8
                        width: parent.width - 16
                        notice: app.face
                        badge: true
                        title: app.face?.app ?? ""
                        lead: app.face && app.face.title !== app.face.app ? app.face.title : ""
                        joint: ": "
                        said: (app.face?.body ?? "").replace(/\s+/g, " ")
                        end: app.count
                        folds: true
                        turned: lines.open
                        onFold: { Cove.tap(); list.unfolded = lines.open ? "" : app.modelData; }
                        onChosen: fold()
                        onOffered: (x, y) => {
                            const p = mapToItem(list, x, y);
                            list.rightClicked(app.face, p.x, p.y, () => { if (app) Notices.dismissAll(app.kept); });
                        }
                        asked: !lines.open && app.several && list.asked !== null && list.asked === app.face
                    }
                }
                Unfold {
                    id: lines
                    open: !app.several || list.unfolded === app.modelData
                    contentHeight: column.implicitHeight
                    transform: Translate { y: top.offset }

                    ColumnLayout {
                        id: column
                        x: 8
                        opacity: Math.max(0, Math.min(1, told.value))   // as they fold into the line of the app, not over it
                        Spring { id: told; target: lines.open ? 1 : 0 }
                        width: parent.width - 16
                        spacing: 0
                        Repeater {
                            id: each
                            model: ScriptModel { values: app.mine }
                            Line { owner: app; opener: header; shown: lines.open }
                        }
                    }
                }
            }
        }
    }

    // The icon of the app.
    component Badge: Loader {
        id: badge
        property var notice: null
        readonly property string picture: notice?.icon ?? ""   // inside the Loader, these names are its own
        readonly property bool critical: notice?.critical ?? false
        width: Theme.iconSize
        height: Theme.iconSize
        sourceComponent: badge.critical ? symbol : badge.notice?.own ? mark : badge.picture === "" ? symbol : own
        Component { id: mark; Icon { path: Icons.sula } }
        Component { id: own; MonoIcon { size: Theme.iconSize; source: badge.picture } }
        Component {
            id: symbol
            Icon {
                path: badge.critical ? Icons.warning : Icons.bell
                color: badge.critical ? Theme.alert : Theme.text
            }
        }
    }

    // One notification. Thrown out or cleared, the others close the gap.
    component Line: Unfold {
        id: line
        required property var modelData
        required property int index
        property var owner: null       // its app here
        property Item opener: null     // the line of the app
        property bool shown: false     // and that one is unfolded, or not there
        readonly property bool going: !list.isKept(modelData)
        transform: Translate { y: line.owner?.carried[line.index] ?? 0 }

        property bool arrived: !list.live || !owner.arrived   // a new app opens whole
        Component.onCompleted: if (arrived) arrived = true; else Qt.callLater(() => line.arrived = true)
        open: arrived && (!going || owner.going || list.empty)   // the last of its app goes with it
        contentHeight: entry.implicitHeight
        readonly property bool gone: !open && arrived && offset < 0.5
        onGoneChanged: if (gone) Qt.callLater(() => { if (line?.gone) list.drop([line.modelData]); })

        Entry {
            id: entry
            readonly property bool today: line.modelData.time.toDateString() === new Date().toDateString()
            x: 8
            width: parent.width - 16
            notice: line.modelData
            badge: !line.owner.several
            opener: line.owner.several ? line.opener : null
            title: line.modelData.title
            lead: line.owner.several ? "" : line.modelData.sentBy   // else the line of the app says it
            said: turned ? line.modelData.body : line.modelData.body.replace(/\s+/g, " ")
            end: today ? Qt.formatTime(line.modelData.time, "HH:mm") : Qt.formatDate(line.modelData.time, "dd/MM")
            closes: true
            folds: turned || cut || line.modelData.body.includes("\n") || line.modelData.actions.length > 0
            usable: !line.going
            onFold: { Cove.tap(); turned = !turned; }
            onChosen: {
                Cove.tap();
                list.chosen();   // first: opening takes the line away
                line.modelData.open();
            }
            onRan: action => {
                const notice = line.modelData;
                list.chosen();
                notice.run(action);
                notice.dismiss();
            }
            onThrown: line.modelData.dismiss()
            onOffered: (x, y) => {
                const p = mapToItem(list, x, y);
                list.rightClicked(line.modelData, p.x, p.y, () => line && entry.throwOut());
            }
            asked: list.asked === line.modelData && line.shown
        }
    }

    // What a line looks like, for one notification or for all of an app.
    component Entry: Item {
        id: entry
        property var notice: null
        property bool badge: false
        property string title: ""
        property string lead: ""
        property string joint: " · "
        property string said: ""
        property string end: ""
        property bool closes: false    // has a cross
        property bool folds: false     // there is more of it, and an arrow for that
        property bool turned: false
        property bool asked: false
        property bool usable: true
        readonly property bool two: lead !== "" || said !== ""   // lines
        readonly property bool cut: heading.truncated || body.truncated
        signal chosen()
        signal fold()
        signal ran(var action)
        signal thrown()
        signal offered(real x, real y)
        function throwOut() { swipe.throwOut(); }

        implicitHeight: two || turned ? Math.max(42, words.implicitHeight + 8) : Theme.menuRowHeight

        // For the arrows (MenuKeys)
        property bool picked: false
        property Item opener: null
        readonly property bool takesKeys: usable
        readonly property bool pointed: hover.inside && !Menus.keyed || picked
        readonly property bool more: true
        readonly property var inner: buttons.item ? [buttons.item] : []
        function press() { chosen(); }
        function offer() { offered(dots.mapToItem(entry, dots.width / 2, 0).x, dots.mapToItem(entry, 0, dots.height).y + 8); }

        HoverHandler { id: hover; margin: 8; readonly property bool inside: hovered && point.position.y >= 0 && point.position.y < entry.height }   // as MenuRow
        Item {
            anchors.fill: parent
            transform: Translate { x: swipe.offset }
            opacity: swipe.fade
            Rectangle {
                anchors { fill: parent; leftMargin: entry.badge ? -8 : Theme.menuIndent - 8; rightMargin: -8 }
                radius: 7
                color: Theme.highlight
                opacity: glow.value
                QuickSpring { id: glow; quick: true; target: entry.pointed || entry.asked ? 1 : 0 }
            }
            MouseArea {
                anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
                enabled: entry.usable
                acceptedButtons: entry.closes ? Qt.LeftButton | Qt.RightButton | Qt.MiddleButton : Qt.LeftButton | Qt.RightButton
                onClicked: e => {
                    if (e.button === Qt.LeftButton) entry.press();
                    else if (e.button === Qt.MiddleButton) swipe.throwOut();
                    else entry.offered(e.x - 8, e.y);
                }
            }
            Badge {
                y: words.y + heading.parent.y + heading.y + (heading.lineTall - Theme.iconSize) / 2   // the middle of the title
                opacity: Math.max(0, Math.min(1, marked.value))
                visible: opacity > 0.01
                notice: entry.notice
                Spring { id: marked; target: entry.badge ? 1 : 0 }
            }
            ColumnLayout {
                id: words
                anchors { left: parent.left; right: parent.right; top: parent.top; leftMargin: Theme.menuIndent; rightMargin: 2 }
                anchors.topMargin: entry.two || entry.turned ? 4 : (Theme.menuRowHeight - heading.lineTall) / 2
                spacing: 0
                RowLayout {
                    spacing: 10
                    Label {
                        id: heading
                        readonly property real lineTall: implicitHeight / Math.max(1, lineCount)
                        Layout.fillWidth: true
                        text: entry.title
                        elide: Text.ElideRight
                        wrapMode: entry.turned ? Text.Wrap : Text.NoWrap
                        maximumLineCount: entry.turned ? 4 : 1
                    }
                    Item {   // the time or how many, or under the pointer what can be done with it
                        id: tail
                        Layout.alignment: Qt.AlignTop
                        readonly property bool lit: (entry.pointed || entry.asked) && !swipe.out
                        readonly property int step: Theme.iconSize + 3
                        readonly property real reach: 5 + Theme.iconSize + (entry.closes ? step : 0) + (entry.folds ? step : 0)
                        Spring { id: room; moves: true; target: tail.lit ? 1 : 0 }
                        implicitWidth: rest.width + Math.max(0, reach - rest.width) * Math.max(0, room.value)
                        implicitHeight: heading.lineTall
                        Row {
                            id: rest
                            anchors.right: parent.right
                            spacing: 10
                            Label {
                                opacity: 1 - dots.opacity
                                text: entry.end
                                color: BarTone.lit(glow.value)
                            }
                            Label {   // of an app it always shows, as in the other menus
                                visible: entry.folds && !entry.closes
                                text: "›"
                                color: BarTone.lit(glow.value)
                                rotation: turn.value
                            }
                        }
                        Spring { id: turn; moves: true; target: entry.turned ? 90 : 0 }
                        Spring { id: aside; moves: true; target: entry.picked && !cross.shown ? 0 : 1 }   // with the keys there is no cross
                        CloseButton {   // the rest of the text and the buttons of the app (Pedro, 2026-12-25)
                            symbol: Icons.chevronRight
                            anchors { right: dots.left; rightMargin: 3; verticalCenter: parent.verticalCenter }
                            rotation: turn.value
                            shown: entry.folds && entry.closes && tail.lit
                            onClicked: entry.fold()
                        }
                        MoreButton {
                            id: dots
                            anchors { right: parent.right; verticalCenter: parent.verticalCenter }
                            anchors.rightMargin: entry.closes ? aside.value * (Theme.iconSize + 8) : 10 + 5
                            shown: tail.lit
                            onClicked: entry.offer()
                        }
                        CloseButton {
                            id: cross
                            anchors { right: parent.right; rightMargin: 5; verticalCenter: parent.verticalCenter }
                            shown: entry.closes && hover.inside && !Menus.keyed && !swipe.out
                            onClicked: swipe.throwOut()
                        }
                    }
                }
                NoticeWords {
                    id: body
                    Layout.fillWidth: true
                    visible: entry.two
                    lead: entry.lead
                    joint: entry.joint
                    room: words.width
                    said: entry.said
                    color: BarTone.lit(glow.value)
                    wrapMode: entry.turned && entry.closes ? Text.Wrap : Text.NoWrap
                    maximumLineCount: entry.turned && entry.closes ? 40 : 1
                }
                Loader {
                    id: buttons
                    active: entry.closes && entry.turned && entry.notice.actions.length > 0
                    visible: active
                    Layout.fillWidth: true
                    Layout.topMargin: 6
                    Layout.bottomMargin: 4
                    sourceComponent: NoticeActions {
                        actions: entry.notice.actions
                        usable: entry.usable
                        onChosen: action => entry.ran(action)
                    }
                }
            }
        }
        Swipe {
            id: swipe
            enabled: entry.closes
            anchors { fill: parent; leftMargin: -8; rightMargin: -8 }
            onThrown: entry.thrown()
        }
    }
}
