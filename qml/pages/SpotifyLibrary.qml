pragma ComponentBehavior: Bound
import QtQuick
import QtQuick.Controls.Basic as Controls

Item {
    id: panel

    required property string fontFamily
    required property var favorites
    required property string favoriteStatus
    required property var artwork
    signal closeRequested()
    signal favoritePinRequested(string name, string link)
    signal favoritePlayRequested(string uri)
    signal favoriteRemoveRequested(string uri)
    property string favoriteMessage: ""
    readonly property var libraryItems: [{title: "Liked Songs", uri: "spotify:collection:tracks"}].concat(favorites.slice(0, 5))
    property bool editingFavorite: false
    readonly property int preferredHeight: editingFavorite ? 195
        : (favorites.length >= 2 ? 194 : 123) + (favoriteStatus ? 22 : 0)
    readonly property color muted: "#b6afc4"
    readonly property color ink: "#f1edf7"
    readonly property color accent: "#d8c9fc"

    function finishPin(): void {
        favoriteName.clear()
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
        background: Rectangle {
            radius: 8
            color: action.primary ? (action.hovered ? "#e8ddff" : panel.accent)
                : action.hovered ? "#312a3c" : "#211d29"
            opacity: action.enabled ? 1 : 0.48
        }
        contentItem: Label {
            text: action.text
            color: action.primary ? "#261c33" : panel.ink
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
            font.weight: Font.DemiBold
        }
    }

    component Field: Controls.TextField {
        id: field
        height: 34
        padding: 8
        color: panel.ink
        placeholderTextColor: panel.muted
        font.family: panel.fontFamily
        font.pixelSize: 13
        selectByMouse: true
        background: Rectangle {
            radius: 9
            color: "#211d29"
            border.width: 1
            border.color: field.activeFocus ? "#9384ac" : "#383141"
        }
    }

    Item {
        id: header
        x: 18
        y: 10
        width: Math.max(0, parent.width - 36)
        height: 27

        Label {
            anchors.verticalCenter: parent.verticalCenter
            text: "Library"
            visible: !panel.editingFavorite
            font.pixelSize: 14
            font.weight: Font.DemiBold
        }

        Action {
            anchors.right: parent.right
            height: parent.height
            width: 27
            padding: 0
            text: "‹"
            Accessible.name: "Back to Media"
            onClicked: {
                if (panel.editingFavorite) panel.finishPin()
                else panel.closeRequested()
            }
        }
    }

    Grid {
        id: favoritesGrid

        anchors.top: header.bottom
        anchors.topMargin: 10
        anchors.horizontalCenter: parent.horizontalCenter
        columns: 3
        columnSpacing: 21
        rowSpacing: 12
        visible: !panel.editingFavorite
        readonly property real discSize: Math.max(0, Math.min(59, (panel.width - 50) / 3))
        Accessible.description: panel.favoriteStatus

        Repeater {
            model: panel.libraryItems

            delegate: Item {
                id: favorite

                required property var modelData
                readonly property bool liked: favorite.modelData.uri === "spotify:collection:tracks"
                readonly property bool highlighted: playFavorite.hovered || removeFavorite.hovered
                    || playFavorite.activeFocus || removeFavorite.activeFocus
                width: favoritesGrid.discSize
                height: width

                Controls.Button {
                    id: playFavorite

                    anchors.fill: parent
                    hoverEnabled: true
                    padding: 0
                    text: favorite.modelData.title
                    Accessible.name: "Play " + text
                    Controls.ToolTip.visible: hovered || visualFocus
                    Controls.ToolTip.delay: 350
                    Controls.ToolTip.text: favorite.modelData.title
                    scale: down ? 0.94 : 1
                    Behavior on scale { NumberAnimation { duration: 100 } }
                    background: Item {}
                    contentItem: Item {
                        Item {
                            anchors.centerIn: parent
                            width: Math.min(parent.width, parent.height)
                            height: width

                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                gradient: Gradient {
                                    GradientStop { position: 0; color: favorite.liked ? "#8971db" : "#38313e" }
                                    GradientStop { position: 1; color: favorite.liked ? "#49336e" : "#211a2c" }
                                }

                                Label {
                                    anchors.centerIn: parent
                                    text: favorite.liked ? "♥" : "♫"
                                    color: favorite.liked ? "#fff7ff" : panel.accent
                                    font.pixelSize: favorite.liked ? 27 : 20
                                    visible: !roundCover.ready
                                }
                            }

                            Canvas {
                                id: roundCover

                                readonly property url coverUrl: panel.artwork?.[favorite.modelData.uri] || ""
                                property bool ready: false
                                anchors.fill: parent
                                antialiasing: true

                                function refreshCover(): void {
                                    if (!available)
                                        return
                                    ready = coverUrl.toString() !== "" && isImageLoaded(coverUrl)
                                    if (!ready && coverUrl.toString() !== "" && !isImageLoading(coverUrl))
                                        loadImage(coverUrl, Qt.size(128, 128))
                                    requestPaint()
                                }

                                onAvailableChanged: refreshCover()
                                onCoverUrlChanged: refreshCover()
                                onImageLoaded: {
                                    ready = isImageLoaded(coverUrl)
                                    requestPaint()
                                }
                                onWidthChanged: requestPaint()

                                onPaint: {
                                    const ctx = getContext("2d")
                                    ctx.clearRect(0, 0, width, height)
                                    if (!ready || width <= 0)
                                        return
                                    ctx.save()
                                    ctx.beginPath()
                                    ctx.arc(width / 2, width / 2, width / 2 - 0.5, 0, Math.PI * 2)
                                    ctx.clip()
                                    ctx.drawImage(coverUrl.toString(), 0, 0, width, height)
                                    ctx.restore()
                                }
                            }

                            Rectangle {
                                anchors.fill: parent
                                radius: width / 2
                                color: "transparent"
                                border.width: 1
                                border.color: favorite.highlighted ? "#d8c9fc" : "#53505b"
                                Behavior on border.color { ColorAnimation { duration: 140 } }
                            }
                        }
                    }
                    onClicked: {
                        panel.favoriteMessage = ""
                        panel.favoritePlayRequested(favorite.modelData.uri)
                    }
                }

                Action {
                    id: removeFavorite

                    anchors.right: parent.right
                    anchors.top: parent.top
                    width: 17
                    height: width
                    padding: 0
                    text: "×"
                    visible: !favorite.liked
                    opacity: favorite.highlighted ? 1 : 0
                    enabled: favorite.highlighted
                    Accessible.name: "Remove " + favorite.modelData.title
                    onClicked: panel.favoriteRemoveRequested(favorite.modelData.uri)
                }
            }
        }

        Controls.Button {
            id: addFavorite

            visible: panel.favorites.length < 5
            width: favoritesGrid.discSize
            height: width
            hoverEnabled: true
            padding: 0
            Accessible.name: "Add favorite"
            background: Rectangle {
                radius: width / 2
                color: addFavorite.hovered || addFavorite.activeFocus ? "#282131" : "#18141e"
                border.width: 1
                border.color: addFavorite.hovered || addFavorite.activeFocus ? "#8c79a6" : "#3a3145"
            }
            contentItem: Label {
                text: "+"
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
                font.pixelSize: 23
                color: panel.accent
            }
            onClicked: {
                panel.favoriteMessage = ""
                panel.editingFavorite = true
                Qt.callLater(() => favoriteLink.forceActiveFocus())
            }
        }
    }

    Label {
        anchors.horizontalCenter: parent.horizontalCenter
        anchors.top: favoritesGrid.bottom
        anchors.topMargin: 8
        visible: favoritesGrid.visible && !!panel.favoriteStatus
        width: parent.width - 24
        horizontalAlignment: Text.AlignHCenter
        elide: Text.ElideRight
        text: panel.favoriteStatus
        color: panel.muted
        font.pixelSize: 11
    }

    Column {
        anchors.top: header.bottom
        anchors.topMargin: 13
        anchors.left: header.left
        anchors.right: header.right
        spacing: 8
        visible: panel.editingFavorite

        Label { text: "Add favorite"; font.weight: Font.DemiBold; font.pixelSize: 15 }
        Field {
            id: favoriteLink
            width: parent.width
            placeholderText: "Paste a Spotify link"
            Accessible.name: "Spotify link"
            maximumLength: 500
            onTextEdited: panel.favoriteMessage = ""
            onAccepted: favoriteName.forceActiveFocus()
        }
        Row {
            width: parent.width
            spacing: 6
            Field {
                id: favoriteName
                width: Math.max(0, parent.width - pinButton.width - parent.spacing)
                placeholderText: "Name"
                Accessible.name: "Favorite name"
                maximumLength: 48
                onTextEdited: panel.favoriteMessage = ""
                onAccepted: panel.favoritePinRequested(text, favoriteLink.text)
            }
            Action {
                id: pinButton
                height: favoriteName.height
                text: "Pin"
                primary: true
                enabled: !!favoriteName.text.trim() && !!favoriteLink.text.trim()
                onClicked: panel.favoritePinRequested(favoriteName.text, favoriteLink.text)
            }
        }
        Label {
            width: parent.width
            wrapMode: Text.WordWrap
            visible: panel.favoriteMessage.length > 0
            color: panel.muted
            font.pixelSize: 11
            text: panel.favoriteMessage
        }
    }
}
