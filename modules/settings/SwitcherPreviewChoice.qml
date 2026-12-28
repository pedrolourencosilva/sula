import QtQuick
import qs.common

// What the window switcher shows of the chosen window.
PictureChoice {
    options: [
        { value: "none", name: "No preview", art: none },
        { value: "thumbnail", name: "Thumbnails", art: thumbnails },
        { value: "full", name: "Full size", art: full }
    ]
    Component { id: none; Sketch {} }
    Component { id: thumbnails; Sketch { shows: "thumbnail" } }
    Component { id: full; Sketch { shows: "full" } }

    component Sketch: Item {   // a small screen with the switcher in the middle, and the window in white
        id: sketch
        property string shows: "none"
        Rectangle {
            anchors.centerIn: parent
            width: 84; height: 50; radius: 6   // as ScreenSketch
            color: Theme.settingsTileColor
            Rectangle {
                visible: sketch.shows === "full"
                anchors { fill: parent; margins: 4 }
                radius: 4
                color: Theme.text
            }
            Rectangle {
                visible: sketch.shows === "thumbnail"
                anchors { horizontalCenter: parent.horizontalCenter; bottom: strip.top; bottomMargin: 3 }
                width: 28; height: 17; radius: 3
                color: Theme.text
            }
            Rectangle {
                id: strip
                anchors.centerIn: parent
                anchors.verticalCenterOffset: sketch.shows === "thumbnail" ? 10 : 0   // both in the middle
                width: 40; height: 13; radius: 4
                color: sketch.shows === "full" ? Qt.alpha(Theme.lightGlass ? Theme.paper : Theme.dark, 1) : Qt.alpha(Theme.text, 0.35)
                Row {
                    anchors.centerIn: parent
                    spacing: 4
                    Repeater {
                        model: 3
                        Rectangle { width: 7; height: 7; radius: 2; color: Theme.text }
                    }
                }
            }
        }
    }
}
