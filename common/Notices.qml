pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland

// The notifications: those kept, and those on show now, one group per app.
Singleton {
    id: notices

    property var all: []     // the newest first
    property var shown: []   // the groups on show, the oldest first

    readonly property string popupScreen: Options.stored("noticeScreen") ?? ""
    readonly property var popupScreens: Quickshell.screens.map(screen => screen.name)
    readonly property var resolvedPopupScreen: Quickshell.screens.find(screen => screen.name === popupScreen)
        ?? Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name)
        ?? Quickshell.screens[0] ?? null

    function setPopupScreen(name) {
        return (name === "" || popupScreens.includes(name)) && Options.set("noticeScreen", name);
    }

    // The history is in view, so what arrives shows there.
    property bool watching: false
    onWatchingChanged: if (watching) shown.filter(g => !g.face.critical).forEach(leave)

    // Do not disturb: only the critical ones show.
    property bool quiet: false
    function setQuiet(on) {
        quiet = on;
        saved.setText(on ? "on\n" : "off\n");
        if (on) shown.filter(g => !g.face.critical).forEach(leave);
    }
    FileView {
        id: saved
        path: Quickshell.env("HOME") + "/.config/kyma/do-not-disturb"
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: quiet = saved.text().trim() === "on"

    NotificationServer {
        keepOnReload: false
        persistenceSupported: true
        actionsSupported: true
        imageSupported: true
        onNotification: n => notices.add(n)
    }

    function add(source) {
        source.tracked = true;
        const notice = noticeComponent.createObject(notices, { source: source });
        notice.closed.connect(() => notices.remove(notice));
        notice.changed.connect(() => notices.show(notice));
        all = [notice, ...all];
        if (all.length > 50) all[all.length - 1].expire();   // they hold pictures
        show(notice, true);
    }
    function remove(notice) {
        all = all.filter(n => n !== notice);
        for (const group of shown) {
            if (!group.list.includes(notice)) continue;
            group.list = group.list.filter(n => n !== notice);
            if (group.list.length === 0) leave(group);
            else if (!group.leaving) group.face = group.list[group.list.length - 1];
        }
        if (!shown.some(g => g.face === notice)) notice.destroy(1000);
    }
    function clear() { [...all].forEach(n => n.dismiss()); }

    function show(notice, fresh = false) {
        const screen = resolvedPopupScreen;
        if (!screen) return;
        if (!notice.critical && (quiet || watching || fullscreenOn(screen))) {
            if (notice.passing) notice.expire();
            return;
        }
        // Replacements (such as progress updates) and silent requests stay quiet.
        if (fresh && !quiet && notice.source.urgency !== NotificationUrgency.Low
                && !notice.source.hints["suppress-sound"] && !chime.running) {
            Cove.play("notification");
            chime.start();
        }
        const same = shown.filter(g => g.key === notice.key && !g.leaving);
        const here = same.find(g => g.screenName === screen.name);
        same.filter(g => g !== here).forEach(leave);
        if (here) { here.add(notice); return; }

        const group = groupComponent.createObject(notices, { key: notice.key, screenName: screen.name, face: notice, list: [notice] });
        shown = [...shown, group];
        const staying = shown.filter(g => !g.leaving);
        if (staying.length > 3) leave(staying.find(g => !g.face.critical && g !== group) ?? staying[0]);
    }
    Timer { id: chime; interval: 800 }   // one sound for a burst

    function leave(group) {
        if (group.leaving) return;
        group.leaving = true;
        group.list.filter(n => n.passing).forEach(n => n.expire());
    }
    function dismiss(group) {
        leave(group);
        [...group.list].forEach(n => n.dismiss());
    }
    function gone(group) {   // its glass is back in the bar
        if (!shown.includes(group)) return;
        shown = shown.filter(g => g !== group);
        if (!all.includes(group.face)) group.face.destroy(1000);
        group.destroy(1000);
    }

    // Full screen, and not just maximised.
    function fullscreenOn(screen) {
        return (Hyprland.monitorFor(screen)?.activeWorkspace?.hasFullscreen ?? false)
            && ToplevelManager.toplevels.values.some(t => t.fullscreen && t.screens.includes(screen));
    }

    Connections {   // a screen was unplugged
        target: Quickshell
        function onScreensChanged() {
            notices.shown.filter(g => !Quickshell.screens.some(s => s.name === g.screenName)).forEach(g => notices.gone(g));
        }
    }

    // The lock screen (scripts/lock-info) asks how many are kept, not yet dismissed.
    IpcHandler {
        target: "notices"
        function count(): int { return notices.all.length; }
    }

    Component { id: noticeComponent; Notice {} }
    Component {
        id: groupComponent
        Scope {
            id: group
            property string key: ""
            property string screenName: ""
            property var list: []
            property var face: null   // the one that shows
            property bool leaving: false
            property bool held: false   // the pointer is on it, or a menu is over it

            function add(notice) {
                list = [...list.filter(n => n !== notice), notice];
                face = notice;
                if (timer.running) timer.restart();
            }
            Timer {
                id: timer
                interval: Theme.noticeTime
                running: !group.leaving && !group.held && !(group.face?.critical ?? false)
                onTriggered: notices.leave(group)
            }
        }
    }
}
