import QtQuick
import qs.common
import qs.services

// A choice from a list: the line with its value and "⌄", which unfolds under it.
SettingLine {
    id: choice
    property var options: []        // Names, or objects with value, name and an optional app icon
    property var current: value
    property bool searchable: true
    signal decided(var value)
    unfolds: true
    turned: out
    readonly property bool out: view.unfolded === key
    onChosen: { Cove.tap(); view.unfolded = out ? "" : key; }

    below: SettingUnfold {
        view: choice.view
        pad: Theme.settingsLinePad - Theme.contextPadding   // the rows of the list bring the rest
        out: choice.out
        x: choice.inset + choice.indent - Theme.settingsTileGap
        width: choice.width - x - choice.inset + Theme.settingsTileGap
        content: ChoiceList {
            width: parent?.width ?? 0
            options: typeof choice.options[0] === "string"
                ? choice.options.map(name => ({ value: name, name: name })) : choice.options
            current: choice.current
            searchable: choice.searchable
            onChosen: value => { choice.view.unfolded = ""; choice.decided(value); }
            Component.onCompleted: reset()
        }
    }
}
