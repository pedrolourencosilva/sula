import QtQuick
import qs.services

// Lines that come out under a line.
SettingLine {
    id: group
    required property Component content
    unfolds: true
    turned: view.isOut(key)
    onChosen: { Cove.tap(); view.toggle(group); }

    below: SettingUnfold {
        view: group.view
        pad: 0
        out: group.view.isOut(group.key)
        x: group.nest
        width: group.width - x
        content: group.content
    }
}
