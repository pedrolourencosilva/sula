import QtQuick
import qs.common

PictureChoice {
    id: choice
    required property bool switcher
    options: [
        { value: "none", name: "Only icons", art: bare },
        { value: "shelf", name: "Matte shelf", art: shelf },
        { value: "glass", name: "Glass", art: glass }
    ]
    Component { id: bare; AppPreview { switcher: choice.switcher } }
    Component { id: shelf; AppPreview { switcher: choice.switcher; style: "shelf" } }
    Component { id: glass; AppPreview { switcher: choice.switcher; style: "glass" } }

    component Apps: Row {   // as icons of apps
        required property var widths
        property bool seated: false
        id: apps
        anchors.centerIn: parent
        spacing: 5
        Repeater {
            model: parent.widths
            Rectangle {
                required property int modelData
                anchors.verticalCenter: apps.seated ? undefined : parent.verticalCenter
                anchors.bottom: apps.seated ? parent.bottom : undefined
                width: modelData
                height: modelData
                radius: modelData * 0.28
                color: Theme.text
            }
        }
    }
    component AppPreview: Item {
        id: preview
        required property bool switcher
        property string style: "none"
        Item {
            anchors.centerIn: parent
            anchors.verticalCenterOffset: 4
            width: preview.switcher ? 88 : 81
            height: preview.switcher ? 37 : 25
            Rectangle {
                radius: height * Theme.dockRadius / Theme.dockHeight
                border { width: 1; color: Theme.outline }
                visible: preview.style === "glass"
                width: parent.width
                height: parent.height
                color: BarTone.appGlass
            }
            AppShelf {
                visible: preview.style === "shelf"
                anchors.bottom: parent.bottom
                width: parent.width
                height: parent.height * Theme.shelfHeight / Theme.dockHeight
            }
            Apps {
                seated: preview.style === "shelf"
                widths: preview.switcher ? [16, 25, 16] : [13, 13, 13, 13]
            }
        }
    }
}
