pragma Singleton
import QtQuick
import Quickshell

// How far a line of text is from the middle of the symbols beside it. Qt places a symbol of an odd size half a pixel
// high in an even line, and the middle of the figures depends on the font: worked out for whichever one is chosen.
Singleton {
    id: root

    // To take from the y of a text as high as the line (`height`), so that its figures share the middle of the symbols
    function lift(height: real): real {
        const symbol = Math.floor((height - Theme.iconSize) / 2) + Theme.iconSize / 2;
        const baseline = (height - Math.ceil(line.height)) / 2 + line.ascent;
        return baseline - figures * Theme.fontSize / 2 - symbol;
    }

    readonly property real figures: large.tightBoundingRect.height / large.font.pixelSize   // their height, per pixel of size
    FontMetrics { id: line; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSize; font.weight: Theme.normalWeight }
    TextMetrics { id: large; font.family: Theme.fontFamily; font.pixelSize: 500; font.weight: Theme.normalWeight; text: "1" }   // large: it comes in whole pixels
}
