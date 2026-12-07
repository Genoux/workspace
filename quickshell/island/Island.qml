// One floating surface that is the time when idle, the time plus what is live
// when something is, a notification when one arrives, and every panel when
// clicked.

import QtQuick
import Quickshell
import Quickshell.Hyprland
import Quickshell.Services.SystemTray
import Quickshell.Wayland
import Quickshell.Widgets
import qs
import qs.bar.widgets as Widgets
import qs.components
import qs.config
import qs.lock
import qs.services as Services

// The window is sized for the largest expanded state and is otherwise empty;
// `mask` confines input to the surface, so the slack never swallows a click.
PanelWindow {
    id: root

    property bool expanded: false
    readonly property bool wide: Services.ShellLayout.wide
    // The shape the island is laid out in. It trails `wide`: the switch fades
    // the island out, swaps the layout while nothing is drawn, and fades it
    // back in, so no frame shows one shape resizing into the other.
    property bool wideLayout: Services.ShellLayout.wide
    property real presence: 1
    readonly property var hyprMonitor: Hyprland.monitorFor(screen)
    property string pageId: "home"
    property var motion: StyleIsland.closeMotion
    // The notification the pill has opened into. Set by syncAlert rather than
    // bound, so the motion is chosen before the shape starts moving.
    property var alertNotification: null
    readonly property bool alerting: alertNotification !== null
    // Whether the island draws on the open layer's live blur instead of its own
    // xray blur. Held until the shape is back inside the strip it reserves,
    // where both blurs see only the wallpaper, so the swap never shows.
    readonly property bool openGlass: expanded || morph.height > StyleIsland.compactHeight + 1
    // The two layers commit their frames independently, so switching both
    // regions at once left a frame with no blur at all. The incoming blur goes
    // on first and the outgoing one comes off a few frames later.
    property bool islandBlurOn: true
    property bool openBlurOn: false

    onOpenGlassChanged: {
        if (openGlass)
            openBlurOn = true;
        else
            islandBlurOn = true;
        blurHandover.restart();
    }

    Timer {
        id: blurHandover

        interval: StyleIsland.blurHandoverDelay
        onTriggered: {
            root.islandBlurOn = !root.openGlass;
            root.openBlurOn = root.openGlass;
        }
    }
    // Trails SessionLock.active through setLocked, so the motion is chosen
    // before the shape starts moving.
    property bool locked: false
    property real lockRaise: locked ? StyleIsland.lockRaise : 0
    // The side pills stay hidden until the compositor lock is released: they
    // sit under the lock's backdrop until its sweep is gone, so fading in on
    // unlock they finished unseen and appeared all at once.
    readonly property bool companionsHidden: locked || SessionLock.sessionLocked

    // The island sits above the overview (WlrLayer.Overlay), so it slides off
    // its edge during the opening zoom and back during the closing one. Set
    // from here rather than a Behavior whose duration depends on the
    // direction: the value updated before the duration, so a slide ran with
    // the other direction's duration.
    property real overviewSlide: 0

    Connections {
        target: Services.Overview

        function onVisibleChanged() {
            overviewSlideAnimation.stop();
            overviewSlideAnimation.to = Services.Overview.visible ? morph.height + StyleIsland.edgeMargin + StyleIsland.shadowMargin : 0;
            overviewSlideAnimation.duration = Services.Overview.visible ? StyleOverview.zoomOutDuration : StyleOverview.zoomInDuration;
            overviewSlideAnimation.start();
        }
    }

    NumberAnimation {
        id: overviewSlideAnimation

        target: root
        property: "overviewSlide"
        easing.type: Easing.BezierSpline
        easing.bezierCurve: StyleOverview.zoomCurve
    }

    // The overlay layer is above fullscreen windows too, which the default
    // top layer kept the island under, so it now steps aside for them itself.
    // Fullscreen only: Hyprland's maximize is fullscreen mode 1 and leaves the
    // island's strip uncovered. Never while locked: the lock draws through it.
    readonly property bool fullscreenBelow: !locked && (hyprMonitor?.activeWorkspace?.toplevels.values.some(toplevel => toplevel.lastIpcObject?.fullscreen === 2) ?? false)


    property real shakeOffset: 0
    readonly property int lockDotCount: locked ? SessionLock.inputLength : 0
    readonly property real lockDotsWidth: lockDotCount > 0 ? lockDotCount * StyleIsland.lockDotSize + (lockDotCount - 1) * StyleIsland.lockDotSpacing : 0
    readonly property color lockContentColor: SessionLock.context.showFailure ? StyleLock.failureColor : Colors.base05
    // The island's outline on screen, for the lock surface to leave uncovered.
    readonly property var lockHole: ({
        "x": morph.x + shakeOffset,
        "y": (StyleIsland.atTop || !screen ? 0 : screen.height - height) + morph.y,
        "width": morph.width,
        "height": morph.height,
        "radius": surface.radius
    })

    onLockHoleChanged: {
        if (SessionLock.sessionLocked)
            SessionLock.setIslandShape(screen, lockHole);
    }

    Behavior on lockRaise {
        SequentialAnimation {
            PauseAnimation {
                duration: root.motion.shapePause
            }

            NumberAnimation {
                duration: root.motion.shapeDuration
                easing.type: root.motion.shapeEasing
                easing.overshoot: StyleIsland.morphOvershoot
            }
        }
    }
    // The largest corner the shape may have. The cap eases between states, and
    // under it the corner grows with the animated height from the pill's, so
    // it follows the morph rather than lagging it through a Behavior.
    property real radiusCap: expanded ? StyleIsland.expandedRadius : StyleIsland.alertRadius

    Behavior on radiusCap {
        SequentialAnimation {
            PauseAnimation {
                duration: root.motion.shapePause
            }

            NumberAnimation {
                duration: StyleIsland.resizeDuration
                easing.type: StyleIsland.plainEasing
            }
        }
    }
    readonly property bool wantsKeyboard: expanded && !!expandedLoader.item && expandedLoader.item.wantsKeyboard

    // The motion set is chosen before `expanded` flips; see StyleIsland.
    function open(targetPageId = "home") {
        if (locked)
            return;

        motion = expanded ? StyleIsland.restingMotion : StyleIsland.openMotion;
        pageId = targetPageId;
        expanded = true;
    }

    function collapse() {
        motion = StyleIsland.closeMotion;
        expanded = false;
    }

    function collapseNow() {
        motion = StyleIsland.instantMotion;
        expanded = false;
    }

    // An open panel or a notification gives way at once: the lock is coming
    // and only the pill-to-circle close should be seen. What arrives while
    // locked waits for the next notification to show.
    function setLocked(value) {
        if (locked === value)
            return;

        if (value && expanded)
            collapseNow();

        motion = value ? StyleIsland.lockMotion : StyleIsland.unlockMotion;
        alertNotification = null;
        locked = value;
    }

    // The newest notification, while the island is a resting pill on the screen
    // it arrived on. An open panel is not interrupted; what arrived meanwhile
    // shows once it closes.
    function syncAlert() {
        const notifications = Services.Notifications.notifications;
        const next = Services.ShellLayout.islandAlerts && !expanded && !locked && Services.Notifications.screen === screen && notifications.length > 0
            ? notifications[notifications.length - 1]
            : null;
        if (next === alertNotification)
            return;

        if (!expanded)
            motion = next ? (alerting ? StyleIsland.restingMotion : StyleIsland.openMotion) : StyleIsland.closeMotion;
        alertNotification = next;
    }

    function toggleOn(targetPageId) {
        if (expanded && pageId === targetPageId)
            collapse();
        else
            open(targetPageId);
    }

    onExpandedChanged: syncAlert()

    Connections {
        function onNotificationsChanged() {
            root.syncAlert();
        }

        target: Services.Notifications
    }

    Connections {
        function onIslandAlertsChanged() {
            root.syncAlert();
        }

        target: Services.ShellLayout
    }

    // Below its edge until the session's wallpaper is in, then slides up: shown
    // at once it popped in empty over a bare screen and filled in on view. The
    // side pills ride along, anchored to the island.
    property real arrivalOffset: StyleIsland.compactHeight + StyleIsland.edgeMargin + StyleIsland.shadowMargin

    NumberAnimation on arrivalOffset {
        to: 0
        duration: StyleIsland.arrivalDuration
        easing.type: StyleTokens.easeStandard
    }

    Connections {
        function onActiveChanged() {
            root.setLocked(SessionLock.active);
        }

        function onSessionLockedChanged() {
            if (SessionLock.sessionLocked)
                SessionLock.setIslandShape(root.screen, root.lockHole);
        }

        target: SessionLock
    }

    Connections {
        function onFailed() {
            lockShake.restart();
        }

        target: SessionLock.context
    }

    SequentialAnimation {
        id: lockShake

        NumberAnimation {
            target: root
            property: "shakeOffset"
            to: StyleLock.failureShakeDistance
            duration: StyleLock.failureShakeStep
            easing.type: Easing.OutSine
        }

        NumberAnimation {
            target: root
            property: "shakeOffset"
            to: -StyleLock.failureShakeDistance
            duration: StyleLock.failureShakeStep * 2
            easing.type: Easing.InOutSine
        }

        NumberAnimation {
            target: root
            property: "shakeOffset"
            to: StyleLock.failureShakeDistance / 2
            duration: StyleLock.failureShakeStep * 2
            easing.type: Easing.InOutSine
        }

        NumberAnimation {
            target: root
            property: "shakeOffset"
            to: 0
            duration: StyleLock.failureShakeStep
            easing.type: Easing.InSine
        }
    }

    onWideChanged: layoutSwap.restart()
    // Breaks the initial binding without changing the value. Left live, it
    // follows ShellLayout a hop ahead of onWideChanged and swaps the layout
    // before the island has faded out.
    Component.onCompleted: wideLayout = wide

    SequentialAnimation {
        id: layoutSwap

        NumberAnimation {
            target: root
            property: "presence"
            to: 0
            duration: StyleIsland.layoutFadeDuration
            easing.type: StyleIsland.veilEasing
        }

        // An open panel closes here too, unseen, rather than resizing into
        // the bar on screen.
        ScriptAction {
            script: {
                root.collapseNow();
                root.wideLayout = root.wide;
            }
        }

        NumberAnimation {
            target: root
            property: "presence"
            to: 1
            duration: StyleIsland.layoutFadeDuration
            easing.type: StyleIsland.veilEasing
        }

        ScriptAction {
            script: {
                if (!root.expanded && !root.alerting)
                    root.motion = StyleIsland.closeMotion;
            }
        }
    }
    color: StyleTokens.transparent
    exclusionMode: ExclusionMode.Normal
    exclusiveZone: StyleIsland.reservedHeight
    implicitHeight: Math.min(StyleIsland.expandedMaxHeight + StyleIsland.edgeMargin + StyleIsland.shadowMargin, screen ? screen.height : Number.MAX_VALUE)
    // Spans the screen and is masked to the surface, so the island can sit at
    // any alignment without the window moving, and the edge it reserves is the
    // one it is anchored to.
    anchors.left: true
    anchors.right: true
    anchors.top: StyleIsland.atTop
    anchors.bottom: !StyleIsland.atTop
    // Its own namespace so Hyprland skips the open/close animation, which would
    // fight the morph.
    WlrLayershell.namespace: "quickshell-island"
    WlrLayershell.layer: WlrLayer.Overlay
    visible: !root.fullscreenBelow
    // Only a page with a text field takes the keyboard; a display page leaves
    // typing with the focused window.
    WlrLayershell.keyboardFocus: root.wantsKeyboard ? WlrKeyboardFocus.OnDemand : WlrKeyboardFocus.None

    Connections {
        function onPageRequested(requestedPage, targetScreen, toggle) {
            if (targetScreen !== root.screen)
                return ;

            if (toggle)
                root.toggleOn(requestedPage);
            else
                root.open(requestedPage);
        }

        function onCloseRequested() {
            root.collapse();
        }

        target: Services.ShellLayout
    }

    Connections {
        function onToggleRequested(targetScreen) {
            if (targetScreen === root.screen && !root.wide)
                root.toggleOn("clipboard");

        }

        function onCopied() {
            if (root.expanded)
                root.collapse();

        }

        target: Services.ClipboardHistory
    }

    Connections {
        function onToggleRequested(targetScreen) {
            if (targetScreen === root.screen && !root.wide)
                root.toggleOn("power");

        }

        target: Services.PowerMenu
    }

    Connections {
        function onToggleRequested(targetScreen) {
            if (targetScreen === root.screen && !root.wide)
                root.toggleOn("notifications");

        }

        target: Services.NotificationCenter
    }

    Connections {
        function onToggleRequested(targetScreen) {
            if (targetScreen === root.screen && !root.wide)
                root.toggleOn("updates");

        }

        target: Services.Updates
    }

    HyprlandFocusGrab {
        active: root.expanded
        windows: [root].concat(Services.PopoverCoordinator.grabPassthroughWindows)
        onCleared: root.collapse()
    }

    Item {
        id: morph

        readonly property real expandedWidth: expandedLoader.item ? expandedLoader.item.implicitWidth : StyleIsland.pageWidth
        readonly property real expandedHeight: Math.min(root.height - StyleIsland.edgeMargin - StyleIsland.shadowMargin, expandedLoader.item ? expandedLoader.item.implicitHeight : StyleIsland.compactHeight)

        anchors.top: StyleIsland.atTop ? parent.top : undefined
        anchors.bottom: StyleIsland.atTop ? undefined : parent.bottom
        anchors.topMargin: StyleIsland.edgeMargin + root.lockRaise - root.overviewSlide - root.arrivalOffset
        anchors.bottomMargin: StyleIsland.edgeMargin + root.lockRaise - root.overviewSlide - root.arrivalOffset
        anchors.horizontalCenter: StyleIsland.align === "center" ? parent.horizontalCenter : undefined
        anchors.left: StyleIsland.align === "left" ? parent.left : undefined
        anchors.right: StyleIsland.align === "right" ? parent.right : undefined
        anchors.leftMargin: StyleIsland.edgeMargin
        anchors.rightMargin: StyleIsland.edgeMargin
        opacity: root.presence
        transform: Translate {
            x: root.shakeOffset
        }
        width: root.locked ? (root.lockDotCount > 0 ? StyleIsland.lockInputWidth(root.lockDotsWidth) : StyleIsland.compactHeight) : root.expanded ? expandedWidth : root.alerting ? alert.implicitWidth : root.wideLayout ? root.width - StyleIsland.edgeMargin * 2 : compact.implicitWidth
        height: root.locked ? StyleIsland.compactHeight : root.expanded ? expandedHeight : root.alerting ? alert.implicitHeight : (root.wideLayout ? StyleIsland.wideHeight : StyleIsland.compactHeight)

        // The wide bar has no glass of its own.
        GlassSurface {
            id: surface

            anchors.fill: parent
            visible: !root.wideLayout || root.expanded || root.locked
            overWallpaper: true
            // The tint follows the height rather than the open state: a timed fade
            // only starts once the island is back to compact, so the dark glass
            // visibly lingers and then swaps.
            readonly property real depth: Math.min(1, Math.max(0, (height - StyleIsland.compactHeight) / StyleIsland.openTintRange))
            color: Qt.rgba(StyleOverlay.card.r + (StyleOverlay.cardOpen.r - StyleOverlay.card.r) * depth, StyleOverlay.card.g + (StyleOverlay.cardOpen.g - StyleOverlay.card.g) * depth, StyleOverlay.card.b + (StyleOverlay.cardOpen.b - StyleOverlay.card.b) * depth, StyleOverlay.card.a + (StyleOverlay.cardOpen.a - StyleOverlay.card.a) * depth)
            radius: Math.min(root.radiusCap, StyleIsland.compactRadius + Math.max(0, height - StyleIsland.compactHeight) / 2)
        }

        MouseArea {
            anchors.fill: parent
            enabled: !root.expanded && !root.wide && !root.alerting && !root.locked
            acceptedButtons: Qt.LeftButton | Qt.MiddleButton
            cursorShape: Qt.PointingHandCursor
            onClicked: (mouse) => {
                if (mouse.button === Qt.MiddleButton)
                    Services.MediaPlayers.togglePlayback();
                else
                    root.open();
            }
        }

        WheelHandler {
            enabled: !root.expanded && !root.alerting && !root.locked
            onWheel: (event) => {
                return Services.AudioState.stepSinkVolume(Math.sign(event.angleDelta.y));
            }
        }

        // Clips to the glass's own rounded shape, not its bounding box: mid-morph
        // the veiled content, and its blur, spilled into the corners outside the
        // curve. The wide bar has no glass and needs no rounding.
        ClippingRectangle {
            anchors.fill: parent
            radius: surface.visible ? surface.radius : 0
            color: StyleTokens.transparent

            FocusScope {
                anchors.fill: parent
                Keys.onEscapePressed: root.collapse()

                // Dismisses an open popover when the bare bar is clicked. The focus
                // grab treats the bar as inside the grab so its other buttons keep
                // working, which leaves bar clicks unable to dismiss anything.
                // Declared first so it sits below the widgets: an interactive one
                // consumes its own click. Dismissing on `clicked`, not `pressed`:
                // hiding a popover mid-press releases its grab while the pointer is
                // down, which cancels the press and swallows the click.
                MouseArea {
                    anchors.fill: parent
                    // Hidden rather than disabled: a disabled MouseArea still owns the
                    // cursor over its area, and this one covers the pill (Qt 6.11).
                    visible: root.wide
                    acceptedButtons: Qt.AllButtons
                    onClicked: Services.PopoverCoordinator.closeCurrent()
                }

                Veil {
                    id: barVeil

                    anchors.left: parent.left
                    anchors.leftMargin: StyleIsland.wideInset
                    anchors.verticalCenter: parent.verticalCenter
                    width: barLoader.item ? barLoader.item.implicitWidth : 0
                    height: barLoader.item ? barLoader.item.implicitHeight : 0
                    veil: root.wideLayout && !root.expanded && !root.locked ? 0 : 1

                    Loader {
                        id: barLoader

                        // Built from the moment the bar is asked for, off the main thread,
                        // so it is ready by the time the pill has gone.
                        active: root.wide || barVeil.visible
                        asynchronous: true

                        sourceComponent: Row {
                            spacing: StyleIsland.wideSpacing

                            Widgets.Workspaces {
                                anchors.verticalCenter: parent.verticalCenter
                                hyprMonitor: root.hyprMonitor
                            }

                            Widgets.SystemTray {
                                anchors.verticalCenter: parent.verticalCenter
                                barWindow: root
                            }
                        }
                    }
                }

                Veil {
                    anchors.centerIn: parent
                    width: windowTitle.implicitWidth
                    height: windowTitle.implicitHeight
                    veil: barVeil.veil

                    Widgets.WindowTitle {
                        id: windowTitle

                        hyprMonitor: root.hyprMonitor
                    }
                }

                // Each widget opens its popover over its own button rather than
                // expanding the island.
                Veil {
                    id: controlsVeil

                    anchors.right: parent.right
                    anchors.rightMargin: StyleIsland.wideInset
                    anchors.verticalCenter: parent.verticalCenter
                    width: controlsLoader.item ? controlsLoader.item.implicitWidth : 0
                    height: controlsLoader.item ? controlsLoader.item.implicitHeight : 0
                    veil: barVeil.veil

                    Loader {
                        id: controlsLoader

                        active: root.wide || controlsVeil.visible
                        asynchronous: true

                        sourceComponent: Row {
                            spacing: StyleIsland.wideSpacing

                            Widgets.MediaPlayer {
                                anchors.verticalCenter: parent.verticalCenter
                            }

                            // One run of peers with the clock in it, so the icons and
                            // the time share a size, a rhythm and one travelling
                            // hover fill.
                            HoverRow {
                                anchors.verticalCenter: parent.verticalCenter
                                spacing: StyleIsland.wideSpacing

                                Widgets.Launcher {
                                    screen: root.screen
                                }

                                Widgets.Volume {
                                    barWindow: root
                                }

                                Widgets.Network {
                                    barWindow: root
                                }

                                Widgets.Bluetooth {
                                    barWindow: root
                                }

                                Widgets.Clipboard {
                                    barWindow: root
                                }

                                Widgets.Capture {
                                    screen: root.screen
                                    barWindow: root
                                }

                                Widgets.NotificationBell {
                                    barWindow: root
                                }

                                Widgets.Keyboard {
                                }

                                Widgets.Battery {
                                }

                                Widgets.Clock {
                                    barWindow: root
                                }

                                Widgets.Updates {
                                    barWindow: root
                                }

                                Widgets.MoreMenu {
                                    barWindow: root
                                }
                            }
                        }
                    }
                }

                Veil {
                    id: compactVeil

                    anchors.centerIn: parent
                    width: compact.implicitWidth
                    height: compact.implicitHeight
                    veil: root.expanded || root.wideLayout || root.alerting || root.locked ? 1 : 0

                    IslandCompact {
                        id: compact
                    }

                    Behavior on veil {
                        SequentialAnimation {
                            PauseAnimation {
                                duration: root.motion.compactPause
                            }

                            NumberAnimation {
                                duration: root.motion.compactDuration
                                easing.type: StyleIsland.veilEasing
                            }

                        }

                    }

                }

                // Locked, the island is the lock's face: the padlock, and the
                // password dots growing from the centre as they are typed. The
                // keyboard is held by the lock surface (LockSurface.qml).
                Veil {
                    anchors.centerIn: parent
                    width: lockGlyph.implicitWidth
                    height: lockGlyph.implicitHeight
                    veil: root.locked && root.lockDotCount === 0 ? 0 : 1

                    Text {
                        id: lockGlyph

                        text: StyleIsland.lockGlyph
                        font.family: StyleIsland.lockGlyphFont
                        font.pixelSize: StyleIsland.lockGlyphSize
                        color: root.lockContentColor
                    }

                    Behavior on veil {
                        NumberAnimation {
                            duration: StyleIsland.lockContentFadeDuration
                            easing.type: StyleIsland.veilEasing
                        }

                    }

                }

                Item {
                    anchors.fill: parent
                    anchors.leftMargin: StyleIsland.compactPaddingH
                    anchors.rightMargin: StyleIsland.compactPaddingH
                    clip: true
                    opacity: root.lockDotCount > 0 ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: StyleIsland.lockContentFadeDuration
                            easing.type: StyleIsland.veilEasing
                        }

                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        // Centred, so the field opens from the middle; past the
                        // cap, the newest dots stay in view.
                        x: width <= parent.width ? (parent.width - width) / 2 : parent.width - width
                        spacing: StyleIsland.lockDotSpacing

                        Repeater {
                            model: root.lockDotCount

                            Rectangle {
                                width: StyleIsland.lockDotSize
                                height: StyleIsland.lockDotSize
                                radius: width / 2
                                color: root.lockContentColor
                            }

                        }

                    }

                }

                Veil {
                    id: alertVeil

                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: StyleIsland.atTop ? parent.top : undefined
                    anchors.bottom: StyleIsland.atTop ? undefined : parent.bottom
                    width: alert.implicitWidth
                    height: alert.implicitHeight
                    blurMax: StyleIsland.alertBlurMax
                    veil: root.alerting ? 0 : 1

                    IslandAlert {
                        id: alert

                        notification: root.alertNotification
                    }

                    Behavior on veil {
                        SequentialAnimation {
                            PauseAnimation {
                                duration: root.motion.expandedPause
                            }

                            NumberAnimation {
                                duration: root.motion.expandedDuration
                                easing.type: StyleIsland.veilEasing
                            }

                        }

                    }

                }

                Veil {
                    id: expandedVeil

                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.top: StyleIsland.atTop ? parent.top : undefined
                    anchors.bottom: StyleIsland.atTop ? undefined : parent.bottom
                    width: expandedLoader.item ? expandedLoader.item.width : 0
                    // The surface's animated height, not the page's: the dock is
                    // anchored to the bottom of this, so it rides the glass edge
                    // through a resize instead of jumping to where it will end up.
                    height: morph.height
                    veil: root.expanded ? 0 : 1

                    Loader {
                        id: expandedLoader

                        // Built once and kept: rebuilt on every open, the page
                        // started from no height and reloaded its art, so the
                        // shape resized twice and the cover faded in again.
                        height: parent.height

                        sourceComponent: IslandExpanded {
                            active: root.expanded
                            pageId: root.pageId
                            onPageSelected: (selectedPage) => root.pageId = selectedPage
                            onCollapseRequested: root.collapse()
                            onCollapseNowRequested: root.collapseNow()
                        }

                    }

                    Behavior on veil {
                        SequentialAnimation {
                            PauseAnimation {
                                duration: root.motion.expandedPause
                            }

                            NumberAnimation {
                                duration: root.motion.expandedDuration
                                easing.type: StyleIsland.veilEasing
                            }

                        }

                    }

                }

            }
        }

        Behavior on width {
            SequentialAnimation {
                PauseAnimation {
                    duration: root.motion.shapePause
                }

                NumberAnimation {
                    duration: root.motion.shapeDuration
                    easing.type: root.motion.shapeEasing
                    easing.overshoot: StyleIsland.morphOvershoot
                }
            }

        }

        Behavior on height {
            SequentialAnimation {
                // Only the opening overshoots; from here on the island resizes
                // with a plain ease-out, as a page change would otherwise dip.
                onRunningChanged: {
                    if (!running && root.expanded)
                        root.motion = StyleIsland.restingMotion;
                }

                PauseAnimation {
                    duration: root.motion.shapePause
                }

                NumberAnimation {
                    duration: root.motion.shapeDuration
                    easing.type: root.motion.shapeEasing
                    easing.overshoot: StyleIsland.morphOvershoot
                }
            }

        }

    }

    // Placed like the recording, which rides outside it: the recording widens
    // on hover and would otherwise shove the tray. The wide bar has its own.
    // Gated on the service, not the widget's own `visible`, which reads false
    // whenever this veil is hidden and so could never bring it back.
    Veil {
        id: trayVeil

        z: -1

        LayoutMirroring.enabled: StyleIsland.companionsSpread || StyleIsland.align === "right"
        anchors.left: StyleIsland.companionsSpread ? parent.left : morph.right
        anchors.leftMargin: StyleIsland.companionsSpread ? StyleIsland.edgeMargin : StyleIsland.companionGap
        anchors.top: StyleIsland.atTop ? morph.top : undefined
        anchors.bottom: StyleIsland.atTop ? undefined : morph.bottom
        width: trayPill.width
        height: trayPill.height
        veil: SystemTray.items.values.length > 0 && !root.wideLayout && !root.companionsHidden ? 0 : 1

        Behavior on veil {
            NumberAnimation {
                duration: StyleIsland.layoutFadeDuration
                easing.type: StyleIsland.veilEasing
            }
        }

        // Inset by the same distance on every side, so the icons' hover fill
        // stays concentric with the pill.
        GlassSurface {
            id: trayPill

            overWallpaper: true

            width: tray.width + height - tray.height
            height: StyleIsland.compactHeight
            radius: StyleIsland.compactRadius

            Widgets.SystemTray {
                id: tray

                anchors.centerIn: parent
                border.width: 0
                barWindow: root
                buttonRadius: trayPill.radius - (trayPill.height - height) / 2
            }
        }
    }

    // Laid out for the island's right flank, opening rightward; mirrored, it
    // takes the left flank, or the screen's right edge when spread, and opens
    // leftward, so it always opens away from what it is anchored to.
    // The wide bar carries the recording in its own capture button instead.
    Veil {
        id: recordingVeil

        z: -1

        LayoutMirroring.enabled: StyleIsland.companionsSpread || StyleIsland.align === "right"
        LayoutMirroring.childrenInherit: true
        anchors.left: trayVeil.visible ? trayVeil.right : StyleIsland.companionsSpread ? parent.left : morph.right
        anchors.leftMargin: StyleIsland.companionsSpread && !trayVeil.visible ? StyleIsland.edgeMargin : StyleIsland.companionGap
        anchors.top: StyleIsland.atTop ? morph.top : undefined
        anchors.bottom: StyleIsland.atTop ? undefined : morph.bottom
        width: recordingPill.width
        height: recordingPill.height
        veil: Services.CaptureState.recording && !root.wideLayout && !root.companionsHidden ? 0 : 1

        Behavior on veil {
            NumberAnimation {
                duration: StyleIsland.layoutFadeDuration
                easing.type: StyleIsland.veilEasing
            }
        }

        IslandRecording {
            id: recordingPill
        }
    }

    // The recording's mirror on the other flank, or at the screen's left edge
    // when spread. Only its placement mirrors: the dots inside must keep
    // counting up from the left. The wide bar has its own.
    // ponytail: grouped beside a left-aligned island, both companions land on
    // the right, on top of each other; stack them if that alignment is used.
    Veil {
        id: workspacesVeil

        z: -1

        LayoutMirroring.enabled: StyleIsland.companionsSpread || StyleIsland.align === "left"
        anchors.right: StyleIsland.companionsSpread ? parent.right : morph.left
        anchors.rightMargin: StyleIsland.companionsSpread ? StyleIsland.edgeMargin : StyleIsland.companionGap
        anchors.top: StyleIsland.atTop ? morph.top : undefined
        anchors.bottom: StyleIsland.atTop ? undefined : morph.bottom
        width: workspacesPill.width
        height: workspacesPill.height
        veil: root.wideLayout || root.companionsHidden ? 1 : 0

        Behavior on veil {
            NumberAnimation {
                duration: StyleIsland.layoutFadeDuration
                easing.type: StyleIsland.veilEasing
            }
        }

        IslandWorkspaces {
            id: workspacesPill

            hyprMonitor: root.hyprMonitor
        }
    }

    // The mask's shapes, rounded like the glass drawn in them. The moving items
    // carry the regions, not the glass inside them, because a region follows
    // its own item's geometry and not its parents'.
    BackgroundEffect.blurRegion: Region {
        item: surface.visible && root.islandBlurOn ? morphBlur : null
        radius: (root.openGlass ? StyleIsland.compactRadius : surface.radius) - StyleTokens.borderWidth

        Region {
            item: trayVeil.visible ? trayBlur : null
            radius: trayPill.radius - StyleTokens.borderWidth
        }

        Region {
            item: recordingVeil.visible ? recordingBlur : null
            radius: recordingPill.radius - StyleTokens.borderWidth
        }

        Region {
            item: workspacesVeil.visible ? workspacesBlur : null
            radius: workspacesPill.radius - StyleTokens.borderWidth
        }
    }

    // While the open blur takes over, the xray region keeps to the pill's own
    // strip, where it sees the same wallpaper the live blur does. Followed up
    // the growing shape, it painted the wallpaper over the windows above for
    // the length of the handover: a flash of wallpaper colour on every open.
    Item {
        id: restingShape

        x: morph.x
        width: morph.width
        height: root.openGlass ? Math.min(morph.height, StyleIsland.compactHeight) : morph.height
        y: StyleIsland.atTop ? morph.y : morph.y + morph.height - height
    }

    BlurInset {
        id: morphBlur
        target: restingShape
    }

    // The open island blurs the windows behind it, not only the wallpaper.
    // Hyprland binds layer rules when a surface maps, so this layer's xray
    // cannot be switched off on open; the open glass is drawn on a layer of its
    // own beneath, with the island's fill cleared so it shows through.
    PanelWindow {
        screen: root.screen
        visible: root.visible
        color: StyleTokens.transparent
        exclusionMode: ExclusionMode.Ignore
        implicitHeight: root.implicitHeight
        anchors.left: true
        anchors.right: true
        anchors.top: StyleIsland.atTop
        anchors.bottom: !StyleIsland.atTop
        WlrLayershell.namespace: "quickshell-island-open"
        WlrLayershell.layer: WlrLayer.Top
        mask: Region {}
        BackgroundEffect.blurRegion: Region {
            item: root.openBlurOn ? openBlur : null
            radius: surface.radius - StyleTokens.borderWidth
        }

        // Only a shape for the region: the island's own fill, drawn above,
        // tints the blur in both states, so the handover never changes it.
        Item {
            id: openShape

            x: morph.x
            y: morph.y
            width: morph.width
            height: morph.height
        }

        BlurInset {
            id: openBlur
            target: openShape
        }
    }

    BlurInset {
        id: trayBlur
        target: trayVeil
    }

    BlurInset {
        id: recordingBlur
        target: recordingVeil
    }

    BlurInset {
        id: workspacesBlur
        target: workspacesVeil
    }

    mask: Region {
        item: morph

        Region {
            item: trayVeil.visible ? trayVeil : null
        }

        Region {
            item: recordingVeil.visible ? recordingVeil : null
        }

        Region {
            item: workspacesVeil.visible ? workspacesVeil : null
        }
    }

}
