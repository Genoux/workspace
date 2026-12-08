import QtQuick

// A number eased toward a target on one window's own frames, timed by the
// wall clock: each frame shows the value for the moment it is drawn.
//
// Rejected: NumberAnimation. With more than one window exposed, as the shell
// always has, Qt Quick advances animations from a system timer in fixed steps
// of the primary screen's vsync (qsgthreadedrenderloop.cpp,
// startOrStopAnimationTimer, Qt 6.12). Measured on the 144 Hz DP-1: the steps
// beat against the frames, about one frame in seven jumps two steps, and a
// 1000 ms animation ended after 876 ms. QSG_USE_SIMPLE_ANIMATION_DRIVER fixes
// the clock for every animation, but then every window syncs each frame while
// any animation runs anywhere: 25% CPU against 3% with eight windows.
QtObject {
    id: root

    // The window whose frames advance the value.
    required property var window
    property real value: 0
    property easingCurve easing
    readonly property bool running: root.to !== null

    property var to: null
    property real from: 0
    property int duration: 0
    // Taken on the first frame, which shows `from` exactly.
    property real startTime: -1

    signal finished()

    // Like NumberAnimation.restart() without `from`: from wherever the value
    // is now, over the whole duration.
    function animate(to, duration) {
        root.from = root.value
        root.duration = duration
        root.startTime = -1
        root.to = to
        backstop.restart()
        root.window?.update()
    }

    function stop() {
        root.to = null
        backstop.stop()
    }

    function complete() {
        root.value = root.to
        root.stop()
        root.finished()
    }

    readonly property Connections frames: Connections {
        target: root.window
        enabled: root.running

        function onAfterAnimating() {
            const now = Date.now()
            if (root.startTime < 0)
                root.startTime = now
            const elapsed = now - root.startTime
            if (elapsed >= root.duration) {
                root.complete()
                return
            }
            root.value = root.from + (root.to - root.from) * root.easing.valueForProgress(elapsed / root.duration)
            root.window.update()
        }
    }

    // A window that is sent no frames, as on an output with DPMS off, would
    // otherwise never finish, and whatever waits on `finished` would wait
    // forever. Twice the duration, so a window that draws finishes on its own.
    readonly property Timer backstop: Timer {
        interval: root.duration * 2
        onTriggered: root.complete()
    }
}
