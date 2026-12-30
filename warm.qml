import QtQuick
import Quickshell
import Quickshell.Wayland

// The shaders that blend two materials (hangturn, liquidturn) are used only while the Material changes, so the graphics driver
// compiled them at that click, which stopped for half a second (measured) on a new install and after each update that changes
// them. The shell starts this some seconds after itself: it draws them once, in one pixel nobody sees, and ends. The driver keeps
// them on the disk, where the shell finds them. A process of its own: compiled in the shell, they stopped all of it (measured).
// They get no values (Qt warns, only in the log of this): the compiled shader is the same.
ShellRoot {
    PanelWindow {
        implicitWidth: 1
        implicitHeight: 1
        anchors { top: true; left: true }
        exclusionMode: ExclusionMode.Ignore
        color: "transparent"
        mask: Region {}
        WlrLayershell.layer: WlrLayer.Background
        WlrLayershell.namespace: "sula-warm"
        Item {
            id: drawn
            anchors.fill: parent
            opacity: 0.0015   // at 0 nothing is drawn
            Repeater {
                model: ["hangturn", "liquidturn"]
                ShaderEffect { required property string modelData; anchors.fill: parent; fragmentShader: Qt.resolvedUrl("common/" + modelData + ".frag.qsb") }
            }
            Connections { target: drawn.Window.window; function onFrameSwapped() { end.start(); } }
        }
    }
    // The driver writes to the disk a little later. Killed: Quickshell 0.3.2 crashes on its way out (scripts/restart).
    Timer { id: end; interval: 500; onTriggered: Quickshell.execDetached(["kill", "-KILL", Quickshell.processId]) }
    Timer { running: true; interval: 15000; onTriggered: end.start() }   // no screen: it does not stay
}
