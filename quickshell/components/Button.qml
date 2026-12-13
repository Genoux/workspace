import QtQuick
import QtQuick.Layouts
import Quickshell
import qs
import qs.config
import qs.services

Rectangle {
    id: root

    default property alias trailContent: trailSlot.data
    property string iconName: ""
    property var iconSource: ""
    property int iconSize: StyleControl.iconSize
    property string text: ""
    property string fontFamily: StyleTokens.fontSans
    property int fontSize: StyleTokens.fontSizeSm
    property int paddingHorizontal: StyleControl.buttonPaddingHorizontal
    property int paddingRight: paddingHorizontal
    property int paddingVertical: StyleControl.buttonPaddingVertical
    property int iconTextSpacing: StyleControl.iconTextSpacing
    // Both floors track *this* button's glyph. Pinning them to the standard
    // StyleControl.iconSize made every small-icon button as wide as a 16px one
    // but only as tall as its own 13px box, which is what turned the stream
    // row's mute control into a lozenge.
    property int minimumWidth: iconSize + StyleControl.buttonPaddingHorizontal * 2
    property int minimumHeight: iconSize + StyleTokens.space2 * 2
    property color foreground: Colors.base05
    property color background: StyleTokens.transparent
    property color hoverBackground: StyleTokens.alphaLight
    // While this button's panel is open. Separate from hover so "open" reads
    // louder than "pointed at".
    property color activeBackground: StyleTokens.alphaActive
    property int borderWidth: StyleTokens.borderWidth
    property color borderColor: StyleTokens.transparent
    property bool interactive: false
    // When true, holds the hover background persistently (e.g. while its popover is open).
    property bool active: false
    property bool animateColor: true
    property bool manageHoverColor: true
    property bool clipContent: false
    property bool iconColored: false
    property real trailReveal: 0
    property int trailGap: 0
    property int trailWidth: 0
    property int trailPaddingRight: 0
    readonly property bool hovered: mouseArea.containsMouse
    readonly property bool hasText: text.length > 0
    readonly property bool hasImageSource: iconSource !== "" && iconSource !== null
    readonly property var resolvedSource: hasImageSource ? iconSource : IconRegistry.source(iconName)
    readonly property bool hasImageIcon: hasImageSource || iconName.length > 0
    readonly property bool trailEnabled: trailWidth > 0
    readonly property bool iconOnly: !hasText && trailReveal <= 0 && !trailEnabled
    readonly property int effectiveTrailWidth: trailWidth > 0 ? trailWidth + trailPaddingRight : trailSlot.childrenRect.width
    readonly property int effectiveButtonWidth: iconSize + paddingHorizontal * 2
    readonly property int effectiveButtonHeight: iconSize + paddingVertical * 2
    // The One Icon Box Rule: with no label there is no content to stretch the
    // box, so a glyph gets a square regardless of which axis was padded wider.
    // Ghost controls pad horizontally to overhang the content margin; that
    // overhang must not flatten the hover fill.
    readonly property int iconBoxSize: iconSize + Math.max(paddingHorizontal, paddingVertical) * 2
    readonly property int labelLineHeight: iconSize

    signal clicked(var mouse)
    Accessible.role: Accessible.Button
    Accessible.name: text
    Accessible.onPressAction: if (interactive && enabled) clicked({button: Qt.LeftButton, modifiers: Qt.NoModifier})

    implicitWidth: iconOnly ? Math.max(minimumWidth, iconBoxSize + Math.max(0, paddingRight - paddingHorizontal)) : Math.max(minimumWidth, contentRow.implicitWidth + paddingHorizontal + paddingRight)
    implicitHeight: Math.max(minimumHeight, iconOnly ? iconBoxSize : effectiveButtonHeight)
    width: implicitWidth
    height: implicitHeight
    radius: StyleTokens.radiusSm
    // An open popover holds the same light tint as hover, so the button reads
    // as "still pressed" rather than switching to a different colour.
    color: {
        if (!root.manageHoverColor || !root.interactive)
            return root.background;

        if (root.active)
            return root.activeBackground;

        return mouseArea.containsMouse ? root.hoverBackground : root.background;
    }
    border.width: borderWidth
    border.color: borderColor
    clip: clipContent

    RowLayout {
        id: contentRow

        anchors.verticalCenter: parent.verticalCenter
        anchors.left: root.trailEnabled ? parent.left : undefined
        anchors.leftMargin: root.trailEnabled ? root.paddingHorizontal : 0
        anchors.horizontalCenter: root.trailEnabled ? undefined : parent.horizontalCenter
        spacing: iconTextSpacing
        Layout.fillHeight: true

        Item {
            id: iconSlot

            visible: root.hasImageIcon && root.resolvedSource.toString().length > 0
            Layout.preferredWidth: root.iconSize
            Layout.preferredHeight: root.iconSize
            Layout.alignment: Qt.AlignVCenter

            ThemedIcon {
                anchors.fill: parent
                visible: root.hasImageIcon
                source: root.resolvedSource
                tint: root.foreground
                size: root.iconSize
                colored: root.iconColored
            }
        }

        Text {
            id: labelText

            visible: root.hasText
            Layout.preferredWidth: implicitWidth
            Layout.preferredHeight: root.labelLineHeight
            Layout.alignment: Qt.AlignVCenter
            text: root.text
            color: root.foreground
            font.family: root.fontFamily
            font.pixelSize: root.fontSize
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        Item {
            id: trailSlot

            visible: root.trailReveal > 0
            Layout.alignment: Qt.AlignVCenter
            Layout.leftMargin: root.trailGap * root.trailReveal
            Layout.preferredWidth: root.effectiveTrailWidth * root.trailReveal
            Layout.preferredHeight: Math.max(root.labelLineHeight, childrenRect.height)
            clip: true
        }

    }

    MouseArea {
        id: mouseArea

        anchors.fill: parent
        acceptedButtons: root.interactive ? Qt.LeftButton | Qt.RightButton | Qt.MiddleButton : Qt.NoButton
        cursorShape: root.interactive ? Qt.PointingHandCursor : Qt.ArrowCursor
        hoverEnabled: true
        onClicked: (mouse) => {
            // Defer click-away dismissal so this handler can open a replacement
            // without unmapping the current panel before its first frame.
            if (root.interactive)
                PopoverCoordinator.notifyInteraction(root);

            return root.clicked(mouse);
        }
    }

    Behavior on color {
        enabled: root.animateColor

        ColorAnimation {
            duration: StyleTokens.motionFeedbackDuration
            easing.type: StyleTokens.easeFade
        }

    }

}
