import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.common

PictureChoice {
    id: choice
    required property bool switcher
    options: [
        { value: "none", name: "Only icons", art: bare },
        { value: "shelf", name: "Glass shelf", art: shelf },
        { value: "glass", name: "Tall glass", art: glass }
    ]
    Component { id: bare; AppPreview { switcher: choice.switcher } }
    Component { id: shelf; AppPreview { switcher: choice.switcher; style: "shelf" } }
    Component { id: glass; AppPreview { switcher: choice.switcher; style: "glass" } }

    component AppPreview: ClippingRectangle {
        id: preview
        required property bool switcher
        property string style: "none"
        readonly property bool tall: style === "glass"
        readonly property bool shelf: style === "shelf"
        readonly property int cell: switcher ? Theme.switcherCell : Theme.dockSlot
        readonly property int gap: switcher ? Theme.switcherGap : 0
        readonly property int padding: switcher ? Theme.switcherPadding : Theme.dockPadding
        readonly property int iconSize: switcher ? Theme.switcherIcon : Theme.dockIcon
        readonly property var keys: Dock.keys.slice(0, 3)

        color: "transparent"
        topLeftRadius: Theme.settingsRadius
        topRightRadius: Theme.settingsRadius

        WallpaperPicture {
            id: wallpaper
            anchors.fill: parent
            scale: 1
        }

        Item {
            id: scene
            anchors.centerIn: parent
            width: 3 * preview.cell + 2 * (preview.padding + preview.gap)
            height: preview.switcher ? Theme.switcherCell + Theme.switcherPadding + Theme.switcherTitle : Theme.dockHeight
            scale: Math.min(preview.width / (width + 2 * preview.padding),
                            preview.height / (height + 2 * preview.padding))

            Loader {
                id: backdrop
                active: scene.scale > 0 && (preview.tall || preview.shelf)
                width: parent.width
                height: preview.shelf ? Theme.shelfHeight : parent.height
                y: preview.shelf && preview.switcher ? preview.padding + preview.cell - height : parent.height - height
                sourceComponent: Item {
                    ClippingRectangle {
                        anchors.fill: parent
                        color: "transparent"
                        radius: glass.radius

                        MultiEffect {
                            // Align with the unblurred wallpaper outside the glass.
                            x: (scene.width - preview.width / scene.scale) / 2
                            y: (scene.height - preview.height / scene.scale) / 2 - backdrop.y
                            width: preview.width / scene.scale
                            height: preview.height / scene.scale
                            source: wallpaper
                            visible: BarTone.blurred && BarTone.through > 0
                            autoPaddingEnabled: false
                            blurEnabled: visible
                            blur: 1
                        }
                    }
                    AppGlass {
                        id: glass
                        anchors.fill: parent
                        radius: preview.shelf ? Theme.shelfRadius : preview.switcher ? Theme.menuRadius : Theme.dockRadius
                    }
                }
            }

            Rectangle {
                visible: preview.switcher && preview.tall
                anchors.horizontalCenter: parent.horizontalCenter
                y: preview.padding
                width: preview.cell
                height: width
                radius: Theme.tileRadius + 4
                color: Theme.highlight
            }

            Repeater {
                model: 3
                Item {
                    required property int index
                    readonly property real zoom: preview.switcher && !preview.tall && index === 1 ? Theme.dockZoom : 1
                    width: preview.iconSize * zoom
                    height: width
                    x: preview.padding + index * (preview.cell + preview.gap) + (preview.cell - width) / 2
                    y: preview.switcher && !preview.shelf
                        ? preview.padding + (preview.cell - height) / 2
                        : (preview.switcher ? preview.padding + preview.cell : scene.height) - Theme.dockEdge - height
                    IconImage {
                        id: image
                        anchors.fill: parent
                        source: index < preview.keys.length ? Dock.icon(preview.keys[index]) : ""
                        asynchronous: true
                        mipmap: true
                    }
                    Icon {
                        anchors.centerIn: parent
                        visible: image.source.toString() === ""
                        path: Icons.apps
                        size: parent.width
                    }
                }
            }
        }
    }
}
