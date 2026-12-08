pragma Singleton

import Quickshell
import Quickshell.Io
import QtQuick
import qs.config

// The wallpaper every view draws: the desktop, the glass that blurs it, the
// overview's tiles, the lock. A swap renames the new image over the same path,
// so the revision makes each swap a new pixmap-cache entry. Views that decode
// it at the same size share one decode and see it ready in the same event,
// so their fades start together.
Singleton {
    id: root

    property int revision: 0
    readonly property url source: `file://${StyleTokens.wallpaperPath}?revision=${revision}`

    function bumpRevision() {
        revision++;
    }

    // A screen larger than any before needs larger copies, and the one shown
    // re-made at its size; the warmer does both, and nothing when no screen
    // grew.
    Connections {
        target: Quickshell

        function onScreensChanged() {
            Quickshell.execDetached([ShellActions.dotfilesBin + "system-wallpaper", "--warm"]);
        }
    }

    // Not preloaded: only the change matters, never the bytes.
    FileView {
        path: StyleTokens.wallpaperPath
        preload: false
        watchChanges: true
        printErrors: false
        // One rename can notify twice from the same inotify read (Quickshell
        // 0.3.2), and a second revision decodes the image again; callLater
        // folds those into one. A time window dropped real renames once
        // switches landed ~20 ms apart.
        onFileChanged: Qt.callLater(root.bumpRevision)
    }
}
