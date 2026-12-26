import QtQuick
import qs.services

// A group can stay open while a choice inside it unfolds.
SettingLine {
    id: group
    required property Component content
    unfolds: true
    turned: view.opened === key
    onChosen: { Cove.tap(); view.opened = view.opened === key ? "" : key; }

    below: SettingUnfold {
        view: group.view
        pad: 0
        out: group.view.opened === group.key
        x: group.indent
        width: group.width - x
        content: group.content
    }
}
