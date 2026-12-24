import QtQuick
import qs.common

Column {
    id: page
    required property var view
    spacing: Theme.settingsGap

    Component.onCompleted: WallpaperTint.viewers++
    Component.onDestruction: WallpaperTint.viewers--

    PageWallpaper { width: parent.width; view: page.view }

    // The detached and floating styles on the same small screen as the notification position sketches (ScreenSketch: 84 × 50,
    // bar 6, the menu 48 wide from x 18): the bar is a plate with a gap around it, or only its items, and the menu stands apart.
    component BarStyleSample: Item {
        id: sample
        property bool plate: true
        Rectangle {
            anchors.centerIn: parent
            width: 84; height: 50; radius: 6
            color: Theme.settingsTileColor
            Turned {
                id: drawn
                readonly property bool upright: Place.upright
                Rectangle {
                    visible: sample.plate
                    x: 4; y: 3; width: parent.width - 8; height: 6; radius: 3
                    color: Qt.alpha(Theme.text, 0.35)
                }
                Row {
                    x: parent.width - width - 9; y: 4.5
                    spacing: 3
                    Repeater {
                        model: 3
                        Rectangle { width: 3; height: 3; radius: 1.5; color: Qt.alpha(Theme.text, sample.plate ? 0.6 : 0.35) }
                    }
                }
                Rectangle { x: drawn.upright ? 10 : 18; y: 13; width: drawn.upright ? 30 : 48; height: drawn.upright ? 35 : 26; radius: 5; color: Theme.text }
            }
        }
    }

    SettingSection {
        title: "Material"
        Column {
            id: material
            readonly property bool automatic: page.view.support.available("Match wallpaper brightness")
            readonly property bool apps: page.view.support.available("App appearance")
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
            SettingAppear {
                ready: page.view.support.themesKnown
                shown: material.automatic || material.apps
                Item { width: 1; height: Theme.settingsMargin }
                SettingRows {
                    SettingAppear {   // only with Light or Dark; with no apps under it, all of what is below goes with it
                        ready: page.view.support.themesKnown
                        shown: material.automatic || !material.apps
                        SettingToggle {
                            view: page.view
                            text: "Match wallpaper brightness"
                            note: "Use Light for bright wallpapers and Dark for dark ones."
                            icon: Icons.brightness
                            on: Automatic.on
                            onToggled: value => Automatic.set(value)
                        }
                    }
                    SettingGroup {
                        id: apps
                        view: page.view
                        visible: page.view.support.available("App appearance")
                        text: "App appearance"
                        icon: Icons.apps
                        // Liquid has no look of its own in the apps yet: not offered (Pedro, 2026-12-22)
                        readonly property var themes: [
                            { value: "", name: "Follow Sula" }, { value: "dark", name: "Dark" },
                            { value: "light", name: "Light" }, { value: "wallpaper", name: "Wallpaper" }]
                        readonly property var theme: themes.find(t => t.value === Wallpapers.themes.current.theme) ?? themes[0]
                        content: Column {
                            SettingChoice {
                                view: page.view
                                text: "Theme"
                                key: "App theme"
                                icon: Icons.palette
                                options: apps.themes
                                value: apps.theme.name
                                current: apps.theme.value
                                searchable: false
                                onDecided: value => Wallpapers.themes.save({ theme: value || undefined })
                            }
                            Repeater {
                                model: page.view.support.themeApps
                                delegate: SettingToggle {
                                    required property string modelData
                                    view: page.view
                                    text: page.view.support.themeName(modelData)
                                    key: "app-theme-" + modelData
                                    note: page.view.support.themeNote(modelData)
                                    icon: Icons.apps
                                    on: Wallpapers.themes.current[modelData] === true
                                    onToggled: value => Wallpapers.themes.save({ [modelData]: value })
                                }
                            }
                            CardNote { text: "Turn off an app or group to restore its original theme." }
                        }
                    }
                }
            }
        }
    }
    SettingSection {
        title: "Bar and menus"
        PictureChoice {
            width: parent.width
            pictureHeight: Theme.settingsChoice
            options: [
                { value: "connected", name: "Connected", art: connected },
                { value: "detached", name: "Detached", art: detached },
                { value: "floating", name: "Floating", art: floating }
            ]
            value: Options.barStyle
            onChosen: style => Options.set("barStyle", style)
            Component { id: connected; ScreenSketch { shows: "menu" } }
            Component { id: detached; BarStyleSample {} }
            Component { id: floating; BarStyleSample { plate: false } }
            SettingFound { view: page.view; name: "Bar style" }
        }
        SettingRows {
            SettingLevel {
                view: page.view
                text: Options.usesGlassClarity ? "Glass clarity" : "Transparency"
                low: Options.usesGlassClarity ? "Frosted" : "Opaque"
                high: Options.usesGlassClarity ? "Clear" : "Transparent"
                showCurrentBelow: true
                usable: !Options.solid
                note: Options.solid ? "Turn off Reduce transparency to adjust this setting." : ""
                icon: Icons.opacity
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
                onDecided: name => name === "" ? FontOptions.reset() : FontOptions.setFamily(name)
            }
        }
    }
}
