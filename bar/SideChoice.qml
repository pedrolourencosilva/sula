import QtQuick
import qs.common

// On which side of the screen: four small ones, with the bar or the dock in its place.
PictureChoice {
    id: choice
    required property string shows   // "bar" or "dock"
    pictureHeight: Theme.settingsChoice
    options: [
        { value: "top", name: "Top", art: top },
        { value: "bottom", name: "Bottom", art: bottom },
        { value: "left", name: "Left", art: left },
        { value: "right", name: "Right", art: right }
    ]
    Component { id: top; ScreenSketch { shows: choice.shows; side: "top" } }
    Component { id: bottom; ScreenSketch { shows: choice.shows; side: "bottom" } }
    Component { id: left; ScreenSketch { shows: choice.shows; side: "left" } }
    Component { id: right; ScreenSketch { shows: choice.shows; side: "right" } }
}
