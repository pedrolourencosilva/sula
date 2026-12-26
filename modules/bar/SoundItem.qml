import QtQuick
import Quickshell.Services.Pipewire
import qs.common
import qs.modules.menus
import qs.common.options
import qs.services
import qs.common.state

// The volume in the bar.
BarItem {
    id: item
    required property MenuHost menus

PwObjectTracker { objects: [Pipewire.defaultAudioSink] }
Component { id: soundMenu; SoundMenu {} }

    readonly property var audio: Pipewire.defaultAudioSink?.audio ?? null
    readonly property int volume: Math.round((audio?.volume ?? 0) * 100)

    visible: AudioDevices.present
    icon: Icons.volume(audio?.volume ?? 0, audio?.muted ?? true)
    iconTrim: 1.5   // the same for all: the bar does not move with the volume
    text: ModuleOptions.showVolumeNumber ? volume + "%" : ""
    count: volume
    tooltip: ModuleOptions.showVolumeNumber ? "" : "Volume " + volume + "%"
    active: item.menus.openItem === item
    onLeftPressed: item.menus.prepare(item, soundMenu)
    onLeftClicked: item.menus.toggle(item, soundMenu)
    onMiddleClicked: {
        if (!audio) return;
        audio.muted = !audio.muted;
        if (!active) Levels.show("volume");   // its menu already shows it
        else if (!audio.muted) Cove.tap();
    }
    onScrolled: direction => {
        if (!audio) return;
        if (direction > 0) audio.muted = false;
        // Not cut down to 100% if it was already louder.
        audio.volume = direction > 0 ? Math.max(audio.volume, Math.min(1, audio.volume + 0.05)) : Math.max(0, audio.volume - 0.05);
        if (!active) Levels.show("volume");
        else Cove.level();
    }
    Connections {   // from the launcher
        target: Menus
        function onAsked(name) { item.menus.answer(name, "sound", item, soundMenu); }
    }
}
