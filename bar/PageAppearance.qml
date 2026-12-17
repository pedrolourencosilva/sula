import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    SettingSection {
        title: "Material"
        PictureChoice {
            width: parent.width
            pictureHeight: Theme.settingsMaterial
            options: [
                { value: "dark", name: "Dark", art: dark },
                { value: "wallpaper", name: "Wallpaper", art: tinted },
                { value: "liquid", name: "Liquid", art: liquid }
            ]
            value: Options.liquid ? "liquid" : Options.tone
            onChosen: value => {   // the liquid glass keeps the colour of before, for when it is not all clear
                if (value === "liquid") { Options.set("liquid", true); return; }
                Options.show("liquid", false);
                Options.set("tone", value);
            }
            Component { id: dark; MaterialSample { solid: Theme.dark } }
            Component { id: tinted; MaterialSample { solid: WallpaperTint.known ? BarTone.tint(Theme.tintPopupLightness) : Theme.darkPopup } }
            Component { id: liquid; MaterialSample { glass: true } }
            SettingFound { view: page.view; name: "Material" }
        }
    }
    SettingSection {
        title: "Bar and menus"
        SettingRows {
            SettingLevel {
                view: page.view
                text: "Transparency"
                icon: Icons.eye
                level_: Options.transparency
                function whole(value) { return value < 0.03 ? 0 : value > 0.97 ? 1 : Math.round(value * 100) / 100; }   // the ends are easy to hit
                onMoved: at => {
                    const value = whole(at);
                    if (value === Options.transparency) return;
                    Options.show("transparency", value);
                    Cove.level();
                }
                onSettled: at => Options.set("transparency", whole(at))
            }
            SettingToggle {
                view: page.view
                text: "Blur"
                note: "Softens what is behind the glass"
                icon: Icons.apps
                enabled: Options.transparency > 0   // solid, there is nothing to blur
                on: Options.blur && enabled
                onToggled: value => Options.set("blur", value)
            }
        }
    }
}
