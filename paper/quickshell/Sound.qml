pragma Singleton

import Quickshell
import Quickshell.Services.Pipewire

Singleton {
    id: root

    readonly property var sink: Pipewire.defaultAudioSink

    PwObjectTracker {
        objects: [root.sink]
    }

    readonly property var audio: sink && sink.ready ? sink.audio : null
    readonly property bool muted: audio ? audio.muted : false
    readonly property real volume: audio ? audio.volume : 0

    function setVolume(level) {
        if (!audio)
            return

        audio.volume = Math.max(0, Math.min(1, level))

        if (level > 0 && audio.muted)
            audio.muted = false
    }

    function toggleMute() {
        if (audio)
            audio.muted = !audio.muted
    }
}