pragma Singleton
import Quickshell

Singleton {
    readonly property var nodes: [0, 1, 2, 3, 4, 5, 6, 7, 8, 9, 10]
    property int sink: 2
    readonly property var source: null
    readonly property bool hasSink: true
    readonly property bool hasSource: false
    readonly property int outputCount: 7
    readonly property int inputCount: 0
    readonly property int streamCount: nodes.length - outputCount
    property var levels: ({})

    function isOutput(node) { return node < outputCount }
    function isInput(node) { return false }
    function isDefaultOutput(node) { return node === sink }
    function isDefaultInput(node) { return false }
    function isPlaybackStream(node) { return node >= outputCount }
    function mutedOf(node) { return false }
    function volumeOf(node) { return levels[node] ?? 0.52 }
    function setVolume(node, volume) {
        levels = Object.assign({}, levels, { [node]: volume })
    }
    function label(node) { return "Speaker " + node }
    function streamLabel(node) { return "Test player " + node }
    function deviceIcon(node) { return "audio-speakers-symbolic" }
}
