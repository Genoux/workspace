import QtQuick
import qs
import qs.config

Text {
    required property real seconds
    property bool remaining: false

    color: Colors.base04
    opacity: seconds >= 0 ? 1 : StyleTokens.opacityDisabled
    font.family: StyleTokens.fontSans
    font.pixelSize: StylePopover.captionSize
    font.features: ({ "tnum": 1 })
    text: seconds < 0 ? "--:--" : (remaining ? "−" : "") + formatTime(seconds)

    function formatTime(seconds) {
        const total = Math.max(0, Math.floor(seconds));
        const hours = Math.floor(total / 3600);
        const minutes = Math.floor(total % 3600 / 60);
        const pad = (value) => String(value).padStart(2, "0");
        return hours > 0 ? `${hours}:${pad(minutes)}:${pad(total % 60)}` : `${minutes}:${pad(total % 60)}`;
    }
}
