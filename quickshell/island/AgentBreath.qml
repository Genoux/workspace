import QtQuick
import qs.config

// Work in progress breathing, as the recording dot does. Used as a value
// source on opacity. Run it only while shown: a looping animation keeps Qt's
// animation timer ticking for the whole shell.
SequentialAnimation {
    loops: Animation.Infinite
    alwaysRunToEnd: true

    NumberAnimation {
        to: StyleIsland.agentBreatheLow
        duration: StyleIsland.agentPulseDuration
        easing.type: StyleTokens.easePulse
    }

    NumberAnimation {
        to: 1
        duration: StyleIsland.agentPulseDuration
        easing.type: StyleTokens.easePulse
    }
}
