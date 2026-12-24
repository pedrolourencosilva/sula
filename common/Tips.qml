pragma Singleton
import QtQuick
import Quickshell

// Between the labels under the pointer (Tip): only the first one waits. While one is out, or has just gone, the next comes at once.
Singleton {
    property var shown: null   // the Tip that is out
    property real gone: 0      // when the last one went, in ms
    readonly property int memory: 400   // the pointer on its way to the next item, in ms
    function warm() { return shown !== null || Date.now() - gone < memory; }
    function came(tip) { shown = tip; }
    function went(tip) { if (shown === tip) { shown = null; gone = Date.now(); } }
    function forget() { shown = null; gone = 0; }   // something was pressed
}
