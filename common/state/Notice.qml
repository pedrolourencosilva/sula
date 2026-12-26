import QtQuick
import Quickshell
import Quickshell.Wayland
import Quickshell.Services.Notifications
import qs.services

// One notification. It keeps a copy of what it says: the glass still draws it for a moment
// after the app takes it back.
Scope {
    id: notice
    property var source: null   // null once it is gone
    readonly property date time: new Date()

    property var sender: null  // the identity of the original notification, including on replacement
    readonly property string key: sender?.id ?? ""
    property string app: ""
    property string title: ""
    property string body: ""
    property string icon: ""    // of the app
    // Who sent it, where there is no icon to say so
    readonly property string sentBy: icon === "" && !own && title !== app ? app : ""
    property bool own: false    // sent by Sula itself: its mark, not an icon from the theme
    property string image: ""   // what it shows: a face, a picture
    property bool critical: false
    property bool passing: false   // not worth keeping
    property var actions: []

    signal changed()   // the app said something else in its place
    signal closed()

    Component.onCompleted: read()
    onSourceChanged: read()

    function read() {
        if (!source) return;
        const hintedId = source.desktopEntry.trim().replace(/\.desktop$/i, "");
        const name = source.appName.trim();
        const entry = (hintedId ? DesktopEntries.byId(hintedId) ?? DesktopEntries.heuristicLookup(hintedId) : null)
            ?? (name ? DesktopEntries.heuristicLookup(name) : null)
            ?? entryForName(hintedId, name);
        app = entry?.name ?? (source.appName || "Unknown app");
        own = hintedId.toLowerCase() === AppNames.own.toLowerCase();
        if (!sender) {
            const desktopId = (entry?.id ?? hintedId).toLowerCase().replace(/[\x00-\x1f\x7f]/g, "").trim();
            const appName = name.toLowerCase().replace(/[\x00-\x1f\x7f]/g, "").trim();
            const id = desktopId ? "desktop:" + desktopId : appName ? "name:" + appName : "unknown";
            sender = { id, name: entry?.name || (appName ? name : "Unknown app"), entry: entry?.id ?? "" };
        }
        title = plain(source.summary) || app;
        body = plain(source.body);
        critical = source.urgency === NotificationUrgency.Critical;
        passing = source.transient;
        actions = source.actions.filter(a => a.identifier !== "default" && a.text !== "");

        // Apps mix the two up: a file is a picture, a name is an icon.
        const given = [source.image, source.appIcon].map(s => s.replace("image://icon/", "")).filter(s => s !== "");
        const bare = s => s.replace(/^file:\/\//, "");
        const isIcon = s => entry?.icon && bare(s) === bare(entry.icon);   // some desktop entries give theirs as a file
        const isPicture = s => s.startsWith("/") || s.startsWith("file:") || s.startsWith("image://qsimage");
        image = given.find(s => isPicture(s) && !isIcon(s)) ?? "";
        if (image.startsWith("/")) image = "file://" + image.split("/").map(encodeURIComponent).join("/");
        const named = given.filter(s => !isPicture(s));
        icon = [entry?.icon ?? "", ...named].filter(s => s !== "").map(s => Quickshell.iconPath(s, true)).find(s => s !== "") ?? "";
    }

    function entryForName(hintedId, name) {
        const id = hintedId.toLowerCase();
        const alias = name.toLowerCase();
        if (!id && !alias) return null;
        const entries = DesktopEntries.applications.values;
        const exact = id ? entries.find(entry => entry.id.toLowerCase() === id) : null;
        if (exact || !alias) return exact;
        const matches = entries.filter(entry => entry.name.toLowerCase() === alias
            || entry.startupClass.toLowerCase() === alias);
        return matches.length === 1 ? matches[0] : null;
    }

    // Apps send a bit of HTML, whether or not they are told it is welcome.
    function plain(text) {
        return text.replace(/<br\s*\/?>/gi, "\n")
            .replace(/<\/?(b|i|u|a|p|img|span|strong|em)(\s[^>]*)?\/?>/gi, "")
            .replace(/&lt;/g, "<").replace(/&gt;/g, ">").replace(/&quot;/g, "\"").replace(/&(apos|#39);/g, "'").replace(/&amp;/g, "&")
            .trim();
    }

    // What a click does: what the app asked for, and its window comes to the front.
    function open() {
        const entry = DesktopEntries.heuristicLookup(source?.desktopEntry || app);
        const ids = [source?.desktopEntry, entry?.id, entry?.startupClass, app, key].filter(s => s).map(s => s.toLowerCase());
        const windows = ToplevelManager.toplevels.values.filter(t => ids.includes(t.appId.toLowerCase()));
        source?.actions.find(a => a.identifier === "default")?.invoke();
        if (!windows.some(t => t.activated)) windows[0]?.activate();
        dismiss();
    }
    function run(action) { action.invoke(); }
    function dismiss() { source?.dismiss(); }
    function expire() { source?.expire(); }

    Connections {
        target: notice.source
        function onSummaryChanged() { Qt.callLater(notice.update); }
        function onBodyChanged() { Qt.callLater(notice.update); }
        function onImageChanged() { Qt.callLater(notice.update); }
        function onAppIconChanged() { Qt.callLater(notice.update); }
        function onActionsChanged() { Qt.callLater(notice.update); }
        function onUrgencyChanged() { Qt.callLater(notice.update); }
        function onTransientChanged() { Qt.callLater(notice.update); }
        function onClosed() { notice.source = null; notice.closed(); }
    }
    Connections {   // the list of apps loads on first use
        target: DesktopEntries
        function onApplicationsChanged() { notice.read(); }
    }
    function update() {
        if (!source) return;
        read();
        changed();
    }
}
