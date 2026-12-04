//@ pragma UseQApplication

import QtQuick
import Quickshell
import qs.lock

ShellRoot {
    id: root

    property bool unlocking: false

    LockContext {
        id: lockContext

        onUnlocked: {
            root.unlocking = true
            unlockTimer.start()
        }
    }

    Timer {
        id: unlockTimer

        interval: StyleLock.unlockDuration + 50
        onTriggered: Qt.quit()
    }

    FloatingWindow {
        LockSurface {
            anchors.fill: parent
            context: lockContext
            standalone: true
            shown: !root.unlocking
        }
    }

    Connections {
        target: Quickshell

        function onLastWindowClosed() {
            Qt.quit()
        }
    }
}
