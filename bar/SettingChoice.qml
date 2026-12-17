import QtQuick
import qs.common

// A choice from a long or open list: the line with its value and "⌄", which unfolds under it.
SettingLine {
    id: choice
    property var options: []        // { value, name, icon: of an app }
    property var current: undefined
    property bool searchable: true
    signal picked(var value)
    unfolds: true
    readonly property bool out: view.unfolded === key
    onChosen: { Cove.tap(); view.unfolded = out ? "" : key; }

    below: SettingUnfold {
        view: choice.view
        out: choice.out
        x: choice.inset + choice.indent - 10
        width: choice.width - x - choice.inset + 10
        content: ChoiceList {
            width: parent?.width ?? 0
            height: implicitHeight + 14   // with the gap under the line and under the list
            topMargin: 6
            options: choice.options
            current: choice.current
            searchable: choice.searchable
            onChosen: value => { choice.view.unfolded = ""; choice.picked(value); }
            Component.onCompleted: reset()
        }
    }
}
