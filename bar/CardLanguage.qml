import QtQuick
import qs.common

// Language, region and the first day of the week. Language and region take hold at the next login.
SettingCard {
    id: card
    required property var view
    Component.onCompleted: LocaleOptions.refreshLocales()

    function nameOf(id) {
        const locale = Qt.locale(id.replace(/\..*$/, ""));
        return locale.name === "C" ? id : locale.nativeLanguageName + " (" + locale.nativeTerritoryName + ")";
    }
    readonly property var options: [{ value: "", name: "System default" }]
        .concat(LocaleOptions.locales.filter(id => !/^(C|POSIX)(\.|$)/.test(id)).map(id => ({ value: id, name: card.nameOf(id) })))

    SettingChoice {
        view: card.view
        key: "Language"
        inset: 10
        text: "Language"
        icon: Icons.globe
        usable: LocaleOptions.ready && !LocaleOptions.saving
        value: LocaleOptions.language ? card.nameOf(LocaleOptions.language) : "System default"
        current: LocaleOptions.language
        options: card.options
        onPicked: id => LocaleOptions.setLocales(id, LocaleOptions.region)
    }
    SettingChoice {
        view: card.view
        key: "Region"
        inset: 10
        text: "Region"
        icon: Icons.pin
        usable: LocaleOptions.ready && !LocaleOptions.saving
        value: LocaleOptions.region ? card.nameOf(LocaleOptions.region) : "System default"
        current: LocaleOptions.region
        options: card.options
        onPicked: id => LocaleOptions.setLocales(LocaleOptions.language, id)
    }
    SettingPick {
        view: card.view
        inset: 10
        text: "Week starts on"
        icon: Icons.calculate
        options: ["Monday", "Sunday"]
        value: LocaleOptions.firstWeekday === 1 ? "Monday" : LocaleOptions.firstWeekday === 0 ? "Sunday" : ""
        onPicked: day => LocaleOptions.setFirstWeekday(day === "Monday" ? 1 : 0)
    }
    CardNote { text: LocaleOptions.error === "" ? "Language and region apply at the next login." : "The language could not be saved." }
}
