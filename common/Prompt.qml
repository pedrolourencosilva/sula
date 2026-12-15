pragma Singleton
import QtQuick
import Quickshell
import Quickshell.Io

// The password prompt of polkit is a process of its own (polkit.qml). It says here when its glass
// hangs from the bar and how tall it is, so that the bar bends its line around it with the same spring.
Singleton {
    id: prompt
    property string screenName: ""
    property real height: 0
    property bool open: false
    readonly property real reveal: spring.value

    Spring { id: spring; target: prompt.open ? 1 : 0 }

    IpcHandler {
        target: "prompt"
        function opened(screen: string, height: real): void {
            prompt.screenName = screen;
            prompt.height = height;
            prompt.open = true;
        }
        function refused(): void { Cove.play("refused"); }
        function accepted(): void { Cove.play("accepted"); }
        function typed(deleted: bool): void { Cove.typed(deleted); }
        function closed(): void { prompt.open = false; }
    }
}
