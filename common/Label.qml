import QtQuick

// Text in the shell's font.
Text {
    color: Theme.text
    textFormat: Text.PlainText
    renderType: Text.CurveRendering
    verticalAlignment: Text.AlignVCenter
    font.family: Theme.fontFamily
    font.pixelSize: Theme.fontSize
    font.weight: Theme.normalWeight
    font.features: { "tnum": 1 }   // tabular figures, so nothing jumps around
    // Some fonts are drawn differently for small and large text (SF Pro, Inter), and Qt does not ask for the one of the size
    // by itself: SF Pro came in its cut for titles, too tight at 13. Another size than the usual asks once it is made, and
    // follows from there: a binding would depend on what it changes, and to listen in every text costs.
    font.variableAxes: TextLine.usual
    Component.onCompleted: if (font.pixelSize !== Theme.fontSize) { pickCut(); fontChanged.connect(pickCut); }
    function pickCut() {
        const cut = TextLine.cut(font.pixelSize);
        if (font.variableAxes.opsz !== cut.opsz) font.variableAxes = cut;
    }
}
