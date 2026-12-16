import QtQuick

// Text in the shell's font.
Text {
    color: Ink.of(this).text
    textFormat: Text.PlainText
    renderType: Text.CurveRendering
    verticalAlignment: Text.AlignVCenter
    font.family: Theme.fontFamily
    font.pixelSize: Theme.fontSize
    font.weight: Theme.normalWeight
    font.features: { "tnum": 1 }   // tabular figures, so nothing jumps around
}
