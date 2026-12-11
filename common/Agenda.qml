pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import "ics.js" as Ics

// Events from the calendars listed in ~/.config/kyma/calendars: one iCal address per
// line. The addresses are secret, so they stay out of the repo and are never logged.
Singleton {
    id: agenda

    property var addresses: []
    readonly property bool configured: addresses.length > 0
    property var calendars: ({})   // { address: events }
    readonly property var events: [].concat(...Object.values(calendars))
    property bool loading: false
    property bool failed: false    // at least one calendar did not load
    property double loadedAt: 0

    function between(from, to) { return Ics.between(events, from, to); }

    // Called when the menu opens and when the addresses are read; asks again only after 15 minutes.
    function refresh() {
        if (!configured || loading || Date.now() - loadedAt < 15 * 60000) return;
        loading = true;
        failed = false;
        let left = addresses.length;
        for (const address of addresses) {
            const xhr = new XMLHttpRequest();
            xhr.onreadystatechange = () => {
                if (xhr.readyState !== XMLHttpRequest.DONE) return;
                if (xhr.status === 200 && xhr.responseText.includes("BEGIN:VCALENDAR"))
                    agenda.calendars = Object.assign({}, agenda.calendars, { [address]: Ics.parse(xhr.responseText) });
                else agenda.failed = true;
                if (--left > 0) return;
                agenda.loading = false;
                if (!agenda.failed) agenda.loadedAt = Date.now();
            };
            xhr.open("GET", address);
            xhr.send();
        }
    }

    FileView {
        path: Quickshell.env("HOME") + "/.config/kyma/calendars"
        printErrors: false   // having no calendars is fine
        watchChanges: true
        onFileChanged: reload()
        onLoaded: {
            agenda.calendars = {};
            agenda.loadedAt = 0;
            agenda.addresses = text().split("\n").map(l => l.trim().replace(/^webcals?:/, "https:"))
                .filter(l => /^https?:\/\//.test(l));
            agenda.refresh();
        }
    }
}
