import QtQuick
import qs
import qs.config

TextEdit {
    id: root

    required property string markdown
    required property real maximumWidth
    readonly property color linkColor: Colors.base0D

    width: Math.min(implicitWidth, maximumWidth)
    textFormat: TextEdit.RichText
    readOnly: true
    selectByMouse: true
    wrapMode: TextEdit.Wrap
    color: Colors.base05
    selectionColor: StyleTokens.alphaLight
    selectedTextColor: Colors.base07
    font.family: StyleTokens.fontSans
    font.pixelSize: StyleIsland.agentReplySize
    onLinkActivated: link => Qt.openUrlExternally(link)
    onMarkdownChanged: Qt.callLater(render)
    onLinkColorChanged: Qt.callLater(render)

    // Qt's Markdown reader fixes the bold weight and list indent. Style the
    // resulting document, so code, links and escaped punctuation stay intact.
    function render() {
        parser.textFormat = TextEdit.MarkdownText
        parser.text = markdown
        parser.textFormat = TextEdit.RichText
        const html = parser.getFormattedText(0, parser.length)
        parser.clear()
        text = html.replace(/(<\w+ style=")([^"]*)"/g, (match, start, style) => {
            const styled = style.replace(/font-weight:700;/g, "font-weight:" + Font.Medium + ";")
                .replace(/color:#0000ff;/g, "color:" + linkColor + ";")
                .replace(/margin-top:\s*0px;/g, "margin-top:" + StyleTokens.space10 + "px;")
                .replace(/-qt-list-indent:\s*\d+;/g, "-qt-list-indent:0; margin-left:" + StyleTokens.space16 + "px;")
            return start + styled + '"'
        })
    }

    TextEdit {
        id: parser

        visible: false
        readOnly: true
        font: root.font
    }
}
