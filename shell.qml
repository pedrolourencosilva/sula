import Quickshell
import qs.bar
import qs.common

// Start with: qs -c kyma
ShellRoot {
    Variants {
        model: Quickshell.screens.filter(screen => Theme.screenNames.includes(screen.name))
        Bar {}
    }
}
