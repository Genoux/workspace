pragma Singleton

import QtQuick
import Quickshell
import qs.lock
import qs.services as Services

// The lock as the bar runs it. Living in the bar's process, the lock starts
// instantly and shares one clock with the island: setting `active` closes the
// island into its padlock while the lock's backdrop sweeps in, and clearing
// it reopens the island while the backdrop sweeps out from the bottom, the
// island's edge, first. The compositor lock is released only once the
// backdrop is gone: released at once, Hyprland faded the blurred backdrop out
// instead. lock.qml is the standalone fallback for when the bar is not running.
Singleton {
    id: root

    property bool active: false
    property bool sessionLocked: false
    // Each screen's island outline in screen coordinates, so that screen's
    // lock surface can leave it uncovered: with Hyprland's session_lock_xray
    // the real island shows through, and the island itself is the lock.
    property var islandShapes: ({})
    readonly property alias context: lockContext
    readonly property int inputLength: lockContext.currentText.length

    function lock() {
        if (active)
            return;

        lockContext.currentText = "";
        releaseTimer.stop();
        active = true;
        sessionLocked = true;
    }

    function setIslandShape(screen, shape) {
        if (!screen)
            return;

        const next = Object.assign({}, islandShapes);
        next[screen.name] = shape;
        islandShapes = next;
    }

    // Preloads the decoded wallpaper at the lock's own size, so a lock
    // surface built on demand finds it in the pixmap cache and fades in on
    // the same frame as the island starts to close.
    property Image wallpaperPreload: Image {
        source: Services.Wallpaper.source
        sourceSize.width: StyleLock.wallpaperDecodeWidth
        asynchronous: true
        visible: false
    }

    LockContext {
        id: lockContext

        onUnlocked: {
            root.active = false;
            releaseTimer.restart();
        }
    }

    Timer {
        id: releaseTimer

        interval: StyleLock.unlockDuration
        onTriggered: root.sessionLocked = false
    }
}
