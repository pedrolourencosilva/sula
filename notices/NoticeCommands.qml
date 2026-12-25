import QtQuick
import qs.common
import qs.menus
import qs.state

// The right click menu of a notification, in the history and as it arrives: as everywhere, the right button opens a menu
// (Pedro, 2026-12-24). The middle button, a drag and the cross still put it away at once.
ContextMenu {
    id: menu
    property var notice: null
    property string app: ""        // its key in Notices
    property bool silenced: false
    property var clear: null       // what "Clear" does

    symbols: ({ "Clear": Icons.close, "Mute this app": Icons.bellOff, "Unmute this app": Icons.bell })
    commands: ["Clear", silenced ? "Unmute this app" : "Mute this app"]
    onChosen: command => {
        if (command === "Clear") clear?.();
        else Notices.setAppSilenced(app, !silenced);
    }
    onOpenChanged: if (!open) clear = null

    function offer(about, x, y, job) {
        next(() => {
            if (!about) return;   // gone meanwhile
            notice = about;
            app = notice.key;
            silenced = Notices.silencedAppIds.has(app);
            title = notice.app;
            appIcon = notice.own ? "" : notice.icon;
            symbol = notice.own ? Icons.sula : Icons.bell;
            clear = job;
            show(x, y);
        });
    }
}
