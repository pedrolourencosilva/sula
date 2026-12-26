import QtQuick
import qs.common
import qs.common.options
import qs.pieces
import qs.services
import qs.common.state

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    Component.onCompleted: WallpaperTint.viewers++
    Component.onDestruction: WallpaperTint.viewers--

    SettingSection {
        title: "Material"
        icon: Icons.opacity
        Column {
            id: material
            readonly property bool automatic: page.view.support.available("Match wallpaper brightness")
            width: parent.width
            PictureChoice {
                width: parent.width
                pictureHeight: Theme.settingsMaterial
                options: [
                    { value: "dark", name: "Dark", art: dark },
                    { value: "light", name: "Light", art: paper },
                    { value: "wallpaper", name: "Wallpaper", art: tinted },
                    { value: "liquid", name: "Liquid", art: liquid }
                ]
                value: Options.material
                onChosen: value => Options.setMaterial(value)
                // Dark and Wallpaper are glass: what is behind goes this far (Options.lightLift) towards black or the wallpaper's colour
                Component { id: dark; MaterialSample { solid: Qt.rgba(0, 0, 0, 1); least: Options.lightLift } }
                Component { id: tinted; MaterialSample { solid: WallpaperTint.known ? BarTone.tint(Theme.tintLightness) : Qt.rgba(0, 0, 0, 1); least: Options.lightLift } }
                Component { id: liquid; MaterialSample { glass: true } }
                Component { id: paper; MaterialSample { light: true; solid: Theme.paper; least: 0.55 } }   // about the light glass over this
                SettingFound { view: page.view; name: "Material" }
            }
            Item { width: 1; height: Theme.settingsMargin }
            SettingRows {
                SettingLevel {
                    view: page.view
                    text: Options.usesGlassClarity ? "Glass clarity" : "Transparency"
                    low: Options.usesGlassClarity ? "Frosted" : "Opaque"
                    high: Options.usesGlassClarity ? "Clear" : "Transparent"
                    showCurrentBelow: true
                    usable: !Options.solid
                    note: Options.solid ? "Turn off Reduce transparency to adjust this setting." : ""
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
                    visible: page.view.support.available("Blur")
                    on: Options.blurChosen
                    onToggled: value => Options.set("blur", value)
                }
                SettingAppear {   // only with Light or Dark
                    shown: material.automatic
                    SettingToggle {
                        view: page.view
                        text: "Match wallpaper brightness"
                        note: "Uses Light with bright wallpapers and Dark with dark ones."
                        on: Automatic.on
                        onToggled: value => Automatic.set(value)
                    }
                }
            }
        }
    }
    SettingSection {
        id: apps
        title: "App appearance"
        icon: Icons.apps
        visible: page.view.support.available("App appearance")
        // Liquid has no look of its own in the apps yet: not offered
        readonly property var themes: [
            { value: "", name: "Follow Sula" }, { value: "dark", name: "Dark" },
            { value: "light", name: "Light" }, { value: "wallpaper", name: "Wallpaper" }]
        readonly property var theme: themes.find(t => t.value === Wallpapers.themes.current.theme) ?? themes[0]
        SettingRows {
            SettingChoice {
                view: page.view
                text: "Theme"
                key: "App theme"
                options: apps.themes
                value: apps.theme.name
                current: apps.theme.value
                searchable: false
                onDecided: value => Wallpapers.themes.save({ theme: value || undefined })
            }
            SettingGroup {
                view: page.view
                text: "Apps"
                key: "App appearance"
                readonly property int all: page.view.support.themeApps.length
                readonly property int themed: page.view.support.themedApps.length
                value: themed === 0 ? "None" : themed === all ? "All" : themed + " of " + all
                content: Column {
                    Repeater {
                        model: page.view.support.themeApps
                        delegate: SettingToggle {
                            required property string modelData
                            view: page.view
                            text: page.view.support.themeName(modelData)
                            key: "app-theme-" + modelData
                            note: page.view.support.themeNote(modelData)
                            on: Wallpapers.themes.current[modelData] === true
                            onToggled: value => Wallpapers.themes.save({ [modelData]: value })
                        }
                    }
                }
            }
        }
    }
    PageWallpaper { width: parent.width; view: page.view }

    SettingSection {
        title: "Text"
        icon: Icons.text
        visible: page.view.support.available("Font")
        SettingRows {
            SettingChoice {
                view: page.view
                text: "Font"
                usable: FontOptions.available
                value: FontOptions.missing ? FontOptions.selectedFamily + " (not installed)" : FontOptions.selectedFamily || "System default"
                current: FontOptions.selectedFamily
                options: [{ value: "", name: "System default" }].concat(FontOptions.families.map(name => ({ value: name, name: name })))
                onDecided: name => name === "" ? FontOptions.reset() : FontOptions.setFamily(name)
            }
        }
    }
}
