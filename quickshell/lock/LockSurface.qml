import QtQuick
import QtQuick.Effects
import Quickshell
import Quickshell.Widgets
import qs
import qs.config
import qs.island
import qs.lock
import qs.services as Services

// The lock's backdrop, keyboard and island face. It covers the whole screen
// and draws the island itself: on the real island's live outline in the bar
// (shell.qml), where the island closes into it, and where the island would
// stand in the standalone fallback (lock.qml). Rejected: a hole in the
// backdrop for the real island to show through - every surface above the
// island showed through it too, a dictation overlay on top of the lock.
// Root stays transparent so the backdrop can fade straight to the live desktop.
Item {
    id: root

    required property var context
    property bool shown: true
    property bool standalone: false
    // The island's outline in this surface's coordinates; null leaves the
    // backdrop whole.
    property var islandShape: null
    property bool entered: false
    property real reveal: entered && shown ? 1 : 0
    readonly property point revealCenter: Qt.point(islandFace.x + islandFace.width / 2, islandFace.y + islandFace.height / 2)
    // Far enough to reach the screen corner furthest from the island.
    readonly property real revealMaxRadius: Math.hypot(Math.max(revealCenter.x, width - revealCenter.x), Math.max(revealCenter.y, height - revealCenter.y))

    Behavior on reveal {
        NumberAnimation {
            duration: root.shown ? StyleLock.revealInDuration : StyleLock.revealOutDuration
            easing.type: root.shown ? StyleLock.revealInEasing : StyleLock.revealOutEasing
        }

    }
    property real shakeOffset: 0
    readonly property int dotCount: context.currentText.length
    readonly property real dotsWidth: dotCount > 0 ? dotCount * StyleIsland.lockDotSize + (dotCount - 1) * StyleIsland.lockDotSpacing : 0
    readonly property color contentColor: context.showFailure ? StyleLock.failureColor : StyleLock.islandContentColor

    // Waits for the surface's real size and the decoded wallpaper (preloaded
    // by SessionLock in the bar), so the backdrop never fades in empty.
    function enter() {
        if (root.entered || root.height <= 0 || wallpaper.status === Image.Loading)
            return ;

        root.entered = true;
    }

    onHeightChanged: enter()
    // Keep keyboard focus on the field at all times; typing is the only way in.
    Component.onCompleted: {
        Qt.callLater(enter);
        passwordBox.forceActiveFocus();
    }

    SystemClock {
        id: systemClock

        precision: SystemClock.Minutes
    }

    // Nothing here takes a pointer: hide it.
    MouseArea {
        anchors.fill: parent
        acceptedButtons: Qt.NoButton
        hoverEnabled: true
        cursorShape: Qt.BlankCursor
    }

    TextInput {
        id: passwordBox

        width: 1
        height: 1
        opacity: 0
        enabled: !root.context.unlockInProgress
        echoMode: TextInput.NoEcho
        inputMethodHints: Qt.ImhSensitiveData
        selectByMouse: false
        cursorVisible: false
        onTextChanged: root.context.currentText = text
        onAccepted: root.context.tryUnlock()
        onActiveFocusChanged: {
            cursorVisible = false;
            if (!activeFocus)
                forceActiveFocus();

        }

        Connections {
            function onCurrentTextChanged() {
                if (passwordBox.text !== root.context.currentText)
                    passwordBox.text = root.context.currentText;

            }

            target: root.context
        }

    }

    // The backdrop grows out of the island as a circle and shrinks back into
    // it, so the lock comes from the island rather than fading over it.
    Item {
        id: revealShape

        anchors.fill: parent
        visible: false
        layer.enabled: true

        Rectangle {
            readonly property real radiusNow: root.reveal * root.revealMaxRadius

            x: root.revealCenter.x - radiusNow
            y: root.revealCenter.y - radiusNow
            width: radiusNow * 2
            height: width
            radius: radiusNow
            color: "black"
            antialiasing: true
        }

    }

    // Masked from the surface's first frame, not from when the circle starts
    // to move: an effect created on the reveal's first frame drew the
    // backdrop whole for a frame. An idle lock does not redraw, so it costs
    // nothing at rest.
    Item {
        anchors.fill: parent
        layer.enabled: true
        layer.effect: MultiEffect {
            maskEnabled: true
            maskSource: revealShape
        }

        Item {
            id: backdrop

            anchors.fill: parent

            Item {
                anchors.fill: parent
                clip: true

                Image {
                    id: wallpaper

                    anchors.fill: parent
                    anchors.margins: -StyleLock.wallpaperBlurMax
                    source: Services.Wallpaper.source
                    sourceSize.width: StyleLock.wallpaperDecodeWidth
                    fillMode: Image.PreserveAspectCrop
                    asynchronous: true
                    visible: false
                    onStatusChanged: root.enter()
                }

                MultiEffect {
                    anchors.fill: wallpaper
                    source: wallpaper
                    blurEnabled: true
                    blur: StyleLock.wallpaperBlur
                    blurMax: StyleLock.wallpaperBlurMax
                    autoPaddingEnabled: false
                }

            }

            Rectangle {
                anchors.fill: parent
                color: Colors.base00
                opacity: StyleLock.wallpaperDimOpacity
            }

            Column {
                anchors.centerIn: parent
                spacing: StyleLock.dateClockSpacing

                // Qt spaces after the last glyph too, so letter spacing pushes
                // the ink off centre by half its amount.
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.horizontalCenterOffset: StyleLock.dateLetterSpacing / 2
                    renderType: Text.NativeRendering
                    font.family: StyleLock.fontDisplay
                    font.styleName: StyleLock.dateStyleName
                    font.pixelSize: StyleLock.dateFontSize
                    font.letterSpacing: StyleLock.dateLetterSpacing
                    font.capitalization: Font.AllUppercase
                    color: StyleLock.dateColor
                    text: Qt.formatDateTime(systemClock.date, "dddd d MMMM")
                }

                // Tabular digits keep the time from shifting as it changes.
                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    anchors.horizontalCenterOffset: StyleLock.clockLetterSpacing / 2
                    renderType: Text.NativeRendering
                    font.family: StyleLock.fontDisplay
                    font.styleName: StyleLock.clockStyleName
                    font.pixelSize: StyleLock.clockFontSize
                    font.letterSpacing: StyleLock.clockLetterSpacing
                    font.features: ({ "tnum": 1 })
                    color: StyleLock.clockColor
                    text: Qt.formatDateTime(systemClock.date, "HH:mm")
                }

            }

        }

        // The island as the lock shows it: on the real island's outline, which it
        // follows through its closing, typing and shake, or standalone where the
        // island would stand.
        Item {
            id: islandFace

            readonly property var shape: root.islandShape

            visible: root.standalone || !!shape
            // Placed by x and y alone, never by anchors: the outline arrives after
            // the surface is built, and an item anchored first keeps the anchored
            // position once the anchors go - here above a surface not yet sized,
            // off the screen for the whole lock.
            x: shape ? shape.x : StyleIsland.align === "left" ? StyleIsland.edgeMargin : StyleIsland.align === "right" ? parent.width - width - StyleIsland.edgeMargin : (parent.width - width) / 2
            y: shape ? shape.y : StyleIsland.atTop ? StyleIsland.edgeMargin + StyleIsland.lockRaise : parent.height - height - StyleIsland.edgeMargin - StyleIsland.lockRaise
            width: shape ? shape.width : root.dotCount > 0 ? StyleIsland.lockInputWidth(root.dotsWidth) : height
            height: shape ? shape.height : StyleIsland.compactHeight

            // The bar's island already animates the outline this follows.
            Behavior on width {
                enabled: !islandFace.shape

                NumberAnimation {
                    duration: StyleIsland.lockDuration
                    easing.type: StyleIsland.plainEasing
                }

            }

            // The bar's island shakes itself, and its outline carries the shake.
            transform: Translate {
                x: islandFace.shape ? 0 : root.shakeOffset
            }

            ClippingRectangle {
                anchors.fill: parent
                radius: islandFace.shape ? islandFace.shape.radius : height / 2
                color: StyleOverlay.floating

                // Unlocked, the face turns back into the island it covers - the
                // same component, so the clock and media the sweep uncovers are
                // already showing. The dots clear before the clock arrives, the
                // island's own unlockMotion timing, so the two never overlap
                // while the outline resizes and drops in one movement.
                IslandCompact {
                    anchors.centerIn: parent
                    opacity: root.shown ? 0 : 1

                    Behavior on opacity {
                        SequentialAnimation {
                            PauseAnimation {
                                duration: root.shown ? 0 : StyleIsland.unlockMotion.compactPause
                            }

                            NumberAnimation {
                                duration: root.shown ? 0 : StyleIsland.unlockMotion.compactDuration
                            }

                        }

                    }

                }

                Text {
                    anchors.centerIn: parent
                    text: StyleIsland.lockGlyph
                    font.family: StyleIsland.lockGlyphFont
                    font.pixelSize: StyleIsland.lockGlyphSize
                    color: root.contentColor
                    opacity: root.shown && root.dotCount === 0 ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: root.shown ? StyleIsland.lockContentFadeDuration : StyleIsland.compactOutDuration
                        }

                    }

                }

                Item {
                    anchors.fill: parent
                    anchors.leftMargin: StyleIsland.compactPaddingH
                    anchors.rightMargin: StyleIsland.compactPaddingH
                    clip: true
                    opacity: root.shown && root.dotCount > 0 ? 1 : 0

                    Behavior on opacity {
                        NumberAnimation {
                            duration: root.shown ? StyleIsland.lockContentFadeDuration : StyleIsland.compactOutDuration
                        }

                    }

                    Row {
                        anchors.verticalCenter: parent.verticalCenter
                        x: width <= parent.width ? (parent.width - width) / 2 : parent.width - width
                        spacing: StyleIsland.lockDotSpacing

                        Repeater {
                            model: root.dotCount

                            Rectangle {
                                width: StyleIsland.lockDotSize
                                height: StyleIsland.lockDotSize
                                radius: width / 2
                                color: root.contentColor
                            }

                        }

                    }

                }

            }

        }
    }

    SequentialAnimation {
        id: failureShake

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

    Connections {
        function onFailed() {
            if (root.standalone)
                failureShake.restart();

        }

        target: root.context
    }

}
