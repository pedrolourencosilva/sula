import QtQuick
import Quickshell
import Quickshell.Io
import "search.js" as Find

// The files with a name, for the launcher: looked for with fd, or find without it, once the writing pauses.
Scope {
    id: files
    property string wanted: ""
    signal found(string text, var list)   // `list`: { name, path } each, the best first

    function ask(text) {
        wanted = text;
        pause.restart();
    }
    function hold() { pause.stop(); }   // nothing new is looked for; what is running goes on
    function stop() {
        pause.stop();
        finder.running = false;
    }

    Timer {
        id: pause
        interval: 120
        onTriggered: {
            finder.running = false;
            finder.text = files.wanted;
            finder.command = ["sh", "-c", `
                fd=$(command -v fd || command -v fdfind)
                if [ -n "$fd" ]; then exec "$fd" -a -i -F --color never --max-results 200 -- "$1" "$HOME"
                else find "$HOME" -not -path '*/.*' -iname "*$1*" 2>/dev/null | head -n 200
                fi
            `, "sh", files.wanted];
            finder.running = true;
        }
    }
    Process {
        id: finder
        property string text: ""
        stdout: StdioCollector {
            onStreamFinished: files.found(finder.text, Find.sortFiles(text.split("\n").filter(p => p), finder.text))
        }
    }
}
