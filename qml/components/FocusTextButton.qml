import QtQuick
import QtQuick.Controls.Basic as Controls

Controls.Button {
    id: link
    padding: 0
    hoverEnabled: true
    font.pixelSize: 13
    font.weight: Font.Medium
    property color ink: "#aaa6b2"
    background: Item {}
    contentItem: Text {
        text: link.text
        font: link.font
        color: link.hovered || link.visualFocus ? "#f2eff5" : link.ink
        horizontalAlignment: Text.AlignHCenter
        verticalAlignment: Text.AlignVCenter
    }
}
