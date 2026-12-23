import QtQuick
import qs.common

// The keyboard's layout, only for who has more than one.
BarItem {
    id: layoutItem
    required property MenuHost menus

    slides: true
    shown: KeyLayout.several
    tooltip: KeyLayout.nameOf(KeyLayout.index)
    active: menus.openItem === layoutItem
    onLeftPressed: menus.prepare(layoutItem, layoutMenu)
    onLeftClicked: menus.toggle(layoutItem, layoutMenu)
    Component { id: layoutMenu; LayoutMenu { onChosen: layoutItem.menus.close() } }

    lead: Component {
        Item {
            implicitWidth: cap.implicitWidth
            KeyCap { id: cap; anchors.verticalCenter: parent.verticalCenter; text: KeyLayout.code; color: layoutItem.color }
        }
    }
}
