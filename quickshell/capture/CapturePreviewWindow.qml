import Quickshell
import Quickshell.Wayland
import QtQuick
import qs.config
import qs.services as Services

// Bottom-right, clear of the island.
PanelWindow {
    id: root

    required property var screen

    readonly property bool active: Services.CaptureState.previewVisible
        && Services.CaptureState.screen === root.screen
        && Services.CaptureState.captures.length > 0

    screen: root.screen
    visible: active
    color: StyleTokens.transparent
    exclusionMode: ExclusionMode.Ignore

    implicitWidth: StyleCapture.cardWidth + StyleNotification.dragRunway
    implicitHeight: Math.max(1, cardList.contentHeight)

    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.namespace: "capture-preview"

    onVisibleChanged: Services.PopoverCoordinator.registerGrabPassthrough(root, visible)

    anchors {
        bottom: true
        right: true
    }

    margins {
        bottom: StyleShellLayout.notificationBottomMargin
        // Negative by the runway so a dragged card has somewhere to go past the
        // output edge. Cards still rest at the usual inset.
        right: StyleShellLayout.notificationRightMargin - StyleNotification.dragRunway
    }

    // Only the resting card column takes pointer input; the runway beside it
    // would otherwise sit over the desktop as an invisible trap. A drag keeps
    // its pointer grab, so a card stays draggable out into the unmasked side.
    mask: Region {
        x: 0
        y: 0
        width: StyleCapture.cardWidth
        height: root.height
    }

    // One region per card, which each delegate adds as it is made and takes
    // with it when it goes.
    BackgroundEffect.blurRegion: Region {
        id: cardBlurs
    }

    ListView {
        id: cardList

        anchors.fill: parent
        spacing: StyleNotification.gap
        interactive: false
        clip: true
        verticalLayoutDirection: ListView.BottomToTop
        model: ScriptModel {
            values: root.active ? Services.CaptureState.captures : []
        }

        // Spans the gaps between cards too, so crossing from one to the next
        // never drops the hold.
        HoverHandler {
            id: stackHover
        }

        // A plain Item takes the delegate slot so the ListView positions this
        // rather than the card: a delegate's own x is owned by the view, and a
        // drag written straight to it does not stick.
        delegate: Item {
            id: cardSlot

            required property string modelData

            // Placed by the list's content, the slot and the card: a Region
            // given an item follows only that item's own x and y (Quickshell
            // 0.3.2, core/region.cpp), and the list moves the slot, not the
            // card. The blur cannot fade, so it stands only under a whole
            // card: one fading in, out or away under a drag loses it first.
            readonly property Region blurRegion: Region {
                readonly property bool whole: cardSlot.opacity === 1 && card.opacity === 1

                x: Math.round(cardList.x + cardList.contentItem.x + cardSlot.x + card.x)
                y: Math.round(cardList.y + cardList.contentItem.y + cardSlot.y + card.y)
                width: whole ? Math.ceil(card.width) : 0
                height: whole ? Math.ceil(card.height) : 0
                radius: card.radius + StyleTokens.borderWidth
            }

            width: cardList.width
            height: card.height

            Component.onCompleted: cardBlurs.regions.push(blurRegion)

            CapturePreviewCard {
                id: card

                path: parent.modelData
                stackHovered: stackHover.hovered
            }
        }

        add: Transition {
            NumberAnimation {
                property: "opacity"
                from: 0
                to: 1
                duration: StyleNotification.showDuration
                easing.type: StyleTokens.easeFade
            }
        }

        remove: Transition {
            NumberAnimation {
                property: "opacity"
                to: 0
                duration: StyleNotification.hideDuration
                easing.type: StyleTokens.easeFade
            }
        }

        displaced: Transition {
            NumberAnimation {
                properties: "y"
                duration: StyleNotification.showDuration
                easing.type: StyleTokens.easeStandard
            }
        }
    }
}
