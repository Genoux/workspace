import QtQuick
import Quickshell
import qs.components
import qs.rail
import qs.services as Services

ShellRoot {
    component TestRail: RailPanel {
        onOpenRequested: active = true
        onCloseRequested: active = false
    }

    TestRail { id: laptop; targetScreen: Quickshell.screens.find(screen => screen.name === "laptop") }
    TestRail { id: external; targetScreen: Quickshell.screens.find(screen => screen.name === "external") }
    WallpaperBackdrop { screen: external.targetScreen }

    Timer {
        running: true
        interval: 50
        onTriggered: {
            const layout = Services.ShellLayout
            if (laptop.targetScreen?.devicePixelRatio !== 1 || external.targetScreen?.devicePixelRatio !== 2) {
                console.error("Expected 1x and 2x displays")
                Qt.quit()
                return
            }
            for (const rail of [laptop, external]) {
                const other = rail === laptop ? external : laptop
                for (const page of ["updates", "power", "notifications", "clipboard"]) {
                    layout.togglePage(page, rail.targetScreen)
                    layout.requestPage(page, rail.targetScreen)
                    if (!rail.active || rail.pageId !== page || !rail.page || other.active) {
                        console.error("Wrong shortcut target", page, rail.targetScreen.name)
                        Qt.quit()
                        return
                    }
                    layout.togglePage(page, rail.targetScreen)
                    if (rail.active || other.active) {
                        console.error("Toggle did not close", page)
                        Qt.quit()
                        return
                    }
                }
            }
            layout.togglePage("clipboard", external.targetScreen)
            Services.ClipboardHistory.copied()
            external.targetScreen = null
            layout.togglePage("agent", laptop.targetScreen)
            if (!external.active && !laptop.active)
                console.log("Rail shortcuts passed")
            Qt.quit()
        }
    }
}
