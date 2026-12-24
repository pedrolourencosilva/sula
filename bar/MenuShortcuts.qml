import QtQuick

// The keys of a menu, by name, for the window that has the keyboard.
Item {
    id: keys
    property bool on: false
    signal pressed(string name)

    Shortcut { enabled: keys.on; sequence: "Escape"; onActivated: keys.pressed("escape") }
    Shortcut { enabled: keys.on; sequences: ["Up", "Shift+Tab"]; onActivated: keys.pressed("up") }
    Shortcut { enabled: keys.on; sequences: ["Down", "Tab"]; onActivated: keys.pressed("down") }
    Shortcut { enabled: keys.on; sequence: "Left"; onActivated: keys.pressed("left") }
    Shortcut { enabled: keys.on; sequence: "Right"; onActivated: keys.pressed("right") }
    Shortcut { enabled: keys.on; autoRepeat: false; sequences: ["Return", "Enter", "Space"]; onActivated: keys.pressed("enter") }
    Shortcut { enabled: keys.on; autoRepeat: false; sequences: ["Menu", "Shift+F10"]; onActivated: keys.pressed("menu") }
}
