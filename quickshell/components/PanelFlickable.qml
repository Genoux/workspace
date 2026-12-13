import QtQuick

// Lists start at the header rule. Keep both insets in the scrolling content.
// When the dock already masks the bottom edge, skip the second fade.
Flickable {
    id: list

    property bool underDock: false

    clip: true
    boundsBehavior: Flickable.StopAtBounds
    contentWidth: width
    interactive: contentHeight > height

    layer.enabled: !underDock && contentHeight > height
    layer.effect: PanelEdgeFade { view: list }
}
