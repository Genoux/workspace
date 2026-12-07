import QtQuick
import qs.config

// The island's blur shapes, pulled under each pill's outline so the region's
// unantialiased steps hide behind the smooth stroke. A sibling of its target,
// not a child: a region follows its own item's geometry and not its parents'.
Item {
    required property Item target

    anchors.fill: target
    anchors.margins: StyleTokens.borderWidth
    visible: target.visible
}
