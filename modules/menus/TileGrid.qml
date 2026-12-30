import QtQuick
import qs.common
import qs.pieces

// Tiles of several sizes in columns of the same width. Each says its place in cells (`Tile.cell`).
Item {
    id: grid
    property int columns: 4
    property int rows: 1
    property int gap: 6
    property HangGlass pane: null   // the glass of the menu, for the tiles that are off
    property point origin           // where this is on the screen
    property rect sheet             // what has one light, on the screen (TileGlass)
    property int cellHeight: Theme.controlTileHeight
    function place(cell) {
        const wide = (width + gap) / columns, high = cellHeight + gap, x = Math.round(cell.x * wide);
        return Qt.rect(x, cell.y * high, Math.round((cell.x + cell.width) * wide) - gap - x, cell.height * high - gap);
    }
    implicitHeight: rows * (cellHeight + gap) - gap
}
