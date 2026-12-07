import Quickshell
import Quickshell.Widgets
import QtQuick
import qs
import qs.config
import qs.components

// A notification's picture: the image it carries, or else its app's icon. In a
// glass well by default; `bare` drops the well, the way the island shows a
// logo. The container sets `radius` to its own corner minus its padding.
Item {
    id: root

    property string image: ""
    property string iconName: ""
    property string desktopEntry: ""
    property bool bare: false
    property int radius: StylePopover.rowGlyphWellRadius

    // `notify-send -i` sends its icon as the image-path hint too, so an image
    // is often a theme icon. That one keeps its own colours at full size but
    // is fitted, never cropped: cropped as a photo, wide glyphs like the
    // battery lost their ends.
    readonly property bool hasImageIcon: image.startsWith("image://icon/")
    readonly property bool hasPhoto: image.length > 0 && !hasImageIcon
    readonly property bool hasPicture: hasPhoto || hasImageIcon
    // A name that is an app's desktop entry shows that entry's Icon=, not the
    // theme icon of the same name. Quickshell moves a sender's desktop-entry
    // hint into appIcon, so an icon name may be an entry id in disguise; only
    // exact matches count, so a stock name never borrows an app's icon.
    readonly property var namedEntry: IconRegistry.declaredEntry(desktopEntry) ?? IconRegistry.declaredEntry(iconName)
    readonly property string entryIcon: namedEntry ? Quickshell.iconPath(namedEntry.icon, true) : ""
    readonly property string iconSource: entryIcon
        || Quickshell.iconPath(root.iconName || root.desktopEntry || "dialog-information-symbolic", "dialog-information-symbolic")

    ClippingRectangle {
        anchors.fill: parent
        visible: root.hasPhoto
        radius: Math.min(StyleTokens.thumbnailRadius(width, root.radius), width / 2)
        color: StyleTokens.transparent

        Image {
            anchors.fill: parent
            source: root.hasPhoto ? root.image : ""
            fillMode: Image.PreserveAspectCrop
            sourceSize: Qt.size(root.width, root.height)
        }
    }

    Rectangle {
        anchors.fill: parent
        visible: !root.hasPhoto && !root.bare
        radius: root.radius
        color: StyleTokens.alphaLight
    }

    // Bare, every icon fills the slot so a fallback glyph stands as tall as a
    // coloured one beside it; in a well it sits at glyph size.
    Image {
        anchors.centerIn: parent
        width: root.bare ? root.width : StyleControl.iconSizeMd
        height: width
        visible: root.hasImageIcon
        source: root.hasImageIcon ? root.image : ""
        fillMode: Image.PreserveAspectFit
        sourceSize: Qt.size(width, height)
    }

    ThemedIcon {
        anchors.centerIn: parent
        visible: !root.hasPicture
        size: root.bare ? root.width : StyleControl.iconSizeMd
        source: root.iconSource
        tint: root.bare ? Colors.base06 : Colors.base05
    }
}
