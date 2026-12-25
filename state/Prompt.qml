pragma Singleton
import Quickshell
import Quickshell.Io
import qs.services

// The password prompt of polkit is a process of its own (polkit.qml). It says here what happens in it, for the sounds.
Singleton {
    IpcHandler {
        target: "prompt"
        function refused(): void { Cove.play("refused"); }
        function accepted(): void { Cove.play("accepted"); }
        function typed(deleted: bool): void { Cove.typed(deleted); }
    }
}
