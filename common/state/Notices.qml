pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import Quickshell.Services.Notifications
import Quickshell.Wayland
import qs.common.options
import qs.services

// The notifications: those kept, and those on show now, one group per app.
Singleton {
    id: notices

    property var all: []     // the newest first
    property var shown: []   // the groups on show, the oldest first

    readonly property string popupScreen: Options.stored("noticeScreen") ?? ""
    readonly property string popupPosition: Options.stored("noticePosition") ?? Options.defaults.noticePosition
    readonly property int popupDuration: Options.stored("noticeDuration") ?? Options.defaults.noticeDuration
    readonly property bool popupHideText: Options.stored("noticeHideText") ?? Options.defaults.noticeHideText
    readonly property var popupScreens: Quickshell.screens.map(screen => screen.name)
    readonly property var resolvedPopupScreen: Quickshell.screens.find(screen => screen.name === popupScreen)
        ?? Quickshell.screens.find(screen => screen.name === Hyprland.focusedMonitor?.name)
        ?? Quickshell.screens[0] ?? null

    function setPopupScreen(name) {
        return (name === "" || popupScreens.includes(name)) && Options.set("noticeScreen", name);
    }
    function setPopupPosition(position) { return Options.set("noticePosition", position); }
    function setPopupDuration(seconds) { return Options.set("noticeDuration", seconds); }
    function setPopupHideText(hide) { return Options.set("noticeHideText", hide); }

    property var seenApps: new Map()   // since the start
    // Those of before, by id: what each is called and its desktop entry, if it has one. Nothing of what they said is kept, and it is
    // only written when an app is new or has another name.
    readonly property var knownApps: new Map((Array.isArray(senders.current.apps) ? senders.current.apps : [])
        .filter(app => app && app.id && typeof app.id === "string" && typeof app.name === "string")
        .map(app => [app.id, { id: app.id, name: app.name, entry: typeof app.entry === "string" ? app.entry : "" }]))
    ChoicesFile {
        id: senders
        path: Quickshell.env("HOME") + "/.config/sula/notice-apps.json"
        blockLoading: false
        onReadyChanged: notices.keepSenders()   // some may have come before it was read
    }
    function keepSenders() {
        const known = new Map(knownApps);
        let fresh = false;
        for (const [id, app] of seenApps) {
            const before = known.get(id);
            if (before && before.name === app.name && before.entry === app.entry) continue;
            known.delete(id);   // to the end: the oldest leave first
            known.set(id, app);
            fresh = true;
        }
        if (fresh) senders.save({ apps: Array.from(known.values()).slice(-200) });
    }
    function installed(app) { return !app.entry || DesktopEntries.applications.values.length === 0 || DesktopEntries.byId(app.entry) !== null; }
    readonly property var silencedApps: Options.stored("noticeSilencedApps") ?? Options.defaults.noticeSilencedApps
    readonly property var silencedAppIds: new Set(silencedApps.map(app => app.id))
    readonly property var notificationApps: {
        const apps = new Map(silencedApps.map(app => [app.id, app]));
        for (const [id, app] of knownApps) if (apps.has(id) || installed(app)) apps.set(id, app);
        for (const [id, app] of seenApps) apps.set(id, app);
        return Array.from(apps.values(), app => ({
            id: app.id, name: app.name, silenced: silencedAppIds.has(app.id)
        })).sort((a, b) => a.name.localeCompare(b.name) || a.id.localeCompare(b.id));
    }

    function setAppSilenced(id, silenced) {
        if (typeof silenced !== "boolean") return false;
        const app = seenApps.get(id) ?? knownApps.get(id) ?? silencedApps.find(app => app.id === id);
        if (!app) return false;
        if (silenced === silencedAppIds.has(id)) return true;
        return Options.set("noticeSilencedApps", silenced ? [...silencedApps, { id: app.id, name: app.name }]
            : silencedApps.filter(app => app.id !== id));
    }

    onSilencedAppIdsChanged: {
        shown.filter(group => !group.leaving && silencedAppIds.has(group.key)).forEach(keepCritical);
    }

    // The history is in view, so what arrives shows there.
    property bool watching: false
    onWatchingChanged: if (watching) shown.filter(g => !g.face.critical).forEach(leave)

    // Do not disturb: only the critical ones show.
    property bool quiet: false
    readonly property bool quietWhileSharing: Options.stored("noticeQuietWhileSharing")
        ?? Options.defaults.noticeQuietWhileSharing
    readonly property bool sharingAvailable: ScreenSharing.available
    readonly property bool sharingQuiet: quietWhileSharing && sharingAvailable && ScreenSharing.active
    readonly property bool effectiveQuiet: quiet || sharingQuiet
    property var releaseSharing: null

    function setQuietWhileSharing(on) { return Options.set("noticeQuietWhileSharing", on); }
    function watchSharing() {
        if (quietWhileSharing && !releaseSharing) releaseSharing = ScreenSharing.acquire();
        else if (!quietWhileSharing && releaseSharing) {
            releaseSharing();
            releaseSharing = null;
        }
    }
    onQuietWhileSharingChanged: watchSharing()
    onSharingQuietChanged: {
        if (sharingQuiet) shown.filter(group => !group.leaving).forEach(keepCritical);
    }
    Component.onDestruction: if (releaseSharing) releaseSharing()

    function setQuiet(on) {
        quiet = on;
        saved.setText(on ? "on\n" : "off\n");
        if (on) shown.filter(g => !g.face.critical).forEach(leave);
    }
    FileView {
        id: saved
        path: Quickshell.env("HOME") + "/.config/sula/do-not-disturb"
        blockLoading: true
        printErrors: false
    }
    Component.onCompleted: {
        quiet = saved.text().trim() === "on";
        watchSharing();
        // Start loading app identities before the first notification arrives.
        DesktopEntries.applications;
    }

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
        if (seenApps.get(notice.key)?.name !== notice.sender.name) {
            seenApps = new Map(seenApps).set(notice.key, notice.sender);
            keepSenders();
        }
        notice.closed.connect(() => notices.remove(notice));
        notice.changed.connect(() => notices.show(notice));
        all = [notice, ...all];
        if (all.length > 50) all[all.length - 1].expire();   // they hold pictures
        show(notice, true);
    }
    function remove(notice) {
        if (all.includes(notice)) all = all.filter(n => n !== notice);
        for (const group of shown) {
            if (!group.list.includes(notice)) continue;
            group.list = group.list.filter(n => n !== notice);
            if (group.list.length === 0) leave(group);
            else if (!group.leaving) group.face = group.list[group.list.length - 1];
        }
        if (!shown.some(g => g.face === notice)) notice.destroy(1000);
    }
    function clear() { dismissAll(all); }
    function dismissAll(list) {   // out of the list in one go: one by one, a group would count down as it closes
        const going = [...list];
        all = all.filter(n => !going.includes(n));
        going.forEach(n => n.dismiss());
    }

    function show(notice, fresh = false) {
        const silenced = silencedAppIds.has(notice.key);
        if ((silenced || sharingQuiet) && !notice.critical) {
            // A replacement may have lost its critical urgency.
            const group = shown.find(g => !g.leaving && g.list.includes(notice));
            if (group) keepCritical(group);
            if (silenced) return;
        }
        const screen = resolvedPopupScreen;
        if (!screen) return;
        if (!notice.critical && (effectiveQuiet || watching || fullscreenOn(screen))) {
            if (notice.passing) notice.expire();
            return;
        }
        // Replacements (such as progress updates) and silent requests stay quiet.
        if (fresh && !effectiveQuiet && !silenced && notice.source.urgency !== NotificationUrgency.Low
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
        trim(group);
    }
    // Three at most. Under the pointer none leaves, or another would take its place as it is clicked: a couple more fit until
    // the pointer goes, and what comes after those is only in the list.
    function trim(fresh = null) {
        const staying = shown.filter(g => !g.leaving);
        if (staying.some(g => g.pointed)) {
            if (fresh && staying.length > 5 && !fresh.face.critical) leave(fresh);
            return;
        }
        for (let over = staying.length - 3; over > 0; over--) {
            const now = shown.filter(g => !g.leaving);
            leave(now.find(g => !g.face.critical && g !== fresh) ?? now[0]);
        }
    }
    Timer { id: chime; interval: 800 }   // one sound for a burst

    function keepCritical(group) {
        const critical = group.list.filter(notice => notice.critical);
        if (critical.length === 0) leave(group, true);
        else {
            group.list = critical;
            group.face = critical[critical.length - 1];
        }
    }

    function leave(group, keepPassing = false) {
        if (group.leaving) return;
        group.leaving = true;
        if (!keepPassing) group.list.filter(n => n.passing).forEach(n => n.expire());
    }
    function dismiss(group) {
        leave(group);
        dismissAll(group.list);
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
            property bool pointed: false   // the pointer is on the glass, or its right click menu is open
            onPointedChanged: if (!pointed) Qt.callLater(notices.trim)

            readonly property string popupApp: face?.app ?? ""
            readonly property string popupSender: notices.popupHideText ? "" : (face?.sentBy ?? "")
            readonly property string popupTitle: notices.popupHideText ? popupApp : (face?.title ?? "")
            readonly property string popupBody: notices.popupHideText ? "" : (face?.body ?? "")
            readonly property string popupImage: notices.popupHideText ? "" : (face?.image ?? "")
            readonly property string popupIcon: face?.icon ?? ""
            readonly property bool popupOwn: face?.own ?? false
            readonly property var popupActions: face?.actions ?? []

            readonly property bool expires: !leaving && face !== null && !face.critical
            readonly property int durationMs: notices.popupDuration * 1000
            property int remainingMs: durationMs
            property double startedAt: 0

            function add(notice) {
                list = [...list.filter(n => n !== notice), notice];
                face = notice;
                resetExpiry();
            }

            function resetExpiry() {
                timer.stop();
                remainingMs = durationMs;
                resumeExpiry();
            }

            function resumeExpiry() {
                if (!expires || held) return;
                timer.interval = Math.max(1, remainingMs);
                startedAt = Date.now();
                timer.start();
            }

            onExpiresChanged: resetExpiry()
            onDurationMsChanged: resetExpiry()
            onHeldChanged: {
                if (!held) resumeExpiry();
                else if (timer.running) {
                    remainingMs = Math.max(0, remainingMs - Math.max(0, Date.now() - startedAt));
                    timer.stop();
                }
            }
            Component.onCompleted: resetExpiry()

            Timer {
                id: timer
                onTriggered: notices.leave(group)
            }
        }
    }
}
