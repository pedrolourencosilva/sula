import QtQuick
import qs.common
import qs.modules.menus
import qs.common.state

// The control centre in the bar.
BarItem {
    id: item
    required property MenuHost menus
    // Not `item.menus` inside it: in there, names are those of the Loader that shows the menu.
    Component { id: controlMenu; ControlMenu { onChosen: menus.close() } }
    icon: Icons.widgets
    iconTrim: 2.2
    active: item.menus.openItem === item
    onLeftPressed: item.menus.prepare(item, controlMenu)
    onLeftClicked: item.menus.toggle(item, controlMenu)
    Connections {   // the shortcut
        target: Menus
        function onAsked(name) { item.menus.answer(name, "control", item, controlMenu); }
    }
}
