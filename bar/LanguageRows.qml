import QtQuick
import qs.common

// Language, region and the first day of the week. Language and region take hold at the next login.
SettingRows {
    id: languageRows
    required property var view
    Component.onCompleted: LocaleOptions.refreshLocales()

    function nameOf(id) {
        const locale = Qt.locale(id.replace(/\..*$/, ""));
        return locale.name === "C" ? id : locale.nativeLanguageName + " (" + locale.nativeTerritoryName + ")";
    }
    readonly property var options: [{ value: "", name: "System default" }]
        .concat(LocaleOptions.locales.filter(id => !/^(C|POSIX)(\.|$)/.test(id)).map(id => ({ value: id, name: languageRows.nameOf(id) })))

    SettingChoice {
        view: languageRows.view
        key: "Language"
        text: "Language"
        icon: Icons.globe
        usable: LocaleOptions.ready && !LocaleOptions.saving
        value: LocaleOptions.language ? languageRows.nameOf(LocaleOptions.language) : "System default"
        current: LocaleOptions.language
        options: languageRows.options
        onPicked: id => LocaleOptions.setLocales(id, LocaleOptions.region)
    }
    SettingChoice {
        view: languageRows.view
        key: "Region"
        text: "Region"
        icon: Icons.pin
        usable: LocaleOptions.ready && !LocaleOptions.saving
        value: LocaleOptions.region ? languageRows.nameOf(LocaleOptions.region) : "System default"
        current: LocaleOptions.region
        options: languageRows.options
        onPicked: id => LocaleOptions.setLocales(LocaleOptions.language, id)
    }
    SettingChoice {
        view: languageRows.view
        text: "Week starts on"
        icon: Icons.calculate
        options: ["Monday", "Sunday"]
        value: LocaleOptions.firstWeekday === 1 ? "Monday" : LocaleOptions.firstWeekday === 0 ? "Sunday" : ""
        onPicked: day => LocaleOptions.setFirstWeekday(day === "Monday" ? 1 : 0)
    }
}
