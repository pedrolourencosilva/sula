import Quickshell
import qs.bar
import Quickshell.Io
import qs.common

// Start with: qs -c kyma
ShellRoot {
    // The screens with a bar, one name per line. Without the file, all of them.
    FileView {
        id: chosen
        path: Quickshell.env("HOME") + "/.config/kyma/screens"
        blockLoading: true
        printErrors: false
    }
    readonly property var names: chosen.text().split("\n").map(name => name.trim()).filter(name => name)

    Variants {
        model: Quickshell.screens.filter(screen => names.length === 0 || names.includes(screen.name))
        Bar {}
    }
}
