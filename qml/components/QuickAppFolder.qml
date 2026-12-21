pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import Quickshell

Item {
    id: folder

    required property var entries
    required property real launchHeight
    required property real homeRightInset
    required property string homeTheme
    property real lowOpacityContrast: 0
    readonly property var themeColors: ({
        earlyMorning: { surface: "#30333d", ink: "#d5c7bf" },
        morning:      { surface: "#3d3831", ink: "#e2d1b7" },
        afternoon:    { surface: "#494137", ink: "#ebdbc3" },
        evening:      { surface: "#43323d", ink: "#e2c2bf" },
        night:        { surface: "#282f44", ink: "#c4cfe9" },
        midnight:     { surface: "#221e2a", ink: "#c9bdd8" }
    })[homeTheme] ?? { surface: "#171719", ink: "#dbdadd" }
    readonly property color dockColor: themeColors.surface
    readonly property color iconColor: themeColors.ink
    readonly property int sideGap: 14
    readonly property int railWidth: 50
    readonly property int rowHeight: 40
    readonly property int railPadding: 5
    readonly property real railHeight: entries.length * rowHeight + 2 * railPadding
    readonly property real railTop: Math.max(-8, (launchHeight - railHeight) / 2)
    readonly property real landingTop: Math.min(0, railTop)
    readonly property alias launchArea: landing
    readonly property alias launchHovered: landingPointer.hovered
    readonly property bool launchVisible: opened || revealProgress > 0
    property bool opened: false
    property bool railHovered: false
    property real hoverY: 0
    property real hoverAmount: railHovered ? 1 : 0
    property real revealProgress: opened ? 1 : 0

    width: 43
    height: 43

    Behavior on revealProgress {
        NumberAnimation {
            duration: folder.opened ? 350 : 235
            easing.type: Easing.Linear
        }
    }

    Behavior on hoverY {
        enabled: folder.hoverAmount > 0.02
        SmoothedAnimation { velocity: 1600; maximumEasingTime: 80 }
    }

    Behavior on hoverAmount {
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }

    onEnabledChanged: {
        if (!enabled) {
            reveal.stop()
            dismiss.stop()
            opened = false
            railHovered = false
        }
    }

    onEntriesChanged: {
        railHovered = false
        if (!entries.length) {
            reveal.stop()
            dismiss.stop()
            opened = false
        }
    }

    function refreshHover(): void {
        if (!enabled)
            return
        if (pointer.hovered || landingPointer.hovered) {
            dismiss.stop()
            if (!opened && pointer.hovered)
                reveal.restart()
        } else {
            reveal.stop()
            if (opened)
                dismiss.restart()
        }
    }

    function updateRailHover(): void {
        if (!enabled || !opened || !landingPointer.hovered || !entries.length) {
            railHovered = false
            return
        }
        const position = landingPointer.point.position
        const insideRail = position.x >= rail.x - 1 && position.x <= rail.x + rail.width + 1
            && position.y >= rail.y && position.y <= rail.y + rail.height
        if (insideRail) {
            const index = Math.max(0, Math.min(entries.length - 1,
                Math.floor((position.y - rail.y - railPadding) / rowHeight)))
            hoverY = position.y + 0.4 * (rowCenter(index) - position.y)
        }
        railHovered = insideRail
    }

    function rowCenter(index: int): real {
        return rail.y + railPadding + (index + 0.5) * rowHeight
    }

    function hoverInfluence(center: real): real {
        const distance = Math.min(1, Math.abs(center - hoverY) / (rowHeight * 1.65))
        return hoverAmount * (1 + Math.cos(Math.PI * distance)) / 2
    }

    function hoverDisplacement(center: real): real {
        const distance = (center - hoverY) / rowHeight
        return hoverAmount * 14 * distance * Math.exp(-distance * distance)
    }

    HoverHandler {
        id: pointer
        onHoveredChanged: folder.refreshHover()
    }

    Timer {
        id: reveal
        interval: 110
        onTriggered: folder.opened = true
    }
    Timer {
        id: dismiss
        interval: 155
        onTriggered: folder.opened = false
    }

    Controls.Button {
        anchors.right: parent.right
        width: folder.width
        height: parent.height
        Accessible.name: "Quick apps"
        background: Rectangle {
            anchors.centerIn: parent
            width: 32; height: 32
            radius: 11
            color: Qt.alpha(Qt.tint(folder.dockColor, Qt.alpha(folder.iconColor, folder.opened || pointer.hovered ? 0.16 : 0.07)),
                folder.opened || pointer.hovered ? 0.95 : 0.44 + 0.28 * folder.lowOpacityContrast)
            Behavior on color { ColorAnimation { duration: 140 } }
        }

        contentItem: Item {
            Grid {
                anchors.centerIn: parent
                columns: 2
                spacing: 3

                Repeater {
                    model: 4
                    delegate: Rectangle {
                        width: 6
                        height: 6
                        radius: 2
                        color: "transparent"
                        border.color: Qt.alpha(folder.iconColor,
                            folder.opened || pointer.hovered ? 1 : 0.78 + 0.22 * folder.lowOpacityContrast)
                    }
                }
            }
        }

        onClicked: {
            reveal.stop()
            dismiss.stop()
            folder.opened = !folder.opened
        }
    }

    Item {
        id: landing
        anchors.left: folder.right
        y: folder.landingTop - folder.y
        width: folder.homeRightInset + folder.sideGap + folder.railWidth + 4
        height: Math.max(folder.launchHeight, folder.railTop + folder.railHeight) - folder.landingTop
        visible: folder.launchVisible

        HoverHandler {
            id: landingPointer
            enabled: folder.enabled && folder.opened
            blocking: false
            onPointChanged: folder.updateRailHover()
            onHoveredChanged: {
                folder.updateRailHover()
                folder.refreshHover()
            }
        }

        Rectangle {
            id: rail
            x: folder.homeRightInset + folder.sideGap
            y: folder.railTop - folder.landingTop
            width: folder.railWidth
            height: folder.railHeight
            radius: width / 2
            antialiasing: true
            readonly property real fade: Math.max(0, (folder.revealProgress - 0.22) / 0.78)
            opacity: fade * fade * (3 - 2 * fade)
            gradient: Gradient {
                GradientStop { position: 0; color: Qt.tint(folder.dockColor, Qt.alpha(folder.iconColor, 0.06)) }
                GradientStop { position: 1; color: folder.dockColor }
            }
        }

        Repeater {
            model: folder.entries

            delegate: Controls.Button {
                id: entryButton
                required property var modelData
                required property int index

                readonly property real delay: 0.095 * index
                readonly property real phase: Math.max(0, Math.min(1, (folder.revealProgress - delay) / (1 - delay)))
                readonly property real travel: phase * phase * (3 - 2 * phase)
                readonly property real startX: -folder.width / 2
                readonly property real endX: rail.x + rail.width / 2
                readonly property real startY: folder.y - folder.landingTop + folder.height / 2
                readonly property real endY: folder.rowCenter(index)
                property real keyboardEmphasis: visualFocus && !folder.railHovered ? 1 : 0
                readonly property real emphasis: Math.max(folder.hoverInfluence(endY), keyboardEmphasis)

                Behavior on keyboardEmphasis {
                    NumberAnimation { duration: 160; easing.type: Easing.OutCubic }
                }

                width: rail.width
                height: folder.rowHeight
                x: startX + (endX - startX) * travel - width / 2
                y: startY + (endY - startY) * travel - height / 2
                opacity: Math.min(1, travel * 2)
                scale: 0.72 + 0.28 * travel
                enabled: folder.opened && phase > 0.92
                padding: 0
                hoverEnabled: true
                Accessible.name: modelData.name
                HoverHandler { cursorShape: Qt.PointingHandCursor; blocking: false }

                background: Item {}

                contentItem: Item {
                    QuickAppIcon {
                        anchors.centerIn: parent
                        width: 29 + 8 * entryButton.emphasis
                        height: width
                        rasterSize: 40
                        app: ({name: entryButton.modelData.name,
                            iconUrl: Quickshell.iconPath(entryButton.modelData.icon || "application-x-executable", true)})

                        transform: Translate {
                            x: 2.5 * entryButton.emphasis
                            y: folder.hoverDisplacement(entryButton.endY)
                        }
                    }
                }

                onClicked: {
                    folder.opened = false
                    entryButton.modelData.execute()
                }
            }
        }
    }
}
