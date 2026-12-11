pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls

Item {
    id: page

    required property var sources
    required property string selectedName
    required property string selectedToken
    required property string fontFamily
    signal sourceSelected(string name, string token)

    onEnabledChanged: {
        if (enabled)
            list.positionViewAtBeginning()
    }

    Text {
        id: heading

        x: 27
        y: 15
        text: "Media sources"
        color: "#aeabbb"
        font.family: page.fontFamily
        font.pixelSize: 12
        font.weight: Font.Medium
        Accessible.role: Accessible.Heading
    }

    ListView {
        id: list

        anchors.top: parent.top
        anchors.topMargin: 43
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.bottom: parent.bottom
        anchors.leftMargin: 18
        anchors.rightMargin: 18
        anchors.bottomMargin: 12
        clip: true
        boundsBehavior: Flickable.StopAtBounds
        spacing: 4
        model: page.sources

        Controls.ScrollIndicator.vertical: Controls.ScrollIndicator {
            visible: list.contentHeight > list.height
        }

        delegate: Controls.ItemDelegate {
            id: row

            required property var modelData
            readonly property string sourceName: modelData.player.dbusName
            readonly property string token: modelData.item?.token ?? ""
            readonly property bool selected: page.selectedName === sourceName && page.selectedToken === token
            readonly property string appName: modelData.player.identity || modelData.player.desktopEntry
                || sourceName.replace(/^org\.mpris\.MediaPlayer2\./, "")
            readonly property bool playing: modelData.item?.playing ?? modelData.player.isPlaying

            width: list.width - 5
            height: 37
            padding: 0
            hoverEnabled: true
            text: modelData.item?.title || modelData.player.trackTitle || appName
            Accessible.role: Accessible.RadioButton
            Accessible.checked: selected
            Accessible.name: text + ", " + appName
            onClicked: page.sourceSelected(sourceName, token)

            background: Rectangle {
                radius: 11
                color: row.hovered ? "#25222d" : "transparent"
                Behavior on color { ColorAnimation { duration: 130 } }
            }

            contentItem: Item {
                Column {
                    anchors.left: parent.left
                    anchors.leftMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    width: parent.width - 41
                    spacing: 1

                    Text {
                        width: parent.width
                        text: row.text
                        textFormat: Text.PlainText
                        color: "#eeeaf5"
                        font.family: page.fontFamily
                        font.pixelSize: 12
                        elide: Text.ElideRight
                    }
                    Text {
                        width: parent.width
                        text: row.appName + (row.playing ? " · Playing" : " · Paused")
                        textFormat: Text.PlainText
                        color: "#a39bad"
                        font.family: page.fontFamily
                        font.pixelSize: 10
                        elide: Text.ElideRight
                    }
                }

                Rectangle {
                    anchors.right: parent.right
                    anchors.rightMargin: 11
                    anchors.verticalCenter: parent.verticalCenter
                    visible: row.selected
                    width: 4
                    height: width
                    radius: width / 2
                    color: "#c5b8df"
                }
            }
        }
    }
}
