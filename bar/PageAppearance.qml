import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    Component.onCompleted: WallpaperTint.viewers++
    Component.onDestruction: WallpaperTint.viewers--

    PageWallpaper { width: parent.width; view: page.view }

    SettingSection {
        title: "Material"
        PictureChoice {
            width: parent.width
            pictureHeight: Theme.settingsMaterial
            options: [
                { value: "dark", name: "Dark", art: dark },
                { value: "wallpaper", name: "Wallpaper", art: tinted },
                { value: "liquid", name: "Liquid", art: liquid },
                { value: "light", name: "Light", art: paper }
            ]
            value: Options.lightChosen ? "light" : Options.liquidChosen ? "liquid" : Options.tone
            onChosen: value => Options.setMaterial(value)
            // Dark and Wallpaper are glass: what is behind goes this far (Options.lightLift) towards black or the wallpaper's colour
            Component { id: dark; MaterialSample { solid: Qt.rgba(0, 0, 0, 1); least: Options.lightLift } }
            Component { id: tinted; MaterialSample { solid: WallpaperTint.known ? BarTone.tint(Theme.tintLightness) : Qt.rgba(0, 0, 0, 1); least: Options.lightLift } }
            Component { id: liquid; MaterialSample { glass: true } }
            Component { id: paper; MaterialSample { light: true; solid: Theme.paper; least: 0.55 } }   // about the light glass over this
            SettingFound { view: page.view; name: "Material" }
        }
    }
    SettingSection {
        title: "Bar and menus"
        SettingRows {
            SettingLevel {
                view: page.view
                text: Options.usesGlassClarity ? "Glass clarity" : "Transparency"
                low: Options.usesGlassClarity ? "Frosted" : "Opaque"
                high: Options.usesGlassClarity ? "Clear" : "Transparent"
                showCurrentBelow: true
                usable: !Options.usesGlassClarity || !Options.solid
                icon: Icons.eye
                readonly property string option: Options.usesGlassClarity ? "glassClarity" : "transparency"
                level_: Options.choice(option)
                function whole(value) { return value < 0.03 ? 0 : value > 0.97 ? 1 : Math.round(value * 100) / 100; }   // the ends are easy to hit
                onMoved: at => {
                    const value = whole(at);
                    if (value === level_) return;
                    Options.show(option, value);
                    Cove.level();
                }
                onSettled: at => Options.set(option, whole(at))
            }
            SettingToggle {
                view: page.view
                text: "Blur"
                note: "Blur the wallpaper behind the bar and menus."
                icon: Icons.apps
                visible: page.view.support.available("Blur")
                on: Options.blurChosen
                onToggled: value => Options.set("blur", value)
            }
        }
    }
    SettingSection {
        title: "Text"
        visible: page.view.support.available("Font")
        SettingRows {
            SettingChoice {
                view: page.view
                text: "Font"
                icon: Icons.text
                usable: FontOptions.available
                value: FontOptions.missing ? FontOptions.selectedFamily + " (not installed)" : FontOptions.selectedFamily || "System default"
                current: FontOptions.selectedFamily
                options: [{ value: "", name: "System default" }].concat(FontOptions.families.map(name => ({ value: name, name: name })))
                onPicked: name => name === "" ? FontOptions.reset() : FontOptions.setFamily(name)
            }
        }
    }
}
