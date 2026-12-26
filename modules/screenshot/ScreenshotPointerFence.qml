import QtQuick
import Sula.Pointer

// Keeps the pointer on the screen of its window (native/pointerfence.cpp). In a file of its own, as the module may be missing.
Item {
    id: anchor
    PointerFence { window: anchor.Window.window }
}
