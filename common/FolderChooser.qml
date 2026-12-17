pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// Asks for a folder with the system's file chooser (scripts/choose-folder). Kept here, not in the page:
// the settings may close while the chooser is out. One at a time.
Singleton {
    id: chooser

    readonly property bool busy: worker.running
    property var then: null

    function choose(title, current, done) {
        if (busy) return;
        then = done;
        worker.command = [Quickshell.shellPath("scripts/choose-folder"), title, current];
        worker.running = true;
    }

    Process {
        id: worker
        stdout: StdioCollector {
            onStreamFinished: {
                const path = text.replace(/\n$/, "");
                if (path !== "" && chooser.then) chooser.then(path);
            }
        }
    }
}
