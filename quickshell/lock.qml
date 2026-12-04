//@ pragma UseQApplication

// Standalone fallback, for when the bar is not running: system-lock tries the
// bar's own lock (SessionLock, over IPC) first.

import QtQuick
import Quickshell
import Quickshell.Wayland
import qs.lock

ShellRoot {
    id: root

    property bool unlocking: false

    LockContext {
        id: lockContext

        // Wait for the backdrop to shrink back into the island before
        // releasing the lock. Quitting immediately would drop the
        // session-lock surface mid-animation.
        onUnlocked: {
            root.unlocking = true
            unlockTimer.start()
        }
    }

    Timer {
        id: unlockTimer

        interval: StyleLock.unlockDuration + 50
        onTriggered: {
            lock.locked = false
            Qt.quit()
        }
    }

    WlSessionLock {
        id: lock

        locked: true

        WlSessionLockSurface {
            // Transparent beneath LockSurface so its wallpaper-backed scene can
            // fade directly into the live desktop on unlock.
            color: "transparent"

            LockSurface {
                anchors.fill: parent
                context: lockContext
                standalone: true
                shown: !root.unlocking
            }
        }
    }
}
