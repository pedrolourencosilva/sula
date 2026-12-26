pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Io
import qs.common.options

// How Hyprland changes workspace: whether the windows slide up and down, across the bar, and for how long. Asked once, and
// again when its config changes, only with a floating bar: the others have glass behind the text.
Singleton {
    id: slide
    readonly property bool wanted: Options.floatingBar
    property bool vertical: false
    property bool sideways: false   // across an upright bar
    property int time: 0   // ms

    onWantedChanged: ask()
    Component.onCompleted: ask()
    function ask() { if (wanted) query.running = true; }
    Connections {
        target: slide.wanted ? Hyprland : null
        function onRawEvent(event) { if (event.name === "configreloaded") slide.ask(); }
    }
    Process {
        id: query
        command: ["sh", "-c", "hyprctl getoption animations:enabled -j | tr -d '\\n'; echo; hyprctl animations -j | tr -d '\\n'"]
        stdout: StdioCollector {
            onStreamFinished: {
                try {
                    const [option, all] = text.trim().split("\n").map(JSON.parse), rows = all[0];
                    const row = ["workspacesIn", "workspaces", "global"].map(name => rows.find(r => r.name === name && r.overridden)).find(r => r);
                    const moves = (option.bool ?? option.int ?? 1) != 0 && !!row?.enabled;
                    slide.vertical = moves && /vert/.test(row.style);
                    slide.sideways = moves && !/vert|^fade$/.test(row.style);   // Hyprland's own style is a slide
                    slide.time = Math.max(200, Math.min(2000, 100 * (row?.speed ?? 0)));   // with a spring, near enough: Hyprland does not say
                } catch (error) { slide.vertical = slide.sideways = false; }
            }
        }
    }
}
