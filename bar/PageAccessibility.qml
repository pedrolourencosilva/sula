import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    SettingSection {
        title: "Text size"
        PictureChoice {
            width: parent.width
            pictureHeight: Theme.settingsChoice
            value: String([0.9, 1, 1.15, 1.3].indexOf(Accessibility.textScale))
            onChosen: value => Accessibility.setTextScale([0.9, 1, 1.15, 1.3][Number(value)])
            options: [{ value: "0", name: "Small", art: small }, { value: "1", name: "Default", art: usual }, { value: "2", name: "Large", art: large }, { value: "3", name: "Larger", art: larger }]
            Component { id: small; Item { Label { anchors.centerIn: parent; text: "Aa"; font.pixelSize: Theme.fontSize / Accessibility.textScale } } }
            Component { id: usual; Item { Label { anchors.centerIn: parent; text: "Aa"; font.pixelSize: Theme.largeFontSize / Accessibility.textScale } } }
            Component { id: large; Item { Label { anchors.centerIn: parent; text: "Aa"; font.pixelSize: Theme.iconSize + 4 } } }
            Component { id: larger; Item { Label { anchors.centerIn: parent; text: "Aa"; font.pixelSize: Theme.largeIconSize + 2 } } }
            SettingFound { view: page.view; name: "Text size" }
        }
    }
    SettingSection {
        title: "Pointer size"
        visible: Accessibility.pointerAvailable
        note: "Some apps need to be reopened to use the new pointer size."
        PictureChoice {
            width: parent.width
            pictureHeight: Theme.settingsChoice
            usable: Accessibility.pointerAvailable
            value: String([24, 32, 48].indexOf(Accessibility.pointerSize))
            onChosen: value => Accessibility.setPointerSize([24, 32, 48][Number(value)])
            options: [{ value: "0", name: "Default", art: usualPointer }, { value: "1", name: "Large", art: largePointer }, { value: "2", name: "Larger", art: largerPointer }]
            Component { id: usualPointer; Item { Icon { anchors.centerIn: parent; size: Theme.smallIconSize; path: Icons.mouse } } }
            Component { id: largePointer; Item { Icon { anchors.centerIn: parent; size: Theme.largeIconSize; path: Icons.mouse } } }
            Component { id: largerPointer; Item { Icon { anchors.centerIn: parent; size: Theme.extraLargeIconSize; path: Icons.mouse } } }
            SettingFound { view: page.view; name: "Pointer size" }
        }
    }
    SettingSection {
        title: "Effects"
        SettingRows {
            SettingToggle { view: page.view; text: "Reduce motion"; note: "Fade things in and out instead of moving them."; icon: Icons.motion; on: Accessibility.reduceMotion; onToggled: value => Accessibility.setReduceMotion(value) }
            SettingToggle { view: page.view; text: "Reduce transparency"; note: "Use solid backgrounds throughout Sula."; icon: Icons.opacity; on: Accessibility.reduceTransparency; onToggled: value => Accessibility.setReduceTransparency(value) }
            SettingToggle { view: page.view; text: "Increase contrast"; note: "Make text and outlines easier to see."; icon: Icons.brightness; on: Accessibility.increaseContrast; onToggled: value => Accessibility.setIncreaseContrast(value) }
        }
    }
}
