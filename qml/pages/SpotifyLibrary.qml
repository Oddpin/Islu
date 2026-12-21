pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Shapes

Item {
    id: panel

    required property string fontFamily
    required property var favorites
    required property int playlistLimit
    required property string favoriteStatus
    required property var artwork
    signal closeRequested()
    signal favoritePinRequested(string link)
    signal favoritePinCancelled()
    signal favoritePlayRequested(string uri)
    signal favoriteRemoveRequested(string uri)
    property string favoriteMessage: ""
    property bool editingFavorite: false
    property bool pinningFavorite: false
    readonly property var playlists: favorites.slice(0, playlistLimit)
    readonly property bool canAdd: playlists.length < playlistLimit
    readonly property color muted: "#b3aaa1"
    readonly property color ink: "#f2eee8"
    readonly property color accent: "#aed4b7"

    function finishPin(): void {
        favoriteLink.clear()
        favoriteMessage = ""
        editingFavorite = false
    }

    component Label: Text {
        color: panel.ink
        font.family: panel.fontFamily
        font.pixelSize: 13
    }

    component Action: Controls.Button {
        id: action
        property bool primary: false

        padding: 8
        hoverEnabled: true
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        background: Rectangle {
            radius: 9
            color: action.primary ? (action.hovered ? "#c0e3c8" : panel.accent)
                : action.hovered || action.visualFocus ? "#36332f" : "#24221f"
            opacity: action.enabled ? 1 : 0.55
            Behavior on color { ColorAnimation { duration: 130 } }
        }
        contentItem: Label {
            text: action.text
            color: action.primary ? "#1c2b21" : panel.ink
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.weight: Font.DemiBold
        }
    }

    component Field: Controls.TextField {
        id: field

        height: 33
        padding: 8
        color: panel.ink
        placeholderTextColor: panel.muted
        font.family: panel.fontFamily
        font.pixelSize: 13
        selectByMouse: true
        background: Rectangle {
            radius: 9
            color: "#24221f"
            border.width: 1
            border.color: field.activeFocus ? "#76947e" : "#39342f"
        }
    }

    Item {
        id: header

        x: 14
        y: panel.editingFavorite ? 0 : Math.round((panel.height - height) / 2) - 2
        width: Math.max(0, panel.width - 2 * x)
        height: 52

        Action {
            id: back

            width: 28
            height: parent.height
            padding: 0
            Accessible.name: panel.editingFavorite ? "Cancel adding playlist" : "Back to Music"
            background: Item {
                Rectangle {
                    anchors.centerIn: parent
                    width: parent.width
                    height: 27
                    radius: 8
                    color: back.down ? "#38342f" : back.hovered || back.visualFocus ? "#2a2723" : "transparent"
                    Behavior on color { ColorAnimation { duration: 120 } }
                }
            }
            contentItem: Item {
                Shape {
                    anchors.centerIn: parent
                    width: 14
                    height: 16
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: back.hovered || back.visualFocus ? panel.ink : panel.muted
                        strokeWidth: 1.65
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        PathSvg { path: "M9.5 3.5 L5 8 L9.5 12.5" }
                    }
                }
            }
            onClicked: {
                if (panel.editingFavorite) {
                    if (panel.pinningFavorite)
                        panel.favoritePinCancelled()
                    panel.finishPin()
                } else
                    panel.closeRequested()
            }
        }
    }

    Grid {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.horizontalCenterOffset: 12
        anchors.verticalCenter: parent.verticalCenter
        anchors.verticalCenterOffset: -2
        columns: 3
        columnSpacing: 10
        rowSpacing: 8
        visible: !panel.editingFavorite

        Repeater {
            model: [{title: "Liked Songs", uri: "spotify:collection:tracks"}].concat(panel.playlists,
                panel.canAdd ? [{title: "Add", uri: ""}] : [])

            delegate: Item {
                id: card

                required property var modelData
                readonly property bool adding: !modelData.uri
                readonly property bool liked: modelData.uri === "spotify:collection:tracks"
                width: 84
                height: 66

                Controls.Button {
                    id: discButton

                    readonly property url coverUrl: panel.artwork?.[card.modelData.uri] || ""
                    anchors.fill: parent
                    padding: 0
                    hoverEnabled: true
                    text: card.modelData.title
                    Accessible.name: card.adding ? "Add playlist" : "Play " + text
                    background: Item {}
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    Controls.ToolTip {
                        visible: cardTitle.truncated && (discButton.hovered || discButton.visualFocus)
                        delay: 500
                        text: discButton.text
                        padding: 6
                        contentItem: Label { text: discButton.text; font.pixelSize: 13 }
                        background: Rectangle { color: "#24221f"; radius: 6 }
                    }

                    contentItem: Item {
                        Rectangle {
                            id: disc

                            anchors.horizontalCenter: parent.horizontalCenter
                            width: 46
                            height: width
                            radius: width / 2
                            color: card.liked ? "#2b3c32" : discButton.hovered ? "#3c3833" : "#292622"
                            scale: discButton.down ? 0.94 : 1
                            Behavior on scale { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            Behavior on color { ColorAnimation { duration: 140 } }

                            Label {
                                anchors.centerIn: parent
                                visible: !art.ready
                                text: card.liked ? "♥" : card.adding ? "+" : "♫"
                                color: panel.accent
                                font.pixelSize: 22
                            }

                            Canvas {
                                id: art

                                anchors.fill: parent
                                antialiasing: true
                                readonly property url source: discButton.coverUrl
                                property bool ready: false

                                function refreshCover(): void {
                                    if (!available)
                                        return
                                    ready = source.toString() !== "" && isImageLoaded(source)
                                    if (!ready && source.toString() !== "" && !isImageLoading(source))
                                        loadImage(source, Qt.size(128, 128))
                                    requestPaint()
                                }

                                onAvailableChanged: refreshCover()
                                onSourceChanged: refreshCover()
                                onImageLoaded: {
                                    ready = isImageLoaded(source)
                                    requestPaint()
                                }

                                onPaint: {
                                    const ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    if (!ready)
                                        return
                                    ctx.save()
                                    ctx.beginPath()
                                    ctx.arc(width / 2, height / 2, width / 2 - 0.5, 0, Math.PI * 2)
                                    ctx.clip()
                                    ctx.drawImage(source.toString(), 0, 0, width, height)
                                    ctx.restore()
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: parent.radius
                                color: "transparent"
                                border.width: discButton.visualFocus ? 2 : 1
                                border.color: discButton.hovered || discButton.visualFocus ? "#9abfa3"
                                    : card.adding ? "#5b534a" : "#30fff2e8"
                                Behavior on border.color { ColorAnimation { duration: 140 } }
                            }
                        }

                        Label {
                            id: cardTitle

                            anchors.top: disc.bottom
                            anchors.topMargin: 4
                            width: parent.width
                            horizontalAlignment: Text.AlignHCenter
                            elide: Text.ElideRight
                            text: discButton.text
                            color: panel.ink
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                        }
                    }
                    onClicked: {
                        if (card.adding) {
                            panel.editingFavorite = true
                            Qt.callLater(() => favoriteLink.forceActiveFocus())
                        } else {
                            panel.favoritePlayRequested(card.modelData.uri)
                        }
                    }
                }

                Action {
                    anchors.right: parent.right
                    anchors.rightMargin: 3
                    width: 19
                    height: 19
                    padding: 0
                    text: "×"
                    visible: !card.liked && !card.adding
                    opacity: discButton.hovered || discButton.activeFocus || hovered || activeFocus ? 1 : 0
                    enabled: opacity > 0
                    Accessible.name: "Remove " + card.modelData.title
                    onClicked: panel.favoriteRemoveRequested(card.modelData.uri)
                }
            }
        }
    }

    Label {
        anchors.left: header.left
        anchors.right: header.right
        anchors.bottom: parent.bottom
        anchors.bottomMargin: 8
        visible: !!text
        elide: Text.ElideRight
        text: panel.pinningFavorite ? "Fetching playlist…"
            : panel.editingFavorite ? panel.favoriteMessage : panel.favoriteMessage || panel.favoriteStatus
        color: panel.muted
        font.pixelSize: 11
    }

    Row {
        anchors.verticalCenter: parent.verticalCenter
        anchors.left: header.left
        anchors.right: header.right
        spacing: 8
        visible: panel.editingFavorite

        Field {
            id: favoriteLink

            width: Math.max(0, parent.width - pinButton.width - parent.spacing)
            placeholderText: "Paste Spotify playlist link"
            Accessible.name: "Spotify playlist link"
            maximumLength: 500
            enabled: !panel.pinningFavorite
            onTextEdited: panel.favoriteMessage = ""
            onAccepted: if (pinButton.enabled) panel.favoritePinRequested(text)
        }

        Action {
            id: pinButton

            width: 76
            height: favoriteLink.height
            text: panel.pinningFavorite ? "Adding…" : "Add"
            primary: true
            enabled: panel.canAdd && !panel.pinningFavorite && !!favoriteLink.text.trim()
            onClicked: panel.favoritePinRequested(favoriteLink.text)
        }
    }
}
