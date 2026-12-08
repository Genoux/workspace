import QtQuick
import Quickshell.Wayland
import qs.components
import qs.config
import qs.services as Services

// One window, captured through hyprland_toplevel_export. Display only: the
// overview window owns all pointer input and hit-tests windows itself.
//
// Only the workspace the overview opened from stays live; the
// rest are one snapshot per opening. Live captures of every window had
// Hyprland re-render hidden ones too, on each of its frames, and stuttered.
//
// A capture ends for good when a frame fails ("Ending recording due to
// screencopy failure", qs 0.3.2), which every resize does, and it loses its
// picture as it ends. A new one holds nothing until the app has redrawn at
// its new size. So the last good frame is kept as a snapshot and shown while
// a replacement waits for its first frame, as the desktop keeps drawing a
// resized window's last buffer; the app icon shows only for a window never
// captured.
Item {
    id: root

    required property var toplevel
    required property bool live
    // While a drop re-tiles this window's workspace: the frame taken just
    // before it stays on screen, unchanged, while the app redraws at its new
    // size underneath, then gives way to the settled capture in one frame.
    // Showing each intermediate capture as it landed flickered.
    required property bool hold

    // Which capture is on screen; the other is the replacement in flight.
    property int front: 0
    property int attempts: 0
    // True while a replacement is being captured; cleared when it lands.
    property bool replacing: false
    // A last good frame is held in lastFrame.
    property bool hasSnapshot: false
    // What lastFrame was taken from, pinned until the next snapshot: a
    // changing source or size would re-render it from a capture since ended.
    property var snapshotSource: null
    property size snapshotSize: Qt.size(0, 0)
    // The window's box when the snapshot was taken; it is drawn at that size.
    property size snapshotBox: Qt.size(0, 0)
    // A hold ends early for a window whose app has redrawn at its new size:
    // a fresh capture whose buffer has the proportions of the window's box.
    // Its in-between frames (966, then 954, then 953 wide) differ by under 1%.
    readonly property size bufferSize: root.captures[root.front].item?.sourceSize ?? Qt.size(0, 0)
    // Only a capture that landed after the hold began can show the new size.
    property bool recapturedInHold: false
    readonly property bool settled: root.recapturedInHold && root.fresh && root.bufferSize.height > 0 && root.height > 0
        && Math.abs(root.bufferSize.width / root.bufferSize.height - root.width / root.height) < StyleOverview.settledAspectTolerance
    readonly property bool showHeld: root.hasSnapshot && ((root.hold && !root.settled) || !root.hasContent)

    function takeSnapshot() {
        if (!hasContent)
            return
        snapshotSource = root.captures[root.front]
        snapshotSize = root.captures[root.front].item.sourceSize
        snapshotBox = Qt.size(root.width, root.height)
        lastFrame.scheduleUpdate()
        hasSnapshot = true
    }

    // A capture's buffer size can arrive after its first frame, so settling is
    // often only known a moment after promote; snapshot it then as well.
    onSettledChanged: {
        if (settled)
            takeSnapshot()
    }

    onHoldChanged: {
        recapturedInHold = false
        if (hold)
            takeSnapshot()
    }

    readonly property var captures: [firstCapture, secondCapture]
    readonly property bool hasContent: root.captures[root.front].item?.hasContent ?? false
    // A replacement that has a frame proves the picture is current.
    readonly property bool fresh: root.hasContent && !root.replacing

    function restartBack() {
        const back = root.captures[1 - root.front]
        back.active = false
        back.active = true
    }

    // Starts a new capture behind the current one and keeps restarting it
    // until it lands: a capture that fails before its first frame never had
    // a picture to lose, so nothing else would report it.
    function refresh() {
        replacing = true
        attempts = 0
        restartBack()
        recapture.restart()
    }

    // Re-captures in place where the current capture is still alive.
    function update() {
        if (hasContent)
            root.captures[root.front].item.captureFrame()
        else
            refresh()
    }

    function promote(index) {
        const previous = root.captures[root.front]
        recapture.stop()
        root.front = index
        root.replacing = false
        if (previous !== root.captures[index])
            previous.active = false
        if (root.hold)
            root.recapturedInHold = true
        // Once released, a hold keeps the held frame current too: the app's
        // last steps each end a capture, and the gap must show the latest
        // frame, not jump back to the squeezed one from before the drop.
        if (!root.hold || root.settled)
            root.takeSnapshot()
    }

    function failed() {
        if (!root.replacing)
            refresh()
    }

    // A window that opens while the overview is up is captured before it has
    // drawn anything, and that first capture never lands; without a picture
    // to lose, nothing reports it. So a new preview runs the watchdog too,
    // until any capture lands (promote stops it).
    Component.onCompleted: {
        replacing = true
        recapture.restart()
    }

    // Opaque underneath, so a buffer with a transparent background reads solid
    // as it does over the compositor's blur, not as a hole onto the wallpaper.
    // Square: a ClippingRectangle for Hyprland's corner radius renders its
    // content offscreen at the preview's own size, and the zoom scaled that
    // up 4x, blurring the full-resolution capture where it meets the screen.
    Rectangle {
        anchors.fill: parent
        color: StyleOverview.windowUnderlay
    }


    // The last good frame, re-taken whenever a capture lands outside a hold.
    // Not live, so it keeps its picture after the capture it was taken from
    // has ended; sized to that capture's buffer so it is as sharp full screen.
    // Drawn over the captures while held and swapped out in one frame, as
    // Hyprland swaps in a resized window's new buffer. A crossfade showed the
    // squeezed old layout and the reflowed new one at once, ghosting the app.
    //
    // Cropped, not stretched: drawn at the size it was taken and clipped to
    // the window's new box from the top-left, so a resizing window looks cut
    // off while the app redraws, not squeezed out of shape.
    Item {
        anchors.fill: parent
        z: 1.5
        clip: true
        // Opacity, not visible: an invisible ShaderEffectSource is not
        // rendered, so a snapshot scheduled while hidden would never be taken.
        opacity: root.showHeld ? 1 : 0

        ShaderEffectSource {
            id: lastFrame

            width: root.snapshotBox.width
            height: root.snapshotBox.height
            sourceItem: root.snapshotSource
            live: false
            textureSize: root.snapshotSize
            // Shrunk as far as the captures it stands in for.
            mipmap: true
        }
    }

    // Two identical captures; only the front one is drawn, and not while the
    // held frame is up. Hidden ones are fully transparent rather than
    // underneath: a translucent app lets whatever is beneath show through,
    // a double exposure. Captures were measured
    // to keep arriving at opacity 0. Full resolution, not the thumbnail's:
    // the zoom ends with the capture filling the screen in place of the
    // real window.
    Component {
        id: captureComponent

        // Drawn through a layer: on its own the view writes the app's alpha
        // straight to the window instead of blending over the underlay, so a
        // translucent app (measured: 40% at orca's sidebar) let the desktop
        // behind the overview show through. The layer is blended like any
        // item. Sized to the buffer, not the item, or the zoom scales a
        // quarter-size texture up 4x at the very frame it meets the screen.
        // Smooth and mipmapped, as the grid shows it at a quarter of that:
        // a layer samples nearest by default, which aliases a texture shrunk
        // so far, and the aliasing changes with every frame of the zoom.
        ScreencopyView {
            captureSource: root.toplevel.wayland
            live: root.live
            layer.enabled: true
            layer.textureSize: sourceSize
            layer.smooth: true
            layer.mipmap: true
        }
    }

    Loader {
        id: firstCapture

        anchors.fill: parent
        opacity: root.front === 0 && !root.showHeld ? 1 : 0
        sourceComponent: captureComponent

        Connections {
            target: firstCapture.item

            // qs 0.3.2 never emits `stopped` when a frame fails; the capture
            // just loses its picture, so losing it is the failure signal.
            function onHasContentChanged() {
                if (firstCapture.item.hasContent)
                    root.promote(0)
                else if (root.front === 0)
                    root.failed()
            }
        }
    }

    Loader {
        id: secondCapture

        anchors.fill: parent
        opacity: root.front === 1 && !root.showHeld ? 1 : 0
        active: false
        sourceComponent: captureComponent

        Connections {
            target: secondCapture.item

            // qs 0.3.2 never emits `stopped` when a frame fails; the capture
            // just loses its picture, so losing it is the failure signal.
            function onHasContentChanged() {
                if (secondCapture.item.hasContent)
                    root.promote(1)
                else if (root.front === 1)
                    root.failed()
            }
        }
    }

    // The replacement's watchdog: each tick without a frame restarts it, until
    // it lands (promote stops this) or the attempts run out, leaving the held
    // frame on screen.
    Timer {
        id: recapture

        interval: StyleOverview.recaptureDelay
        repeat: true
        onTriggered: {
            if (!root.replacing || root.attempts >= StyleOverview.recaptureAttempts) {
                stop()
                return
            }
            root.attempts++
            root.restartBack()
        }
    }

    Rectangle {
        anchors.fill: parent
        z: 2
        visible: !root.hasContent && !root.hasSnapshot
        color: StyleOverview.fallbackFill

        ThemedIcon {
            anchors.centerIn: parent
            source: Services.WorkspaceApps.iconFor(root.toplevel)
            size: StyleOverview.fallbackIconSize
            colored: true
        }
    }
}
