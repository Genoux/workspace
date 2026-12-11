import QtQuick
import QtQuick.Effects
import Quickshell.Widgets
import qs.config

// Frosted glass for text laid on a picture: the picture behind it, blurred
// and tinted, so the text holds whatever the picture is. It blurs `backdrop`
// itself, as WallpaperBackdrop does, rather than asking the compositor, whose
// blur region is cut on whole pixels and would staircase the corners.
ClippingRectangle {
    id: root

    required property Item backdrop
    property int horizontalPadding: StyleTokens.space8
    property int verticalPadding: StyleTokens.space4
    default property alias content: contentHolder.data

    // Read past the chip's edges so the blur has real pixels to pull in there
    // instead of fading to the empty texture around the slice.
    readonly property int blurReach: StyleOverlay.glassChipBlurMax

    implicitWidth: contentHolder.childrenRect.width + horizontalPadding * 2
    implicitHeight: contentHolder.childrenRect.height + verticalPadding * 2
    width: implicitWidth
    height: implicitHeight
    color: StyleTokens.transparent

    ShaderEffectSource {
        id: backdropSlice

        x: -root.blurReach
        y: -root.blurReach
        width: root.width + root.blurReach * 2
        height: root.height + root.blurReach * 2
        visible: false
        sourceItem: root.backdrop
        // Reads root.x and root.y so the slice follows the chip when it moves
        // within the backdrop; mapFromItem alone is not re-evaluated then.
        sourceRect: {
            root.x;
            root.y;
            const origin = root.backdrop.mapFromItem(root, -root.blurReach, -root.blurReach);
            return Qt.rect(origin.x, origin.y, width, height);
        }
    }

    MultiEffect {
        anchors.fill: backdropSlice
        source: backdropSlice
        blurEnabled: true
        blur: 1
        blurMax: StyleOverlay.glassChipBlurMax
        autoPaddingEnabled: false
    }

    Rectangle {
        anchors.fill: parent
        radius: root.radius
        color: StyleOverlay.glassChipTint
        border.width: StyleTokens.borderWidth
        border.color: StyleOverlay.edge
    }

    Item {
        id: contentHolder

        x: root.horizontalPadding
        y: root.verticalPadding
        width: childrenRect.width
        height: childrenRect.height
    }
}
