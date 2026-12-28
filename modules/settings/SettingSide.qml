import QtQuick

// On which side of the screen, for the bar and for the dock. In words: the picture at the top of the page shows where it goes.
SettingPick {
    text: "Position"
    options: [{ value: "top", name: "Top" }, { value: "bottom", name: "Bottom" }, { value: "left", name: "Left" }, { value: "right", name: "Right" }]
}
