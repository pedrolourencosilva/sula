import QtQuick
import qs.common
import qs.modules.menus
import qs.services

// The keyboard's layout, only for who has more than one.
BarItem {
    id: layoutItem
    required property MenuHost menus

    slides: true
    shown: KeyLayout.several
    icon: Icons.keyboard
    text: KeyLayout.code
    tooltip: KeyLayout.nameOf(KeyLayout.index)
    active: menus.openItem === layoutItem
    onLeftPressed: menus.prepare(layoutItem, layoutMenu)
    onLeftClicked: menus.toggle(layoutItem, layoutMenu)
    Component { id: layoutMenu; LayoutMenu { onChosen: layoutItem.menus.close() } }
}
