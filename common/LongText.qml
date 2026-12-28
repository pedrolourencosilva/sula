import QtQuick

// A text that may be long, in a view that shows a little of it. Qt draws all the letters of a Text at once, in sight or not,
// and 10,000 of them stop the motion for 0.3 s. In short pieces, only the ones near the view are drawn.
Column {
    id: long
    property string text: ""
    property color color: Theme.text
    property Flickable viewport
    readonly property int most: 300   // letters in a piece

    readonly property var pieces: {
        if (width <= 0 || text === "") return [];
        const found = [];
        let piece = null;
        for (const paragraph of text.split("\n"))
            for (const part of paragraph.length > most ? cut(paragraph) : [paragraph]) {
                if (piece !== null && piece.length + part.length < most) piece += "\n" + part;
                else { if (piece !== null) found.push(piece); piece = part; }
            }
        found.push(piece);
        return found;
    }
    // A long paragraph, cut where its lines end: anywhere else the cut would show
    function cut(paragraph) {
        const lines = [];
        let from = 0, fits = 60;
        while (from < paragraph.length) {
            const wide = n => metrics.advanceWidth(paragraph.substr(from, n)) > width - 1;
            while (fits > 1 && wide(fits)) fits -= Math.max(1, fits >> 4);
            while (from + fits < paragraph.length && !wide(fits + 1)) fits++;
            let end = from + fits;
            if (end < paragraph.length && paragraph[end] !== " ") {
                const space = paragraph.lastIndexOf(" ", end);
                if (space > from) end = space;
                else if (/[\uDC00-\uDFFF]/.test(paragraph[end]) && end - 1 > from) end--;   // not inside an emoji
            }
            lines.push(paragraph.slice(from, end));
            from = paragraph[end] === " " ? end + 1 : end;
        }
        const parts = [];
        for (let i = 0; i < lines.length; i += 4) parts.push(lines.slice(i, i + 4).join("\n"));
        return parts;
    }
    FontMetrics { id: metrics; font.family: Theme.fontFamily; font.pixelSize: Theme.fontSize; font.weight: Theme.normalWeight; font.variableAxes: TextLine.usual; font.features: ({ "tnum": 1 }) }   // as Label

    Repeater {
        model: long.pieces
        Item {
            id: piece
            required property string modelData
            readonly property real ahead: 100
            width: long.width
            height: words.implicitHeight
            Label {
                id: words
                width: parent.width
                visible: piece.y + piece.height > long.viewport.contentY - piece.ahead && piece.y < long.viewport.contentY + long.viewport.height + piece.ahead
                wrapMode: Text.Wrap
                verticalAlignment: Text.AlignTop
                color: long.color
                text: piece.modelData
            }
        }
    }
}
