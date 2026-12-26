import QtQuick
import QtMultimedia

// The sounds of writing in the password field, as in sula (Cove.typed): never the same one twice
// in a row, lower when deleting, and a held key is thinned out.
Item {
    property int last: 0
    property real at: 0
    function play(deleted) {
        const now = Date.now();
        if (now - at < 60) return;
        at = now;
        last = (last + 1 + Math.floor(Math.random() * 2)) % 3;
        (deleted ? erase : keys.itemAt(last).sound).play();
    }
    Repeater {
        id: keys
        model: 3
        Item {
            required property int index
            readonly property SoundEffect sound: SoundEffect { source: Qt.resolvedUrl("key-" + (index + 1) + ".wav"); volume: 0.6 }
        }
    }
    SoundEffect { id: erase; source: Qt.resolvedUrl("key-delete.wav"); volume: 0.6 }
}
