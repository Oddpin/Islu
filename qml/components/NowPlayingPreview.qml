pragma ComponentBehavior: Bound

import QtQuick

Item {
    id: preview

    required property string title
    required property string trackKey
    required property string artwork
    required property string fontFamily
    required property color accent
    required property real cornerRadius
    required property real backgroundOpacity
    required property real reveal
    required property bool introReady

    readonly property real targetWidth: Math.max(218, Math.min(288, Math.ceil(titleMetrics.advanceWidth + 76)))
    property real elapsed: 0
    property bool introPending: false

    TextMetrics { id: titleMetrics; text: preview.title; font: titleText.font }

    function startPendingIntro(): void {
        if (!introPending || !introReady)
            return

        introPending = false
        intro.start()
    }

    onTrackKeyChanged: {
        intro.stop()
        elapsed = 0
        introPending = trackKey !== ""
        startPendingIntro()
    }
    onIntroReadyChanged: startPendingIntro()

    NumberAnimation {
        id: intro

        target: preview
        property: "elapsed"
        from: 0
        to: 1170
        duration: 1170
    }

    Rectangle {
        anchors.fill: parent
        radius: preview.cornerRadius
        opacity: preview.backgroundOpacity
        gradient: Gradient {
            orientation: Gradient.Horizontal
            GradientStop { position: 0; color: Qt.rgba(preview.accent.r, preview.accent.g, preview.accent.b, 0.16) }
            GradientStop { position: 0.63; color: Qt.rgba(preview.accent.r, preview.accent.g, preview.accent.b, 0.045) }
            GradientStop { position: 1; color: Qt.rgba(preview.accent.r, preview.accent.g, preview.accent.b, 0) }
        }
    }

    Item {
        anchors.fill: parent
        opacity: preview.reveal
        transform: Translate { x: -5 * (1 - preview.reveal) }

        Rectangle {
            id: cover

            x: 10
            anchors.verticalCenter: parent.verticalCenter
            width: 34
            height: width
            radius: 9
            color: Qt.tint("#15151e", Qt.rgba(preview.accent.r, preview.accent.g, preview.accent.b, 0.16))

            Text {
                anchors.centerIn: parent
                text: "♪"
                color: preview.accent
                font.family: preview.fontFamily
                font.pixelSize: 19
            }

            Canvas {
                id: roundedArtwork

                property string loadedSource: ""
                property bool hasArtwork: false

                anchors.fill: parent
                antialiasing: true
                opacity: hasArtwork ? 1 : 0
                Behavior on opacity { NumberAnimation { duration: 140 } }

                function refresh(): void {
                    if (loadedSource === preview.artwork)
                        return
                    if (loadedSource)
                        unloadImage(loadedSource)
                    loadedSource = preview.artwork
                    hasArtwork = false
                    if (loadedSource)
                        loadImage(loadedSource, Qt.size(88, 88))
                    requestPaint()
                }

                Component.onCompleted: refresh()
                onImageLoaded: requestPaint()

                Connections {
                    target: preview
                    function onArtworkChanged(): void { roundedArtwork.refresh() }
                }

                onPaint: {
                    const ctx = getContext("2d")
                    ctx.reset()
                    ctx.clearRect(0, 0, width, height)
                    if (!loadedSource || !isImageLoaded(loadedSource))
                        return

                    const image = ctx.createImageData(loadedSource)
                    if (image.width <= 0 || image.height <= 0)
                        return

                    const zoom = Math.max(width / image.width, height / image.height)
                    const imageWidth = image.width * zoom
                    const imageHeight = image.height * zoom
                    ctx.save()
                    ctx.beginPath()
                    ctx.roundedRect(0, 0, width, height, cover.radius, cover.radius)
                    ctx.clip()
                    ctx.drawImage(loadedSource, (width - imageWidth) / 2, (height - imageHeight) / 2,
                                  imageWidth, imageHeight)
                    ctx.restore()
                    hasArtwork = true
                }
            }
        }

        Column {
            anchors.left: cover.right
            anchors.leftMargin: 11
            anchors.right: parent.right
            anchors.rightMargin: 17
            anchors.verticalCenter: parent.verticalCenter
            spacing: 1

            Row {
                spacing: 6

                Item {
                    width: 12
                    height: 12
                    anchors.verticalCenter: parent.verticalCenter

                    Repeater {
                        model: [4, 7, 5]

                        Rectangle {
                            required property int index
                            required property int modelData

                            readonly property real energy: Math.sin(Math.PI * Math.min(1, preview.elapsed / 900))

                            x: index * 4
                            anchors.verticalCenter: parent.verticalCenter
                            width: 2
                            height: modelData + 3 * energy * Math.sin(preview.elapsed / 70 + index * 1.5)
                            radius: 1
                            color: preview.accent
                        }
                    }
                }

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: "Playing"
                    color: preview.accent
                    font.family: preview.fontFamily
                    font.pixelSize: 10
                    font.variableAxes: ({ "wght": 620 })
                }
            }

            Text {
                id: titleText

                width: parent.width
                text: preview.title
                elide: Text.ElideRight
                color: "#f2f0f7"
                font.family: preview.fontFamily
                font.pixelSize: 15
                font.weight: Font.DemiBold
                font.variableAxes: ({ "wght": 660 })
            }

        }
    }
}
