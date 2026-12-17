pragma Singleton

import Quickshell
import Quickshell.Bluetooth as Bluez
import Quickshell.Io
import qs.config
import QtQuick

Singleton {
    id: root

    readonly property int scanTimeoutMs: 12000
    readonly property int reconnectDelayMs: 1500
    readonly property int maxReconnectAttempts: 6
    readonly property int powerVerifyDelayMs: 1000
    readonly property int maxPowerAttempts: 3
    readonly property string statePath: `${ShellActions.stateDir}/bluetooth.json`

    readonly property var adapter: Bluez.Bluetooth.defaultAdapter
    readonly property bool available: !!adapter
    readonly property bool enabled: adapter?.enabled ?? false
    readonly property bool discovering: adapter?.discovering ?? false
    readonly property bool blocked: adapter?.state === Bluez.BluetoothAdapterState.Blocked
    readonly property int knownCount: adapter ? adapter.devices.values.length : 0

    // Bumped when a device's connection/pair state changes without the list
    // length changing, so section filters re-evaluate.
    property int deviceRevision: 0

    readonly property int connectedCount: {
        const _ = root.deviceRevision
        const _len = root.knownCount
        let count = 0
        for (const device of root.knownDevices()) {
            if (device.connected && !device.blocked)
                count++
        }
        return count
    }

    readonly property int pairedIdleCount: {
        const _ = root.deviceRevision
        const _len = root.knownCount
        let count = 0
        for (const device of root.knownDevices()) {
            if (device.paired && !device.connected && !device.blocked)
                count++
        }
        return count
    }

    readonly property int nearbyCount: {
        const _ = root.deviceRevision
        const _len = root.knownCount
        let count = 0
        for (const device of root.knownDevices()) {
            if (!device.paired && !device.connected && !device.blocked)
                count++
        }
        return count
    }

    property string pairingAddress: ""
    property var pairingPrompt: ({})
    property bool pairingFinished: false
    readonly property bool pairingNeedsInput: ["pin", "passkey"].includes(pairingPrompt.kind)
    property string pendingPairAddress: ""
    property string lastConnectedAddress: stateFile.adapter?.lastConnectedAddress ?? ""
    property bool reconnectOnEnable: false
    property bool requestedAdapterEnabled: false
    property int reconnectAttempts: 0
    property int powerAttempts: 0
    property bool powerPending: false
    property string powerError: ""
    property string pendingAudioAddress: ""
    property string busyAddress: ""
    property string errorAddress: ""
    property string errorText: ""

    function knownDevices() {
        if (!adapter)
            return []
        return adapter.devices.values ?? []
    }

    function bumpDevices() {
        deviceRevision++
    }

    function commandFailed(output) {
        const text = String(output || "")
        return text.includes("Failed to") || text.includes("not available")
    }

    function answerPairing(accept, value) {
        pairProcess.write(JSON.stringify({id: pairingPrompt.id, accept: accept, value: value || ""}) + "\n");
    }

    function cancelPairing() {
        if (pairProcess.running)
            pairProcess.write(JSON.stringify({cancel: true}) + "\n");
    }

    function finishPairableWindow() {
        if (adapter && !discovering && busyAddress.length === 0)
            adapter.pairable = false
    }

    function isAudioDevice(device) {
        const icon = String(device?.icon || "")
        return icon.startsWith("audio-")
    }

    function notifyConnected(device) {
        Quickshell.execDetached(["notify-send", "-a", "Bluetooth", "-i", String(device?.icon || "bluetooth-symbolic"), String(device?.name || device?.address || "Bluetooth device"), "Connected"])
    }

    function cardIdFromAddress(address) {
        return String(address || "").replace(/:/g, "_")
    }

    function connectedAddresses() {
        const addresses = []
        for (const device of root.knownDevices()) {
            if (device.connected)
                addresses.push(device.address)
        }
        return addresses
    }

    function persistLastConnected(address) {
        const value = String(address || "")
        if (!stateFile.adapter)
            return

        lastConnectedAddress = value
        stateFile.adapter.lastConnectedAddress = value
        stateFile.writeAdapter()
    }

    function findDevice(address) {
        for (const device of root.knownDevices()) {
            if (device.address === address)
                return device
        }
        return null
    }

    function toggleAdapter() {
        if (!adapter || blocked || powerPending)
            return
        powerError = ""
        powerPending = true
        powerAttempts = 0
        if (adapter.enabled)
            disableAdapter()
        else
            enableAdapter()
    }

    function disableAdapter() {
        cancelPairing()
        stopScan()
        reconnectOnEnable = false
        requestedAdapterEnabled = false

        const connected = connectedAddresses()
        if (lastConnectedAddress.length === 0 && connected.length > 0)
            persistLastConnected(connected[0])

        // Quickshell 0.3.0 can retain a dangling PipeWire default pointer if
        // the default Bluetooth sink is destroyed. Move the default while the
        // node is still alive, then power BlueZ off from the same process.
        powerOffProcess.exec([
            "bash",
            "-c",
            root.releaseAudioScript() + `
            bluetoothctl power off
            `,
            "bluetooth-power-off",
            "",
        ])
    }

    function enableAdapter() {
        reconnectOnEnable = true
        requestedAdapterEnabled = true
        reconnectAttempts = 0
        adapter.enabled = true
        if (adapter.enabled)
            reconnectTimer.restart()
        powerVerifyTimer.restart()
    }

    function reconnectLastDevice() {
        if (!adapter?.enabled)
            return

        if (lastConnectedAddress.length === 0) {
            reconnectOnEnable = false
            return
        }

        const device = findDevice(lastConnectedAddress)
        if (device?.connected) {
            reconnectOnEnable = false
            activateAudioSink(device)
            return
        }

        const transitioning = device?.state === Bluez.BluetoothDeviceState.Connecting
            || device?.state === Bluez.BluetoothDeviceState.Disconnecting
        if (transitioning) {
            reconnectAttempts++
            if (reconnectAttempts < maxReconnectAttempts)
                reconnectTimer.restart()
            else
                reconnectOnEnable = false
            return
        }

        if (device?.blocked) {
            reconnectOnEnable = false
            return
        }

        if (device)
            device.trusted = true

        if (!reconnectProcess.running)
            reconnectProcess.exec(["bluetoothctl", "connect", lastConnectedAddress])

        reconnectAttempts++
        if (reconnectAttempts < maxReconnectAttempts)
            reconnectTimer.restart()
        else
            reconnectOnEnable = false
    }

    function startScan() {
        if (!enabled || blocked || powerPending)
            return
        adapter.pairableTimeout = Math.ceil(scanTimeoutMs / 1000) + 45
        adapter.pairable = true
        adapter.discovering = true
        scanStopTimer.restart()
    }

    function stopScan() {
        scanStopTimer.stop()
        if (adapter) {
            adapter.discovering = false
            finishPairableWindow()
        }
    }

    function toggleScan() {
        if (discovering)
            stopScan()
        else
            startScan()
    }

    function activateDevice(device) {
        if (!device || device.blocked)
            return

        const busy = device.pairing
            || device.state === Bluez.BluetoothDeviceState.Connecting
            || device.state === Bluez.BluetoothDeviceState.Disconnecting
            || busyAddress.length > 0 || connectProcess.running || powerPending
        if (busy)
            return

        busyAddress = device.address
        errorAddress = ""
        errorText = ""

        if (!device.paired) {
            pendingPairAddress = device.address
            adapter.pairableTimeout = 60
            adapter.pairable = true
            pairingAddress = device.address
            pairingPrompt = ({})
            pairingFinished = false
            pairProcess.exec(["python", Quickshell.shellPath("assets/scripts/bluetooth-pair.py"), device.dbusPath])
            return
        }

        connectProcess.exec(["env", "bluetoothctl", "--timeout", "15", "connect", device.address])
    }

    function forgetDevice(device) {
        if (!device)
            return
        if (pairingAddress === device.address)
            cancelPairing()
        if (pendingPairAddress === device.address)
            pendingPairAddress = ""
        if (lastConnectedAddress === device.address)
            persistLastConnected("")
        device.forget()
    }

    function releaseAudioScript() {
        return `
        current=$(pactl get-default-sink 2>/dev/null || true)
        release_default=false
        case "$current" in
            bluez_output.*)
                if [ -z "$1" ] || [[ "$current" == *"$1"* ]]; then
                    release_default=true
                fi
                ;;
        esac

        if $release_default; then
                fallback=$(pactl list short sinks 2>/dev/null \
                    | awk '$2 !~ /^bluez_output/ && $2 !~ /^sink-sunshine-/ && $2 !~ /snd_aloop/ { print $2; exit }')
                if [ -n "$fallback" ]; then
                    pactl set-default-sink "$fallback"
                else
                    wpctl clear-default >/dev/null 2>&1 || true
                    pw-metadata -n default -d 0 default.audio.sink >/dev/null 2>&1 || true
                fi
                sleep 0.2
        fi
        `
    }

    function disconnectDevice(device) {
        if (!device)
            return
        if (!isAudioDevice(device)) {
            device.disconnect()
            return
        }

        disconnectProcess.exec([
            "bash",
            "-c",
            root.releaseAudioScript() + `
            bluetoothctl disconnect "$2"
            `,
            "bluetooth-disconnect",
            root.cardIdFromAddress(device.address),
            device.address,
        ])
    }

    function activateAudioSink(device) {
        if (!device || !isAudioDevice(device) || !device.connected)
            return
        pendingAudioAddress = device.address

        const id = cardIdFromAddress(device.address)
        audioProfileProcess.exec([
            "bash",
            "-c",
            `
            card="bluez_card.$1"
            profile_set=false
            for _ in $(seq 1 20); do
                if pactl set-card-profile "$card" a2dp-sink 2>/dev/null; then
                    profile_set=true
                    break
                fi
                sleep 0.25
            done
            $profile_set || exit 1

            for _ in $(seq 1 20); do
                sink=$(pactl list short sinks 2>/dev/null | awk -v id="$1" '$2 ~ id { print $2; exit }')
                if [ -n "$sink" ]; then
                    pactl set-default-sink "$sink"
                    pactl set-sink-mute "$sink" 0
                    pactl list short sink-inputs 2>/dev/null | while read -r input _; do
                        pactl move-sink-input "$input" "$sink" 2>/dev/null || true
                    done
                    exit 0
                fi
                sleep 0.25
            done
            exit 1
            `,
            "bluetooth-audio",
            id,
        ])
    }

    Timer {
        id: scanStopTimer

        interval: root.scanTimeoutMs
        onTriggered: root.stopScan()
    }

    Timer {
        id: reconnectTimer

        interval: root.reconnectDelayMs
        onTriggered: root.reconnectLastDevice()
    }

    Timer {
        id: powerVerifyTimer

        interval: root.powerVerifyDelayMs
        onTriggered: {
            if (!root.powerPending)
                return

            if (root.enabled === root.requestedAdapterEnabled) {
                root.powerPending = false
                return
            }
            if (root.powerAttempts >= root.maxPowerAttempts) {
                root.powerPending = false
                root.reconnectOnEnable = false
                root.powerError = root.requestedAdapterEnabled ? "Could not turn on Bluetooth" : "Could not turn off Bluetooth"
                return
            }
            root.powerAttempts++
            powerProcess.exec(["env", "bluetoothctl", "power", root.requestedAdapterEnabled ? "on" : "off"])
        }
    }

    Process {
        id: audioProfileProcess
    }

    Process {
        id: powerProcess

        onExited: powerVerifyTimer.restart()
    }

    Process {
        id: powerOffProcess

        onExited: powerVerifyTimer.restart()
    }

    Process {
        id: disconnectProcess
    }

    Process {
        id: reconnectProcess
    }

    Process {
        id: connectProcess

        stdout: StdioCollector {
            id: connectOutput
        }
        stderr: StdioCollector { id: connectError }

        onExited: (exitCode) => {
            // bluetoothctl returns zero for some BlueZ failures, including
            // br-connection-create-socket, so its text is part of the result.
            const failed = exitCode !== 0 || root.commandFailed(connectOutput.text) || root.commandFailed(connectError.text)
            if (root.busyAddress && failed) {
                root.errorAddress = root.busyAddress
                root.errorText = "Could not connect"
            }
            root.busyAddress = ""
            root.finishPairableWindow()
        }
    }

    Process {
        id: pairProcess

        stdinEnabled: true
        stdout: SplitParser {
            onRead: data => {
                try {
                    const message = JSON.parse(data)
                    if (message.type === "prompt") {
                        root.pairingPrompt = message
                    } else if (message.type === "error" || message.type === "done") {
                        root.pairingFinished = true
                        if (message.type === "error") {
                            root.errorAddress = root.pairingAddress
                            root.errorText = message.message || "Could not pair"
                        }
                    }
                } catch (error) {
                    console.warn("Invalid Bluetooth pairing response", error)
                }
            }
        }
        stderr: StdioCollector {}

        onExited: exitCode => {
            if (!root.pairingFinished) {
                root.errorAddress = root.pairingAddress
                root.errorText = "Pairing helper exited unexpectedly"
            }
            root.pairingPrompt = ({})
            root.pairingAddress = ""
            root.pendingPairAddress = ""
            root.busyAddress = ""
            root.finishPairableWindow()
        }
    }

    Process {
        command: ["mkdir", "-p", ShellActions.stateDir]
        running: true
    }

    FileView {
        id: stateFile

        path: root.statePath
        watchChanges: true
        printErrors: false
        preload: true

        JsonAdapter {
            property string lastConnectedAddress: ""
        }
    }

    function resetPowerRequest() {
        powerVerifyTimer.stop()
        reconnectTimer.stop()
        reconnectOnEnable = false
        powerPending = false
        powerError = ""
    }

    onAdapterChanged: resetPowerRequest()
    onBlockedChanged: if (blocked) resetPowerRequest()

    Connections {
        target: root.adapter

        function onEnabledChanged() {
            if (root.enabled === root.requestedAdapterEnabled)
                root.powerError = ""
            if (root.adapter?.enabled && root.reconnectOnEnable)
                reconnectTimer.restart()
        }
    }

    Instantiator {
        model: root.adapter ? root.adapter.devices : 0

        delegate: Connections {
            required property var modelData

            target: modelData

            Component.onCompleted: {
                if (modelData.connected) {
                    if (root.lastConnectedAddress.length === 0)
                        root.persistLastConnected(modelData.address)
                    root.activateAudioSink(modelData)
                }
            }

            function onConnectedChanged() {
                root.bumpDevices()
                if (modelData.connected) {
                    root.notifyConnected(modelData)
                    if (modelData.address === root.busyAddress && root.pairingAddress.length === 0)
                        root.busyAddress = ""
                    if (modelData.address === root.errorAddress) {
                        root.errorAddress = ""
                        root.errorText = ""
                    }
                    root.persistLastConnected(modelData.address)
                    if (modelData.address === root.lastConnectedAddress) {
                        root.reconnectOnEnable = false
                        reconnectTimer.stop()
                    }
                    root.activateAudioSink(modelData)
                }
            }

            function onPairedChanged() {
                root.bumpDevices()
                if (modelData.paired && modelData.address === root.pendingPairAddress) {
                    root.pendingPairAddress = ""
                }
            }

            function onPairingChanged() {
                if (!modelData.pairing && root.pendingPairAddress === modelData.address && !modelData.paired)
                    root.pendingPairAddress = ""
            }

            function onBlockedChanged() {
                root.bumpDevices()
            }

            function onNameChanged() {
                root.bumpDevices()
            }

            function onStateChanged() {
                root.bumpDevices()
            }
        }

        onObjectAdded: root.bumpDevices()
        onObjectRemoved: root.bumpDevices()
    }

    Component.onCompleted: {
        Qt.callLater(root.activateConnectedAudio)
        root.finishPairableWindow()
    }

    function activateConnectedAudio() {
        for (const device of root.knownDevices()) {
            if (device.connected)
                root.activateAudioSink(device)
        }
    }
}
