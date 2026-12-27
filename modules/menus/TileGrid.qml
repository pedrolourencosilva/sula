import QtQuick
import qs.common

// Tiles of several sizes in columns of the same width. Each says its place in cells (`Tile.cell`).
Item {
    id: grid
    property int columns: 4
    property int rows: 1
    readonly property int gap: 8
    function place(cell) {
        const wide = (width + gap) / columns, high = Theme.controlTileHeight + gap, x = Math.round(cell.x * wide);
        return Qt.rect(x, cell.y * high, Math.round((cell.x + cell.width) * wide) - gap - x, cell.height * high - gap);
    }
    implicitHeight: rows * (Theme.controlTileHeight + gap) - gap
}
