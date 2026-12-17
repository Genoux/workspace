import QtQuick
import Quickshell
import qs.capture
import qs.services as Services

ShellRoot {
    id: root

    readonly property var clipboard: Services.ClipboardHistory
    readonly property var capture: Services.CaptureState

    CapturePreviewCard {
        id: card
        path: Quickshell.env("HOME") + "/test image.png"
    }

    Timer {
        interval: 150
        running: true
        onTriggered: {
            if (root.clipboard.entries.length || root.clipboard.error) {
                console.error("A missing history should start empty")
                Qt.quit()
                return
            }
            root.clipboard.readHistory('{"entries":[null,{"value":"current"},{"value":123}]}')
            if (root.clipboard.entries.length !== 1 || root.clipboard.entries[0].value !== "current") {
                console.error("Bad clipboard rows hid a valid entry")
                Qt.quit()
                return
            }
            root.clipboard.readHistory("{")
            if (root.clipboard.entries.length || !root.clipboard.error) {
                console.error("Malformed history left stale entries visible")
                Qt.quit()
                return
            }
            root.capture.present(card.path)
            root.capture.showCountdown(2)
            if (!root.capture.countdownVisible || root.capture.countdownSeconds !== 2) {
                Qt.quit()
                return
            }
            root.capture.showCountdown(0)
            card.copy()
            retry.start()
        }
    }

    Timer {
        id: retry
        interval: 50
        repeat: true
        onTriggered: {
            if (card.copied || root.capture.latestPath !== card.path || root.capture.countdownVisible) {
                console.error("A failed copy must leave the card available")
                Qt.quit()
            } else if (!card.holding) {
                stop()
                card.copy()
                finish.start()
            }
        }
    }

    Timer {
        id: finish
        interval: 50
        repeat: true
        onTriggered: {
            if (card.copied && !root.capture.previewVisible) {
                console.log("Capture states passed")
                Qt.quit()
            }
        }
    }
}
