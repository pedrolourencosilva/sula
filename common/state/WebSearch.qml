pragma ComponentBehavior: Bound
import QtQuick
import Quickshell
import Quickshell.Io

// The web, from the launcher: searched in the browser that opens links, with its own search engine where it can be told what
// to search; else with DuckDuckGo.
Scope {
    id: web

    readonly property var gecko: /^(zen|app\.zen_browser\.zen|firefox(-esr|-nightly|-developer-edition)?|org\.mozilla\.firefox|librewolf|io\.gitlab\.librewolf-community)$/
    readonly property var chromium: /^(chromium(-browser)?|org\.chromium\.chromium|google-chrome(-stable|-beta|-unstable)?|com\.google\.chrome|brave(-browser|-origin)?|com\.brave\.browser|vivaldi(-stable|-snapshot)?|com\.vivaldi\.vivaldi)$/

    function search(text) { browserLookup.createObject(web, { query: text }); }
    function searchIn(id, text) {
        const browser = id ? DesktopEntries.byId(id) : null;
        if (browser?.command.length) {
            const name = id.toLowerCase();
            if (gecko.test(name)) {
                // Gecko treats a leading dash as an option, even after --search.
                Launch.run([...browser.command, "--search", text.startsWith("-") ? " " + text : text], browser.workingDirectory);
                return;
            }
            if (chromium.test(name)) {
                Launch.run([...browser.command, "? " + text], browser.workingDirectory);
                return;
            }
        }
        Launch.run(["xdg-open", "https://duckduckgo.com/?q=" + encodeURIComponent(text)], "");
    }

    Component {
        id: browserLookup

        Process {
            id: lookup
            required property string query
            command: ["xdg-settings", "get", "default-web-browser"]
            running: true
            stdout: StdioCollector { id: browserId }
            onExited: code => {
                web.searchIn(code === 0 ? browserId.text.trim().replace(/\.desktop$/, "") : "", lookup.query);
                lookup.destroy();
            }
        }
    }
}
