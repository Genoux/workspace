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
    readonly property var hyprMonitor: Hyprland.monitorFor(screen)
    property string pageId: "home"
    property var motion: StyleIsland.closeMotion
    // The notification the pill has opened into. Set by syncAlert rather than
    // bound, so the motion is chosen before the shape starts moving.
    property var alertNotification: null
    readonly property bool alerting: alertNotification !== null
    // Whether the island has grown out of its strip, over the windows: then it
    // asks the compositor for a blur, of the windows behind it. Held until the
    // shape is back inside, where its own wallpaper is opaque, unless a
    // floating window sits there too (overWindow).
    readonly property bool openGlass: expanded || morph.height > StyleIsland.compactHeight + 1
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
    // Out past the window's edge. A blur region whose item is wholly off the
    // surface blurred the whole layer instead of nothing (Quickshell 0.3.2,
    // Hyprland 0.57.2): the island's blur covered the overview.
    // The arrival and the swap with the rail slide it out of sight the same
    // way, so they count too: missing them blurred the whole screen mid-swap.
    readonly property bool slidOut: overviewSlide + arrivalOffset >= morph.height + StyleIsland.edgeMargin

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

    // Whether a floating window is behind one of the island's surfaces, given
    // the window-level item it fills: tiled windows keep out of the strip, but
    // a floating one can be dragged anywhere. Not while locked: the lock
    // covers the windows.
    function overWindow(frame) {
        return !root.locked && Services.FloatingWindows.covers(root.screen, frame.x, wallpaperBackdrop.screenY + frame.y, frame.width, frame.height)
    }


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
        const next = !expanded && !locked && Services.Notifications.screen === screen && notifications.length > 0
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

    // Below its edge until the session's wallpaper is in, then slides up: shown
    // at once it popped in empty over a bare screen and filled in on view. The
    // side pills ride along, anchored to the island.
    readonly property real stowedOffset: StyleIsland.compactHeight + StyleIsland.edgeMargin + StyleIsland.shadowMargin
    property real arrivalOffset: stowedOffset

    // Swapped for the rail, the island leaves the way it came, and hands over
    // once it is out of sight; a toggle back on the way turns it around where
    // it is. One animation both ways: an arrival and a departure running at
    // once both wrote the offset every frame, and the island shook.
    function slide(leaving) {
        edgeSlide.stop();
        edgeSlide.to = leaving ? stowedOffset : 0;
        edgeSlide.easing.type = leaving ? StyleTokens.easeExit : StyleTokens.easeStandard;
        edgeSlide.start();
    }

    Component.onCompleted: slide(false)

    Connections {
        target: Services.SideRail

        function onVisibleChanged() {
            if (Services.SideRail.visible)
                root.collapse();
            root.slide(Services.SideRail.visible);
        }
    }

    NumberAnimation {
        id: edgeSlide

        target: root
        property: "arrivalOffset"
        duration: StyleIsland.arrivalDuration
        onFinished: {
            if (Services.SideRail.visible)
                Services.SideRail.departed("island");
        }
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
            if (targetScreen === root.screen)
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
            if (targetScreen === root.screen)
                root.toggleOn("power");

        }

        target: Services.PowerMenu
    }

    Connections {
        function onToggleRequested(targetScreen) {
            if (targetScreen === root.screen)
                root.toggleOn("notifications");

        }

        target: Services.NotificationCenter
    }

    Connections {
        function onToggleRequested(targetScreen) {
            if (targetScreen === root.screen)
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
        transform: Translate {
            x: root.shakeOffset
        }
        width: root.locked ? (root.lockDotCount > 0 ? StyleIsland.lockInputWidth(root.lockDotsWidth) : StyleIsland.compactHeight) : root.expanded ? expandedWidth : root.alerting ? alert.implicitWidth : compact.implicitWidth
        height: root.locked ? StyleIsland.compactHeight : root.expanded ? expandedHeight : root.alerting ? alert.implicitHeight : StyleIsland.compactHeight

        GlassSurface {
            id: surface

            anchors.fill: parent
            backdrop: wallpaperBackdrop
            backdropFrame: morph
            overWindow: root.overWindow(morph)
            backdropOpacity: 1 - Math.max(windowCover, Math.min(1, Math.max(0, (height - StyleIsland.compactHeight) / StyleIsland.backdropFadeRange)))
            // The tint follows the height rather than the open state: a timed fade
            // only starts once the island is back to compact, so the dark glass
            // visibly lingers and then swaps.
            depth: Math.min(1, Math.max(0, (height - StyleIsland.compactHeight) / StyleIsland.openTintRange))
            radius: Math.min(root.radiusCap, StyleIsland.compactRadius + Math.max(0, height - StyleIsland.compactHeight) / 2)
        }

        MouseArea {
            anchors.fill: parent
            enabled: !root.expanded && !root.alerting && !root.locked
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
        // curve.
        ClippingRectangle {
            anchors.fill: parent
            radius: surface.radius
            color: StyleTokens.transparent

            FocusScope {
                anchors.fill: parent
                Keys.onEscapePressed: root.collapse()

                Veil {
                    id: compactVeil

                    anchors.centerIn: parent
                    width: compact.implicitWidth
                    height: compact.implicitHeight
                    veil: root.expanded || root.alerting || root.locked ? 1 : 0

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
    // on hover and would otherwise shove the tray.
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
        veil: SystemTray.items.values.length > 0 && !root.companionsHidden ? 0 : 1

        Behavior on veil {
            NumberAnimation {
                duration: StyleIsland.companionFadeDuration
                easing.type: StyleIsland.veilEasing
            }
        }

        // Inset by the same distance on every side; the icons' control radius
        // then lands concentric with the pill.
        GlassSurface {
            id: trayPill

            backdrop: wallpaperBackdrop
            backdropFrame: trayVeil
            overWindow: root.overWindow(trayVeil)

            width: tray.width + height - tray.height
            height: StyleIsland.compactHeight
            radius: StyleIsland.compactRadius

            Widgets.SystemTray {
                id: tray

                anchors.centerIn: parent
                border.width: 0
                barWindow: root
            }
        }
    }

    // Laid out for the island's right flank, opening rightward; mirrored, it
    // takes the left flank, or the screen's right edge when spread, and opens
    // leftward, so it always opens away from what it is anchored to.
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
        veil: Services.CaptureState.recording && !root.companionsHidden ? 0 : 1

        Behavior on veil {
            NumberAnimation {
                duration: StyleIsland.companionFadeDuration
                easing.type: StyleIsland.veilEasing
            }
        }

        IslandRecording {
            id: recordingPill

            backdrop: wallpaperBackdrop
            backdropFrame: recordingVeil
            overWindow: root.overWindow(recordingVeil)
        }
    }

    // Last on the right flank, after the tray and the recording.
    Veil {
        id: agentVeil

        z: -1

        LayoutMirroring.enabled: StyleIsland.companionsSpread || StyleIsland.align === "right"
        anchors.left: recordingVeil.visible ? recordingVeil.right : trayVeil.visible ? trayVeil.right : StyleIsland.companionsSpread ? parent.left : morph.right
        anchors.leftMargin: StyleIsland.companionsSpread && !recordingVeil.visible && !trayVeil.visible ? StyleIsland.edgeMargin : StyleIsland.companionGap
        anchors.top: StyleIsland.atTop ? morph.top : undefined
        anchors.bottom: StyleIsland.atTop ? undefined : morph.bottom
        width: agentPill.width
        height: agentPill.height
        veil: Services.MachineAgent.working && !Services.MachineAgent.watched && !root.companionsHidden ? 0 : 1

        Behavior on veil {
            NumberAnimation {
                duration: StyleIsland.companionFadeDuration
                easing.type: StyleIsland.veilEasing
            }
        }

        IslandAgent {
            id: agentPill

            backdrop: wallpaperBackdrop
            backdropFrame: agentVeil
            overWindow: root.overWindow(agentVeil)
            onOpenRequested: root.open("agent")
        }
    }

    // The recording's mirror on the other flank, or at the screen's left edge
    // when spread. Only its placement mirrors: the dots inside must keep
    // counting up from the left.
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
        veil: root.companionsHidden ? 1 : 0

        Behavior on veil {
            NumberAnimation {
                duration: StyleIsland.companionFadeDuration
                easing.type: StyleIsland.veilEasing
            }
        }

        IslandWorkspaces {
            id: workspacesPill

            backdrop: wallpaperBackdrop
            backdropFrame: workspacesVeil
            overWindow: root.overWindow(workspacesVeil)

            hyprMonitor: root.hyprMonitor
        }
    }

    BackgroundEffect.blurRegion: Region {
        item: (root.openGlass || surface.windowCover > 0) && !root.slidOut ? morphBlur : null
        radius: StyleTokens.innerRadius(surface.radius, StyleTokens.borderWidth)

        Region {
            item: trayPill.windowCover > 0 && trayVeil.visible && !root.slidOut ? trayBlur : null
            radius: StyleTokens.innerRadius(trayPill.radius, StyleTokens.borderWidth)
        }

        Region {
            item: recordingPill.windowCover > 0 && recordingVeil.visible && !root.slidOut ? recordingBlur : null
            radius: StyleTokens.innerRadius(recordingPill.radius, StyleTokens.borderWidth)
        }

        Region {
            item: agentPill.windowCover > 0 && agentVeil.visible && !root.slidOut ? agentBlur : null
            radius: StyleTokens.innerRadius(agentPill.radius, StyleTokens.borderWidth)
        }

        Region {
            item: workspacesPill.windowCover > 0 && workspacesVeil.visible && !root.slidOut ? workspacesBlur : null
            radius: StyleTokens.innerRadius(workspacesPill.radius, StyleTokens.borderWidth)
        }
    }

    BlurInset {
        id: morphBlur
        target: morph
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
        id: agentBlur
        target: agentVeil
    }

    BlurInset {
        id: workspacesBlur
        target: workspacesVeil
    }

    // Never drawn itself: each pill's glass samples its own slice of it.
    WallpaperBackdrop {
        id: wallpaperBackdrop

        anchors.fill: parent
        visible: false
        screen: root.screen
        screenY: StyleIsland.atTop ? 0 : root.screen.height - root.height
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
            item: agentVeil.visible ? agentVeil : null
        }

        Region {
            item: workspacesVeil.visible ? workspacesVeil : null
        }
    }

}
