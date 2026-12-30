import QtQuick
import QtQuick.Layouts
import Quickshell
import qs.common
import qs.pieces
import qs.services
import qs.common.state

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
            MenuSpring { id: seen; target: app.open ? 1 : 0 }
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
                    NoticeEntry {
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
                        MenuSpring { id: told; target: lines.open ? 1 : 0 }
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

        NoticeEntry {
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
}
