import QtQuick

Timer {
    required property bool online
    property int attempts: 0

    interval: attempts === 0 ? 1500 : 60000
    running: online && attempts < 3 && !Updates.firstCheckDone && !Updates.busy
    repeat: true
    onTriggered: {
        attempts++
        Updates.checkNow(true)
    }
    onOnlineChanged: attempts = 0
}
