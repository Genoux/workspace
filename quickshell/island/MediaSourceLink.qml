import QtQuick
import qs.components
import qs.config
import qs.services as Services

HeaderIconButton {
    required property var player
    readonly property string appName: Services.MediaPlayers.cleanField(player?.identity) || "Media player"

    iconSource: IconRegistry.playerIcon(player)
    enabled: !!player?.canRaise || !!player?.desktopEntry
    Accessible.role: enabled ? Accessible.Button : Accessible.Graphic
    Accessible.name: enabled ? "Focus " + appName : appName
}
