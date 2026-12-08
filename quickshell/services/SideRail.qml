pragma Singleton

import Quickshell

// The left rail, the island's alternative: off by default, toggled from the
// More page or over IPC (`rail toggle`).
Singleton {
    // The mode asked for. The outgoing one slides out and reports `departed`;
    // only then is the incoming one built, to slide in, so the two never
    // share the screen.
    property bool visible: false
    property bool railMounted: false
    property bool islandMounted: true

    signal pageRequested(string pageId)

    function toggle() {
        visible = !visible
    }

    // Called by whichever of the two has finished sliding out. A toggle back
    // while it was leaving makes the call stale, and it is ignored.
    function departed(kind) {
        if (kind === "island" && visible) {
            islandMounted = false
            railMounted = true
        } else if (kind === "rail" && !visible) {
            railMounted = false
            islandMounted = true
        }
    }

    function requestPage(pageId) {
        if (visible)
            pageRequested(pageId)
    }
}
