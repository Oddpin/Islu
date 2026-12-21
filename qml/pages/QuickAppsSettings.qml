pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Shapes
import "../components" as Ui

Item {
    id: page

    required property string fontFamily
    required property var selectedApps
    required property var catalog
    required property int limit
    required property color foreground
    required property color secondary
    required property color accent
    required property color groupColor
    required property color controlColor
    required property color dividerColor
    property bool saveFailed: false

    signal closeRequested()
    signal addRequested(string id)
    signal removeRequested(string id)

    property bool picking: false
    property bool searchEditing: false
    property real pickerReveal: picking ? 1 : 0
    readonly property bool canAdd: selectedApps.length < limit
    readonly property var results: {
        const selected = selectedApps.map(app => app.id)
        const terms = search.text.trim().toLocaleLowerCase().split(/\s+/).filter(Boolean)
        return catalog.filter(app => {
            if (selected.includes(app.id))
                return false
            const content = [app.name, app.genericName, app.id, String(app.keywords || "")]
                .join(" ").toLocaleLowerCase()
            return terms.every(term => content.includes(term))
        })
    }

    Behavior on pickerReveal {
        NumberAnimation { duration: 180; easing.type: Easing.InOutCubic }
    }

    function openPicker(): void {
        if (!canAdd)
            return
        search.clear()
        picking = true
        searchEditing = true
        Qt.callLater(() => { if (picking && enabled) search.forceActiveFocus() })
    }

    function releaseSearchFocus(): void {
        searchEditing = false
        search.focus = false
    }

    function closePicker(): void {
        picking = false
        releaseSearchFocus()
        search.clear()
    }

    function scrollBy(pixels: real): void {
        if (picking)
            appList.contentY = Math.max(0, Math.min(appList.contentHeight - appList.height,
                appList.contentY + pixels))
    }

    onResultsChanged: if (appList) appList.positionViewAtBeginning()

    TapHandler {
        enabled: page.searchEditing
        acceptedButtons: Qt.LeftButton
        gesturePolicy: TapHandler.DragThreshold
        onTapped: eventPoint => {
            if (!search.contains(search.mapFromItem(page, eventPoint.position)))
                Qt.callLater(page.releaseSearchFocus)
        }
    }

    component Glyph: Shape {
        id: glyph
        required property string path
        property color ink: page.secondary
        width: 18
        height: 18
        preferredRendererType: Shape.CurveRenderer
        ShapePath {
            strokeColor: glyph.ink
            strokeWidth: 1.5
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            joinStyle: ShapePath.RoundJoin
            PathSvg { path: glyph.path }
        }
    }

    component IconButton: Controls.Button {
        id: button
        required property string path
        property color activeInk: page.foreground
        width: 30
        height: 30
        padding: 0
        hoverEnabled: true
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        background: Rectangle {
            radius: 8
            color: button.down ? "#403b36" : button.hovered || button.visualFocus ? "#37332f" : "transparent"
            Behavior on color { ColorAnimation { duration: 120 } }
        }
        contentItem: Item {
            Glyph {
                anchors.centerIn: parent
                path: button.path
                ink: button.hovered || button.visualFocus ? button.activeInk : page.secondary
            }
        }
    }

    component AppDetails: Item {
        id: details
        required property var app

        Ui.QuickAppIcon {
            id: appIcon
            anchors.left: parent.left
            anchors.verticalCenter: parent.verticalCenter
            width: 27
            height: 27
            app: details.app
        }

        Column {
            anchors.left: appIcon.right
            anchors.leftMargin: 11
            anchors.right: parent.right
            anchors.verticalCenter: parent.verticalCenter
            spacing: 2

            Text {
                width: parent.width
                text: details.app.name
                color: page.foreground
                font.family: page.fontFamily
                font.pixelSize: 14
                font.weight: Font.Normal
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }

            Text {
                width: parent.width
                readonly property string subtitle: details.app.available === false ? "Unavailable"
                    : details.app.genericName || ""
                visible: subtitle !== "" && subtitle !== details.app.name
                text: subtitle
                color: page.secondary
                font.family: page.fontFamily
                font.pixelSize: 11
                elide: Text.ElideRight
                textFormat: Text.PlainText
            }
        }
    }

    IconButton {
        id: back
        x: 18
        y: 14
        path: "M11 4 L6 9 L11 14"
        Accessible.name: page.picking ? "Back to Quick Apps" : "Back to Settings"
        onClicked: {
            if (page.picking)
                page.closePicker()
            else
                page.closeRequested()
        }
    }

    Text {
        anchors.left: back.right
        anchors.leftMargin: 7
        anchors.verticalCenter: back.verticalCenter
        text: page.picking ? "Add app" : "Quick Apps"
        color: page.foreground
        font.family: page.fontFamily
        font.pixelSize: 19
        font.weight: Font.Medium
    }

    Text {
        anchors.right: parent.right
        anchors.rightMargin: 24
        anchors.verticalCenter: back.verticalCenter
        text: page.saveFailed ? "Couldn’t save" : page.selectedApps.length + " / " + page.limit
        color: page.saveFailed ? "#e7b5ad" : page.secondary
        font.family: page.fontFamily
        font.pixelSize: 12
        Accessible.name: page.saveFailed ? "Couldn’t save changes" : page.selectedApps.length + " of " + page.limit + " shortcuts"
    }

    Item {
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.top: back.bottom
        anchors.bottom: parent.bottom
        anchors.margins: 20
        anchors.topMargin: 17
        clip: true

        Column {
            width: parent.width
            spacing: 12
            opacity: 1 - page.pickerReveal
            visible: !page.picking || opacity > 0
            enabled: !page.picking
            transform: Translate { x: -10 * page.pickerReveal }

            Rectangle {
                id: selectedCard
                width: parent.width
                height: selectedRows.height
                radius: 12
                color: page.groupColor
                border.width: 1
                border.color: page.dividerColor
                visible: page.selectedApps.length > 0

                Column {
                    id: selectedRows
                    width: parent.width
                    Repeater {
                        model: page.selectedApps
                        delegate: Item {
                            id: selectedRow
                            required property var modelData
                            required property int index
                            width: selectedRows.width
                            height: 50

                            AppDetails {
                                anchors.left: parent.left
                                anchors.leftMargin: 13
                                anchors.right: remove.left
                                anchors.rightMargin: 8
                                height: parent.height
                                app: selectedRow.modelData
                            }

                            IconButton {
                                id: remove
                                anchors.right: parent.right
                                anchors.rightMargin: 10
                                anchors.verticalCenter: parent.verticalCenter
                                path: "M5 5 L13 13 M13 5 L5 13"
                                activeInk: "#e3aaa2"
                                Accessible.name: "Remove " + selectedRow.modelData.name
                                onClicked: page.removeRequested(selectedRow.modelData.id)
                            }

                            Rectangle {
                                x: 12
                                anchors.bottom: parent.bottom
                                width: parent.width - 24
                                height: 1
                                color: page.dividerColor
                                visible: selectedRow.index < page.selectedApps.length - 1
                            }
                        }
                    }
                }
            }

            Controls.Button {
                id: add
                width: parent.width
                height: 44
                padding: 0
                enabled: page.canAdd
                opacity: enabled ? 1 : 0.48
                hoverEnabled: true
                text: "Add app"
                Accessible.name: text
                HoverHandler { cursorShape: add.enabled ? Qt.PointingHandCursor : Qt.ArrowCursor }
                onClicked: page.openPicker()
                background: Rectangle {
                    radius: 11
                    color: add.hovered || add.visualFocus ? "#343832" : page.groupColor
                    border.width: 1
                    border.color: add.visualFocus ? page.accent : page.dividerColor
                    Behavior on color { ColorAnimation { duration: 130 } }
                }
                contentItem: Item {
                    Glyph {
                        anchors.left: parent.left
                        anchors.leftMargin: 14
                        anchors.verticalCenter: parent.verticalCenter
                        path: "M9 4 V14 M4 9 H14"
                        ink: page.accent
                    }
                    Text {
                        anchors.left: parent.left
                        anchors.leftMargin: 42
                        anchors.verticalCenter: parent.verticalCenter
                        text: add.text
                        color: page.accent
                        font.family: page.fontFamily
                        font.pixelSize: 14
                    }
                }
            }
        }

        Item {
            anchors.fill: parent
            opacity: page.pickerReveal
            visible: page.picking || opacity > 0
            enabled: page.picking
            transform: Translate { x: 10 * (1 - page.pickerReveal) }

            Controls.TextField {
                id: search
                width: parent.width
                height: 39
                leftPadding: 38
                rightPadding: 12
                placeholderText: "Search installed apps"
                placeholderTextColor: page.secondary
                color: page.foreground
                font.family: page.fontFamily
                font.pixelSize: 14
                selectByMouse: true
                Accessible.name: "Search installed apps"
                onPressed: {
                    page.searchEditing = true
                    forceActiveFocus()
                }
                onActiveFocusChanged: if (!activeFocus) page.searchEditing = false
                Keys.onEscapePressed: page.closePicker()
                onAccepted: {
                    if (page.results.length > 0) {
                        page.addRequested(page.results[0].id)
                        page.closePicker()
                    }
                }
                background: Rectangle {
                    radius: 10
                    color: page.controlColor
                    border.width: 1
                    border.color: search.activeFocus ? page.accent : page.dividerColor
                    Glyph {
                        x: 12
                        anchors.verticalCenter: parent.verticalCenter
                        path: "M12.5 7.5 A5 5 0 1 1 2.5 7.5 A5 5 0 1 1 12.5 7.5 M11 11 L15.5 15.5"
                    }
                }
            }

            ListView {
                id: appList
                anchors.top: search.bottom
                anchors.topMargin: 10
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.bottom: parent.bottom
                clip: true
                interactive: false
                boundsBehavior: Flickable.StopAtBounds
                model: page.results

                Controls.ScrollBar.vertical: Controls.ScrollBar {
                    width: 8
                    padding: 2
                    policy: appList.contentHeight > appList.height ? Controls.ScrollBar.AlwaysOn : Controls.ScrollBar.AlwaysOff
                    contentItem: Rectangle { radius: width / 2; color: "#6b675f" }
                }

                delegate: Controls.Button {
                    id: candidate
                    required property var modelData
                    width: appList.width - 9
                    height: 48
                    padding: 0
                    text: modelData.name
                    Accessible.name: "Add " + text
                    hoverEnabled: true
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    onClicked: {
                        page.addRequested(modelData.id)
                        page.closePicker()
                    }
                    background: Rectangle {
                        radius: 9
                        color: candidate.hovered || candidate.visualFocus ? "#34332e" : "transparent"
                        Behavior on color { ColorAnimation { duration: 120 } }
                    }
                    contentItem: Item {
                        AppDetails {
                            anchors.left: parent.left
                            anchors.leftMargin: 10
                            anchors.right: plus.left
                            anchors.rightMargin: 9
                            height: parent.height
                            app: candidate.modelData
                        }
                        Glyph {
                            id: plus
                            anchors.right: parent.right
                            anchors.rightMargin: 13
                            anchors.verticalCenter: parent.verticalCenter
                            path: "M9 4 V14 M4 9 H14"
                            ink: candidate.hovered ? page.accent : page.secondary
                        }
                    }
                }

                Text {
                    anchors.centerIn: parent
                    visible: page.results.length === 0
                    text: search.text.trim() ? "No matching apps" : "No available apps"
                    color: page.secondary
                    font.family: page.fontFamily
                    font.pixelSize: 13
                }
            }
        }
    }
}
