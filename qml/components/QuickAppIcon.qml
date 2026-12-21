import QtQuick
import QtQuick.Window

Item {
    id: icon

    required property var app
    property real rasterSize: Math.max(width, height)
    readonly property int sourcePixels: Math.max(1, Math.ceil(rasterSize * Screen.devicePixelRatio))

    Rectangle {
        anchors.fill: parent
        radius: 6
        color: "#34312f"
        visible: image.status !== Image.Ready

        Text {
            anchors.centerIn: parent
            color: "#c0b9b1"
            text: String(icon.app?.name || "?").slice(0, 1).toUpperCase()
            font.pixelSize: Math.max(10, icon.width * 0.48)
        }
    }

    Image {
        id: image
        anchors.fill: parent
        source: icon.app?.iconUrl || ""
        // Match the icon size to the display.
        sourceSize: Qt.size(icon.sourcePixels, icon.sourcePixels)
        fillMode: Image.PreserveAspectFit
        smooth: true
    }

    opacity: icon.app?.available === false ? 0.65 : 1
}
