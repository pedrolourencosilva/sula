pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The logo of the distribution, as installed in this computer: "" when it has none. Looked for once, when first asked for.
Singleton {
    id: distro
    property string logo: ""

    Component { id: file; FileView { blockLoading: true; printErrors: false } }
    function read(path) {
        const one = file.createObject(distro, { path: path }), text = one.text();
        one.destroy();
        return text;
    }
    // Some leave it loose in the folder of the icon themes, where Qt does not look
    function loose(name) {
        for (const folder of (Quickshell.env("XDG_DATA_DIRS") || "/usr/local/share:/usr/share").split(":"))
            for (const kind of ["svg", "png"]) {
                const path = folder + "/icons/" + name + "." + kind;
                if (read(path) !== "") return "file://" + path;
            }
        return "";
    }
    Component.onCompleted: {
        const release = read("/etc/os-release") || read("/usr/lib/os-release");
        const field = key => release.match(new RegExp("^" + key + "=[\"']?([^\"'\\n]*)", "m"))?.[1] ?? "";
        const id = field("ID"), named = field("LOGO");
        for (const name of [named, id && "distributor-logo-" + id, id && id + "-logo", "distributor-logo"]) {
            if (!name) continue;
            logo = Quickshell.iconPath(name, true) || loose(name);
            if (logo !== "") return;
        }
    }
}
