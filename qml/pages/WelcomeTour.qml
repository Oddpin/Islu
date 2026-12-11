pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import Quickshell
import Quickshell.Wayland

PanelWindow {
    id: tour

    required property bool opened
    required property bool interactive
    required property bool startupPreview
    required property bool offerStartup
    required property bool startupBusy
    required property string startupError
    required property int islandTop
    required property int restingOffset
    required property int restingWidth
    required property int restingHeight
    required property int expandedWidth
    required property int expandedHeight
    required property string compactText
    required property string homeTime
    required property string homePeriod
    required property real panelOpacity
    required property string homeDate
    required property string fontFamily
    required property string compactFontFamily
    signal dismissed(bool completed)
    signal startupAccepted()

    property bool finished: false
    property bool askingStartup: false
    property bool windowActive: false
    property real finishProgress: finished ? 1 : 0
    property real timeRemaining: 1
    property real closingProgress: 0
    readonly property bool closing: outro.running || closingProgress > 0
    property color accent: opening.item?.chapter?.color ?? "#c9d5ff"

    anchors.top: true
    anchors.bottom: true
    anchors.left: true
    anchors.right: true
    visible: windowActive
    color: "transparent"
    exclusionMode: ExclusionMode.Ignore
    WlrLayershell.namespace: "islu-welcome"
    WlrLayershell.layer: WlrLayer.Overlay
    WlrLayershell.keyboardFocus: opened ? WlrKeyboardFocus.Exclusive : WlrKeyboardFocus.None
    mask: Region { item: tour.opened ? stage : null }

    onOpenedChanged: {
        if (opened) {
            hideWindow.stop()
            closingProgress = 0
            finished = false
            askingStartup = false
            windowActive = true
            Qt.callLater(() => {
                if (startupPreview)
                    finish()
                else
                    stage.forceActiveFocus()
            })
        } else {
            autoClose.stop()
            outro.stop()
            hideWindow.restart()
        }
    }

    Behavior on accent { ColorAnimation { duration: 370 } }
    Behavior on finishProgress { NumberAnimation { duration: 420; easing.type: Easing.OutCubic } }

    Timer {
        id: hideWindow
        interval: 350
        onTriggered: tour.windowActive = false
    }

    NumberAnimation {
        id: autoClose
        target: tour
        property: "timeRemaining"
        from: 1
        to: 0
        duration: 5000
        onFinished: tour.startOutro()
    }

    NumberAnimation {
        id: outro
        target: tour
        property: "closingProgress"
        from: 0
        to: 1
        duration: 560
        easing.type: Easing.InOutCubic
        onFinished: tour.dismissed(true)
    }

    function captionText(caption: string, highlight: int, spokenWords: int): string {
        return caption.split(" ").map((word, index) => {
            const escaped = word.replace(/&/g, "&amp;").replace(/</g, "&lt;").replace(/>/g, "&gt;")
            const color = index === highlight ? Qt.lighter(accent, 1.12).toString()
                : index < spokenWords ? "#e6deeb" : "#a49cae"
            const text = index === highlight ? "<u>" + escaped + "</u>" : escaped
            return '<font color="' + color + '">' + text + "</font>"
        }).join(" ")
    }


    component EdgeLight: Rectangle {
        id: edge
        required property bool horizontal
        required property bool reverse

        gradient: Gradient {
            orientation: edge.horizontal ? Gradient.Vertical : Gradient.Horizontal
            GradientStop { position: edge.reverse ? 1 : 0; color: Qt.alpha(tour.accent, 0.43) }
            GradientStop { position: edge.reverse ? 0.89 : 0.11; color: Qt.alpha(tour.accent, 0.13) }
            GradientStop { position: edge.reverse ? 0.60 : 0.40; color: Qt.alpha(tour.accent, 0.025) }
            GradientStop { position: edge.reverse ? 0 : 1; color: Qt.alpha(tour.accent, 0) }
        }
    }

    component TourButton: Controls.Button {
        id: button
        property bool primary: false
        property string shortcut: ""

        implicitHeight: 42
        leftPadding: 17
        rightPadding: 17
        hoverEnabled: true
        Keys.onReturnPressed: button.click()
        Keys.onEnterPressed: button.click()

        contentItem: Item {
            implicitWidth: label.implicitWidth
            implicitHeight: label.implicitHeight

            Row {
                id: label
                anchors.centerIn: parent
                spacing: 10

                Text {
                    anchors.verticalCenter: parent.verticalCenter
                    text: button.text
                    font.family: tour.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.DemiBold
                    color: button.primary ? "#22182d" : "#d1c9d9"
                }

                Rectangle {
                    anchors.verticalCenter: parent.verticalCenter
                    visible: button.shortcut !== ""
                    width: keyLabel.implicitWidth + 14
                    height: 23
                    radius: 6
                    color: button.primary ? Qt.alpha("#22182d", 0.10) : Qt.alpha(tour.accent, 0.12)
                    border.color: button.primary ? Qt.alpha("#22182d", 0.28) : Qt.alpha(tour.accent, 0.32)

                    Text {
                        id: keyLabel
                        anchors.centerIn: parent
                        text: button.shortcut
                        font.family: tour.fontFamily
                        font.pixelSize: 12
                        font.weight: Font.Bold
                        color: button.primary ? "#22182d" : "#e6deeb"
                    }
                }
            }
        }
        background: Rectangle {
            radius: height / 2
            color: button.primary ? (button.hovered ? Qt.lighter(tour.accent, 1.1) : tour.accent)
                : button.hovered ? "#272132" : "transparent"
            border.color: button.primary ? "#faf3ff" : tour.accent
            border.width: button.visualFocus ? 2 : 0
            Behavior on color { ColorAnimation { duration: 150 } }
        }
    }

    FocusScope {
        id: stage
        anchors.fill: parent
        enabled: tour.opened
        focus: true
        opacity: tour.opened ? 1 : 0

        Keys.onPressed: event => {
            if (!tour.askingStartup || tour.startupBusy || event.isAutoRepeat
                || (event.modifiers & (Qt.ControlModifier | Qt.AltModifier | Qt.MetaModifier)))
                return

            if (event.key === Qt.Key_Y) {
                event.accepted = true
                tour.startupAccepted()
            } else if (event.key === Qt.Key_N) {
                event.accepted = true
                tour.completeStartupPrompt()
            }
        }

        Keys.onEscapePressed: {
            if (tour.askingStartup && !tour.startupBusy)
                tour.completeStartupPrompt()
            else if (!tour.askingStartup && !tour.closing)
                tour.dismissed(false)
        }

        Behavior on opacity { NumberAnimation { duration: 340; easing.type: Easing.OutCubic } }

        Item {
            id: frame
            anchors.fill: parent
            readonly property real thickness: Math.min(45, width / 14, height / 14)
            opacity: !tour.opened || tour.closing ? 0 : tour.finished ? 0.40 : tour.interactive ? 0.57 : 1

            Behavior on opacity { NumberAnimation { duration: 650; easing.type: Easing.OutCubic } }

            EdgeLight { horizontal: true; reverse: false; width: parent.width; height: frame.thickness }
            EdgeLight { horizontal: true; reverse: true; anchors.bottom: parent.bottom; width: parent.width; height: frame.thickness }
            EdgeLight { horizontal: false; reverse: false; width: frame.thickness; height: parent.height }
            EdgeLight { horizontal: false; reverse: true; anchors.right: parent.right; width: frame.thickness; height: parent.height }

            Rectangle {
                anchors.fill: parent
                anchors.margins: 1
                radius: 3
                color: "transparent"
                border.color: Qt.alpha(tour.accent, 0.49)
            }
        }

        Column {
            id: story
            anchors.top: parent.top
            anchors.topMargin: 0
            anchors.horizontalCenter: parent.horizontalCenter
            width: Math.min(580, parent.width - 36)
            spacing: 16

            Loader {
                id: opening
                width: story.width
                height: item?.stageHeight ?? 102
                active: tour.windowActive
                sourceComponent: tour.interactive ? interaction : walkthrough

                Component {
                    id: walkthrough
                    WelcomeWalkthrough {
                        playing: tour.opened && !tour.startupPreview
                        finishProgress: tour.finishProgress
                        closingProgress: tour.closingProgress
                        fontFamily: tour.fontFamily
                        compactFontFamily: tour.compactFontFamily
                        accent: tour.accent
                        islandTop: tour.islandTop
                        restingOffset: tour.restingOffset
                        restingWidth: tour.restingWidth
                        restingHeight: tour.restingHeight
                        expandedWidth: tour.expandedWidth
                        expandedHeight: tour.expandedHeight
                        compactText: tour.compactText
                        homeTime: tour.homeTime
                        homePeriod: tour.homePeriod
                        panelOpacity: tour.panelOpacity
                        homeDate: tour.homeDate
                        availableHeight: stage.height
                        onPlayed: tour.finish()
                    }
                }

                Component {
                    id: interaction
                    WelcomeInteraction {
                        playing: tour.opened
                        closingProgress: tour.closingProgress
                        fontFamily: tour.fontFamily
                        compactFontFamily: tour.compactFontFamily
                        accent: tour.accent
                        islandTop: tour.islandTop
                        restingOffset: tour.restingOffset
                        restingWidth: tour.restingWidth
                        restingHeight: tour.restingHeight
                        expandedWidth: tour.expandedWidth
                        expandedHeight: tour.expandedHeight
                        compactText: tour.compactText
                        homeTime: tour.homeTime
                        homePeriod: tour.homePeriod
                        panelOpacity: tour.panelOpacity
                        homeDate: tour.homeDate
                        onPlayed: tour.finish()
                    }
                }
            }

            Item {
                width: parent.width
                opacity: 1 - tour.finishProgress
                height: (caption.height + 14) * opacity
                visible: caption.currentLine !== "" && opacity > 0

                Rectangle {
                    anchors.centerIn: parent
                    width: caption.width + 22
                    height: parent.height
                    radius: 16
                    color: "#e614121a"
                    visible: caption.currentLine !== ""
                }

                Text {
                    id: caption
                    anchors.centerIn: parent
                    width: Math.min(parent.width - 22, implicitWidth)
                    readonly property string currentLine: tour.startupPreview ? "" : opening.item?.caption ?? ""
                    readonly property int currentWord: opening.item?.wordIndex ?? -1
                    text: tour.interactive ? currentLine
                        : tour.captionText(currentLine, currentWord, opening.item?.spokenWords ?? 0)
                    color: "#e6deeb"
                    textFormat: Text.StyledText
                    font.family: tour.fontFamily
                    font.pixelSize: tour.interactive ? 15 : stage.width < 520 ? 19 : 24
                    font.weight: Font.DemiBold
                    font.variableAxes: ({ "wght": 630 })
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    Accessible.name: currentLine
                }
            }

            Rectangle {
                anchors.horizontalCenter: parent.horizontalCenter
                width: Math.min(340, parent.width)
                height: startupChoices.implicitHeight + 32
                radius: 18
                color: "#17141e"
                border.color: Qt.alpha(tour.accent, 0.24)
                visible: tour.askingStartup
                opacity: tour.finishProgress

                Column {
                    id: startupChoices
                    anchors.centerIn: parent
                    width: parent.width - 32
                    spacing: 9

                    Text {
                        width: parent.width
                        text: "Open Islu on startup?"
                        color: "#f0edf4"
                        font.family: tour.fontFamily
                        font.pixelSize: 21
                        font.weight: Font.Bold
                        horizontalAlignment: Text.AlignHCenter
                        Accessible.role: Accessible.Heading
                    }

                    Text {
                        width: parent.width
                        text: tour.startupError || (tour.startupBusy ? "Setting up…" : "Change this anytime in Settings.")
                        color: tour.startupError ? "#f1b8b1" : "#c5bdd1"
                        font.family: tour.fontFamily
                        font.pixelSize: 14
                        horizontalAlignment: Text.AlignHCenter
                        wrapMode: Text.WordWrap
                    }

                    Row {
                        anchors.horizontalCenter: parent.horizontalCenter
                        spacing: 8

                        TourButton {
                            id: notNow
                            text: "Not now"
                            shortcut: "N"
                            Accessible.name: "Not now. Press N."
                            enabled: !tour.startupBusy
                            onClicked: tour.completeStartupPrompt()
                        }

                        TourButton {
                            text: "Allow"
                            shortcut: "Y"
                            Accessible.name: "Allow. Press Y."
                            primary: true
                            enabled: !tour.startupBusy
                            onClicked: tour.startupAccepted()
                        }
                    }
                }
            }

            Column {
                anchors.horizontalCenter: parent.horizontalCenter
                spacing: 8
                visible: tour.finished && !tour.askingStartup
                opacity: tour.finishProgress * Math.max(0, 1 - 3 * tour.closingProgress)

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "Tour complete"
                    font.family: tour.fontFamily
                    font.pixelSize: 22
                    font.weight: Font.Bold
                    color: "#f0edf4"
                    style: Text.Outline
                    styleColor: "#3014121a"
                    Accessible.role: Accessible.Heading
                }

                TourButton {
                    id: begin
                    anchors.horizontalCenter: parent.horizontalCenter
                    primary: true
                    text: "All set"
                    shortcut: "↵ Enter"
                    Accessible.name: text + ". Press Enter."
                    enabled: !tour.closing
                    onClicked: tour.startOutro()
                }

                Rectangle {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: begin.width - 18
                    height: 2
                    radius: 1
                    color: Qt.alpha(tour.accent, 0.20)

                    Rectangle {
                        width: parent.width * tour.timeRemaining
                        height: parent.height
                        radius: 1
                        color: Qt.alpha(tour.accent, 0.72)
                    }
                }
            }
        }

        TourButton {
            anchors.top: parent.top
            anchors.right: parent.right
            anchors.margins: 16
            text: "Skip"
            visible: !tour.finished
            onClicked: tour.dismissed(false)
        }
    }

    function finish(): void {
        if (!opened || finished)
            return

        finished = true
        if (offerStartup) {
            askingStartup = true
            Qt.callLater(() => notNow.forceActiveFocus())
        } else {
            completeStartupPrompt()
        }
    }

    function completeStartupPrompt(): void {
        askingStartup = false
        autoClose.restart()
        Qt.callLater(() => begin.forceActiveFocus())
    }

    function startupChangeFinished(success: bool): void {
        if (!opened || !askingStartup)
            return

        if (success)
            completeStartupPrompt()
        else
            Qt.callLater(() => notNow.forceActiveFocus())
    }

    function startOutro(): void {
        if (!opened || !finished || askingStartup || closing)
            return

        autoClose.stop()
        outro.start()
    }
}
