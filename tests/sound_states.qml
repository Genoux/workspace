import QtQuick
import Quickshell
import qs.bar.widgets
import qs.components
import qs.services as Services

ShellRoot {
    VolumePopover { id: sound; embedded: true; active: true }

    Timer {
        running: true
        repeat: true
        interval: 100
        property int step: 0

        function findBar(item) {
            if (item instanceof LevelBar)
                return item
            for (const child of item.children) {
                const bar = findBar(child)
                if (bar)
                    return bar
            }
            return null
        }

        function device(id, output = true) {
            return { id, isSink: output, ready: true, isStream: false, audio: { volume: 0.2, muted: false } }
        }

        onTriggered: {
            const audio = Services.AudioState
            const bar = findBar(sound)
            switch (step++) {
            case 0:
                if (bar.enabled || bar.valueText !== "Unavailable") {
                    console.error("Missing speaker presented as a volume", bar.valueText)
                    Qt.quit()
                    return
                }
                audio.nodes = [device(11), device(12, false), device(13)]
                audio.sink = audio.nodes[0]
                audio.source = audio.nodes[1]
                break
            case 1:
                if (!bar.enabled || bar.valueText !== "20%") {
                    console.error("New speaker did not become available")
                    Qt.quit()
                    return
                }
                bar.moved(0.6)
                bar.moved(0.7)
                sound.tab = sound.inputTab
                bar.moved(0.4)
                audio.writeVolume(audio.nodes[2], 0.9)
                audio.nodes = [audio.sink, audio.source, device(13)]
                break
            case 2:
                audio.source = null
                if (bar.enabled || bar.valueText !== "Unavailable") {
                    console.error("Removed microphone still has a volume")
                    Qt.quit()
                    return
                }
                console.log("Sound states passed")
                Qt.quit()
            }
        }
    }
}
