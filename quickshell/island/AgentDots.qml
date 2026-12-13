import QtQuick
import qs
import qs.config

// The agent at work: three dots that brighten in turn, the messenger sign
// that a reply is on its way.
Row {
    id: root

    property bool running: true
    property bool bouncing: false
    property int dotSize: StyleIsland.agentDotSize
    property color color: Colors.base05

    spacing: StyleIsland.agentDotGap

    Repeater {
        model: 3

        Rectangle {
            id: dot

            required property int index

            width: root.dotSize
            height: width
            radius: width / 2
            color: root.color
            property real progress: 0
            opacity: StyleIsland.agentBreatheLow + (1 - StyleIsland.agentBreatheLow) * progress
            transform: Translate {
                y: root.bouncing ? (0.5 - dot.progress) * root.dotSize : 0
            }

            // Every dot runs the same length of cycle; only where it pauses
            // differs, so the three stay in step loop after loop.
            SequentialAnimation on progress {
                running: root.running && root.visible
                loops: Animation.Infinite

                PauseAnimation {
                    duration: dot.index * StyleIsland.agentDotStagger
                }

                NumberAnimation {
                    to: 1
                    duration: StyleIsland.agentPulseDuration / (root.bouncing ? 3 : 2)
                    easing.type: StyleTokens.easePulse
                }

                NumberAnimation {
                    to: 0
                    duration: StyleIsland.agentPulseDuration / (root.bouncing ? 3 : 2)
                    easing.type: StyleTokens.easePulse
                }

                PauseAnimation {
                    duration: (2 - dot.index) * StyleIsland.agentDotStagger
                }
            }
        }
    }
}
