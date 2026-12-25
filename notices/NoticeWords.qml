import QtQuick
import qs.common

// The second line of a notification, after a name: who sent it, when its app has no icon, or the title of the last one of a
// group. A long name is cut first, so that there is always room for what was said (Pedro, 2026-12-25).
Label {
    id: words
    property string lead: ""
    property string joint: " · "
    property string said: ""
    property real room: width   // the width of the line, from outside where a layout would go round in circles

    TextMetrics {
        id: name
        font: words.font
        text: words.lead
        elide: Text.ElideRight
        elideWidth: Math.max(1, Math.round(words.room * 0.4))
    }
    readonly property string cut: name.elidedText
    text: lead === "" ? said : said === "" ? lead : cut + joint + said
    elide: Text.ElideRight
}
