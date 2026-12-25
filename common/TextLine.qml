pragma Singleton
import QtQuick
import Quickshell

// Where the middle of the figures and capitals is in a line of text. `Icon` draws its symbol there, so that a symbol
// and the text beside it share one middle in any row, with whichever font is chosen.
Singleton {
    // How far above the middle of its line, in pixels
    readonly property real rise: Math.ceil(line.height) / 2 - line.ascent + figures * Theme.fontSize / 2

    readonly property real figures: large.tightBoundingRect.height / large.font.pixelSize   // their height, per pixel of size
    FontMetrics { id: line; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSize; font.weight: Theme.normalWeight }
    TextMetrics { id: large; font.family: Theme.fontFamily; font.pixelSize: 500; font.weight: Theme.normalWeight; text: "1" }   // large: it comes in whole pixels
}
