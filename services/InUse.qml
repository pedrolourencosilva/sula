pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io
import Quickshell.Services.Pipewire
import qs.state

// Which apps use the microphone, the camera or share the screen, for the bar (Pedro, 2026-12-22).
// Microphone and screen: the links of PipeWire, which sula already listens to for the volume, so they cost
// nothing more. Camera: most apps open it directly, so the kernel tells when one is opened or closed
// (inotifywait, asleep until then). Without inotify-tools only the cameras taken through PipeWire show.
// Not seen: what copies the screen without the portal (grim, wf-recorder, gpu-screen-recorder).
Singleton {
    id: inUse

    // [{ kind: "microphone" | "camera" | "screen", key, name, icon, entry, since }], one per app and kind
    property var uses: []
    // With no PipeWire and no camera watched there is nothing to tell: it is not offered in the bar.
    readonly property bool available: Pipewire.ready || opened.running
    function of(kind) { return uses.filter(use => use.kind === kind); }

    // --- PipeWire ---

    readonly property var links: Pipewire.linkGroups.values.filter(link => {
        if (!link.source || !link.target) return false;
        if (link.source.type === PwNodeType.VideoSource) return true;
        // From a sink it is a recording of the sound that plays, and from a stream, that of an app
        return link.target.type === PwNodeType.AudioInStream
            && link.source.type !== PwNodeType.AudioSink && link.source.type !== PwNodeType.AudioOutStream;
    })
    // The state of a link and the properties of a node come only while tracked.
    PwObjectTracker {
        objects: inUse.links.reduce((all, link) => all.concat([link, link.source, link.target]), [])
    }

    // Some (WebRTC in browsers) leave their name out of the stream: PipeWire is asked, once, who they are.
    property var clients: ({})   // by id: { flatpak, program }
    readonly property string unknown: {
        for (const link of links) {
            const props = link.target.properties;
            const id = props["client.id"];
            if (link.target.ready && id && !props["application.process.binary"] && !(id in clients)) return id;
        }
        return "";
    }
    onUnknownChanged: ask()
    onLinksChanged: {   // the numbers are used again for other programs
        const now = {};
        for (const link of links) {
            const id = link.target.properties["client.id"];
            if (id in clients) now[id] = clients[id];
        }
        if (Object.keys(now).length !== Object.keys(clients).length) clients = now;
    }
    function ask() {
        if (unknown === "" || who.running) return;
        who.client = unknown;
        who.running = true;
    }
    Process {
        id: who
        property string client: ""
        command: ["timeout", "2s", "pw-dump", "-N", client]
        stdout: StdioCollector { id: answer }
        onExited: {
            let props = {};
            try { props = JSON.parse(answer.text).find(object => object.id === Number(client)).info.props ?? {}; } catch (_) {}   // gone already, or no pw-dump
            inUse.clients = Object.assign({}, inUse.clients, { [client]: {
                flatpak: props["pipewire.access.portal.app_id"] ?? "", program: props["application.process.binary"] ?? "",
                name: props["application.name"] ?? ""
            } });
            Qt.callLater(inUse.ask);
        }
    }

    // --- cameras opened directly ---

    property var holders: []   // [{ flatpak, program }]

    // Only the cameras are watched, not all of /dev, which is busy: every program opens something there.
    readonly property string alone: "command -v inotifywait >/dev/null || exit 0; w=; command -v setpriv >/dev/null && w='setpriv --pdeathsig TERM'; "
    Process {
        id: opened
        running: true
        command: ["sh", "-c", inUse.alone + "for d in /dev/video[0-9]*; do [ -e \"$d\" ] || exit 0; done; "
            + "exec $w inotifywait -mq -e open -e close /dev/video[0-9]*"]
        property bool anew: false
        onStarted: scan.restart()   // one may be open already
        onExited: if (anew) { anew = false; Qt.callLater(() => opened.running = true); }
        stdout: SplitParser { onRead: scan.start() }
    }
    Process {   // a camera plugged in or out; nothing else is made there often
        running: true
        command: ["sh", "-c", inUse.alone + "exec $w inotifywait -mq -e create -e delete --include '/video[0-9]+$' /dev"]
        stdout: SplitParser { onRead: again.restart() }
    }
    Timer {
        id: again
        interval: 1000   // several devices come for each camera
        onTriggered: {   // the old watch ends first
            opened.anew = opened.running;
            opened.running = !opened.running;
        }
    }
    // A program that lists the cameras opens each for an instant: who still has one a moment later uses it.
    Timer { id: scan; interval: 400; onTriggered: { if (reader.running) start(); else reader.running = true; } }
    Process {
        id: reader
        command: [Quickshell.shellPath("scripts/camera-users")]
        stdout: StdioCollector { id: list }
        onExited: inUse.holders = list.text.split("\n").filter(line => line !== "").map(line => {
            const [flatpak, program] = line.split("\t");
            return { flatpak, program, name: "" };
        })
    }

    // --- who they are ---

    function use(kind, app) {
        const program = AppNames.program(app.program);
        const entry = (app.flatpak ? AppNames.entryOf(app.flatpak) : null) ?? AppNames.byProgram[program]
            ?? (program && !/^(electron\d*|python[\d.]*|node|java|wine.*)$/.test(program) ? AppNames.entryOf(program) : null)   // what runs an app says nothing of it
            ?? AppNames.entryOf(app.name);
        const name = entry ? AppNames.of(entry.id) : AppNames.of("", app.name || program) || "Unknown app";
        return { kind, key: kind + ":" + (entry?.id ?? name), name, icon: entry ? Launch.iconOf(entry.icon) : "", entry };
    }
    readonly property var found: {
        const all = holders.map(app => use("camera", app));
        for (const link of links) {
            if (link.state !== PwLinkState.Active || !link.source.ready || !link.target.ready) continue;   // paused: not listening
            const props = link.target.properties;
            if (props["stream.monitor"] === "true") continue;   // a level meter, as pavucontrol's
            const kind = link.source.type !== PwNodeType.VideoSource ? "microphone"
                : /^xdph-streaming-/.test(link.source.properties["media.name"] ?? "") ? "screen" : "camera";
            const client = clients[props["client.id"]];
            if (!client && props["client.id"] && !props["application.process.binary"]) continue;   // being asked
            all.push(use(kind, {
                flatpak: props["pipewire.access.portal.app_id"] || client?.flatpak || "",
                program: props["application.process.binary"] || client?.program || "",
                name: props["application.name"] || client?.name || link.target.name
            }));
        }
        const order = ["microphone", "camera", "screen"];   // as in the bar
        return all.filter((one, i) => all.findIndex(other => other.key === one.key) === i)
            .sort((a, b) => order.indexOf(a.kind) - order.indexOf(b.kind));
    }
    onFoundChanged: {
        if (found.length === uses.length && found.every((one, i) => one.key === uses[i].key && one.icon === uses[i].icon)) return;
        uses = found.map(one => Object.assign(one, { since: uses.find(old => old.key === one.key)?.since ?? Date.now() }));
    }
}
