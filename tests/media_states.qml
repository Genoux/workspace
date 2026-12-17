import QtQuick
import Quickshell
import qs.components
import qs.island
import qs.services as Services

ShellRoot {
    MediaPage { id: media; active: true }

    QtObject {
        id: source
        property bool isPlaying: false
        property bool lengthSupported: true
        property bool positionSupported: false
        property bool canSeek: true
        property bool canPlay: false
        property bool canGoPrevious: false
        property bool canGoNext: false
        property real length: 120
        property real position: 30
        property string identity: "Test player"
    }

    Timer {
        running: true
        interval: 100

        function findSlider(item) {
            if (item instanceof Slider)
                return item
            for (const child of item.children) {
                const slider = findSlider(child)
                if (slider)
                    return slider
            }
            return null
        }

        onTriggered: {
            const players = Services.MediaPlayers
            const slider = findSlider(media)
            players.player = source
            if (media.hasTimeline || slider.enabled) {
                console.error("Playback position unavailable but seek is enabled")
                Qt.quit()
                return
            }
            source.positionSupported = true
            slider.moved(0.5)
            if (!slider.enabled || source.position !== 60 || media.elapsed !== 60) {
                console.error("Working seek did not reach the player")
                Qt.quit()
                return
            }
            source.canSeek = false
            slider.moved(0.75)
            if (source.position !== 60) {
                console.error("Read-only player received a seek")
                Qt.quit()
                return
            }
            source.position = NaN
            if (media.hasTimeline || !Number.isFinite(media.elapsed)) {
                console.error("Invalid time on the timeline")
                Qt.quit()
                return
            }
            players.player = null
            slider.moved(0.2)
            if (!media.hasTimeline && !slider.enabled)
                console.log("Media states passed")
            Qt.quit()
        }
    }
}
