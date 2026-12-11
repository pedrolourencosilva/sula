pragma Singleton
import Quickshell
import Quickshell.Io

// The logo of the Linux distribution, as an icon file. Empty if there is none.
Singleton {
    id: distro

    property string id: ""
    property string logo: ""

    FileView {
        path: "/etc/os-release"
        blockLoading: true   // a small file, and the logo is there from the first moment
        printErrors: false
        onLoaded: {
            const t = text();
            const value = key => t.match(new RegExp("^" + key + "=[\"']?([^\"'\\n]*)", "m"))?.[1] ?? "";
            distro.id = value("ID");
            for (const name of [value("LOGO"), "distributor-logo-" + distro.id, "distributor-logo"]) {
                const path = name ? Quickshell.iconPath(name, true) : "";
                if (path) { distro.logo = path; break; }
            }
        }
    }
}
