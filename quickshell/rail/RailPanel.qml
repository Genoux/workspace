import Qt5Compat.GraphicalEffects
import QtQuick
import Quickshell
import qs
import qs.bar.widgets
import qs.components
import qs.config
import qs.island
import qs.services as Services

// What a rail card opens, one page at a time, like the island's pages but
// standing alone beside the rail. The bar's popovers bring their own glass;
// the island's own pages (More, Power) are given the same glass here,
// so the two kinds cannot be told apart.
Item {
    id: panel

    property bool active: false
    property string pageId: ""
    property var targetScreen: null

    signal dismissFinished()
    signal openRequested()
    signal closeRequested()
    signal closeNowRequested()

    readonly property Item page: loader.item
    readonly property Region blurRegion: page ? page.blurRegion : null
    readonly property bool wantsKeyboard: {
        switch (pageId) {
        case "clipboard":
            return true
        case "network":
            return Services.WifiState.passphrasePath.length > 0
        case "bluetooth":
            return Services.BluetoothState.pairingNeedsInput
        default:
            return false
        }
    }

    readonly property var pages: ({
        "calendar": calendarPage,
        "notifications": notificationsPage,
        "network": networkPage,
        "sound": soundPage,
        "bluetooth": bluetoothPage,
        "capture": capturePage,
        "clipboard": clipboardPage,
        "chezmoi": chezmoiPage,
        "weather": weatherPage,
        "system": systemPage,
        "updates": updatesPage,
        "info": infoPage,
        "more": morePage,
        "power": powerPage,
    })

    function requestPage(requestedPage, toggle = true) {
        if (!Object.keys(pages).includes(requestedPage))
            return
        if (active && pageId === requestedPage) {
            if (toggle)
                closeRequested()
            return
        }
        pageId = requestedPage
        openRequested()
    }

    Connections {
        target: Services.ShellLayout

        function onPageRequested(pageId, targetScreen, toggle) {
            if (targetScreen === panel.targetScreen)
                panel.requestPage(pageId, toggle)
        }

        function onCloseRequested() {
            panel.closeRequested()
        }
    }

    implicitWidth: page ? page.implicitWidth : 0
    implicitHeight: page ? page.implicitHeight : 0
    width: implicitWidth
    height: implicitHeight

    Loader {
        id: loader

        sourceComponent: panel.pages[panel.pageId] ?? null
    }

    // Its pages wear the rail cards' tint.
    Binding {
        target: panel.page
        property: "restOpacity"
        value: StyleOverlay.railOpacity
        when: panel.page !== null
    }

    Connections {
        target: panel.page
        ignoreUnknownSignals: true

        function onDismissFinished() {
            panel.dismissFinished()
        }
    }

    // An island page on the popovers' glass, with their shadow and fade.
    component PageSurface: Item {
        id: pageSurface

        default property alias content: pageSlot.data
        readonly property Region blurRegion: glass.blurRegion
        property real restOpacity: StyleOverlay.floatingOpacity

        signal dismissFinished()

        implicitWidth: pageSlot.childrenRect.width
        // An island page ends just short of the dock beneath it; standing
        // alone it needs that air back, or its last row sits on the edge.
        implicitHeight: pageSlot.childrenRect.height + StyleRail.pageEndPadding
        width: implicitWidth
        height: implicitHeight
        opacity: panel.active ? 1 : 0

        Behavior on opacity {
            NumberAnimation {
                duration: panel.active ? StyleTokens.motionEnterDuration : StyleTokens.motionExitDuration
                easing.type: StyleTokens.easeFade
                onRunningChanged: {
                    if (!running && !panel.active)
                        pageSurface.dismissFinished()
                }
            }
        }

        DropShadow {
            anchors.fill: glass
            source: glass
            verticalOffset: StyleOverlay.shadowOffset
            radius: StyleOverlay.shadowBlur
            samples: StyleOverlay.shadowSamples
            color: StyleOverlay.shadow
            transparentBorder: true
        }

        GlassSurface {
            id: glass

            anchors.fill: parent
            radius: StyleTokens.radiusPanel
            restOpacity: pageSurface.restOpacity
        }

        Item {
            id: pageSlot

            anchors.fill: parent
        }
    }

    Component {
        id: calendarPage

        ClockPopover {
            active: panel.active
        }
    }

    Component {
        id: notificationsPage

        NotificationsPopover {
            active: panel.active
            onCollapseRequested: panel.closeRequested()
        }
    }

    Component {
        id: networkPage

        NetworkPopover {
            active: panel.active
        }
    }

    Component {
        id: soundPage

        VolumePopover {
            active: panel.active
        }
    }

    Component {
        id: bluetoothPage

        BluetoothPopover {
            active: panel.active
        }
    }

    Component {
        id: capturePage

        CapturePopover {
            active: panel.active
            onDismissRequested: panel.closeNowRequested()
        }
    }

    Component {
        id: clipboardPage

        ClipboardPopover {
            active: panel.active
            onDismiss: panel.closeRequested()
        }
    }

    Component {
        id: weatherPage

        WeatherPopover {
            active: panel.active
        }
    }

    Component {
        id: systemPage

        SystemMonitorPopover {
            active: panel.active
            onBtopRequested: {
                panel.closeRequested()
                ShellActions.launchOrFocus("btop", "btop", "htop")
            }
        }
    }

    Component {
        id: updatesPage

        UpdatesPopover {
            active: panel.active
            onCollapseRequested: panel.closeRequested()
        }
    }

    Component {
        id: infoPage

        SystemInfoPopover {
            active: panel.active
        }
    }

    Component {
        id: morePage

        PageSurface {
            MorePage {
                active: panel.active
                onPageRequested: (requestedPage) => panel.pageId = requestedPage
                onCollapseRequested: panel.closeNowRequested()
            }
        }
    }

    Component {
        id: chezmoiPage

        PageSurface {
            ChezmoiPage {
                active: panel.active
                onPageRequested: page => panel.pageId = page
                onCollapseRequested: panel.closeNowRequested()
            }
        }
    }

    Component {
        id: powerPage

        PageSurface {
            PowerPage {
                active: panel.active
                onActionChosen: panel.closeRequested()
            }
        }
    }
}
