import QtQuick
import qs.common

// Lines of a section that are there only while another line allows them: they grow in and out with the spring,
// as what unfolds under a line, and take no room while they are out.
Item {
    id: appear
    property bool shown: false
    default property alias lines: inside.data

    width: parent?.width ?? 0
    height: inside.height * Math.max(0, spread.value)
    visible: height > 0.5
    clip: true
    Spring { id: spread; target: appear.shown ? 1 : 0 }
    Column {
        id: inside
        width: parent.width
    }
}
