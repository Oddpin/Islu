pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Shapes
import "../services" as Services
import "../components" as Ui

Item {
    id: panel

    required property Services.AlarmClock alarm
    required property string fontFamily
    required property string digitsFamily
    required property bool use24Hour
    readonly property color ink: "#f2eee8"
    readonly property color muted: "#a59f98"
    readonly property color accent: "#dfbf96"
    property int hour: (new Date().getHours() + 1) % 24
    property int minute: 0
    property bool editingAlarm: false
    property real editorReveal: editingAlarm ? 1 : 0
    Behavior on editorReveal { NumberAnimation { duration: 170; easing.type: Easing.InOutSine } }
    property int editingId: 0
    property int repeatDays: 0
    property int previousRepeatDays: 31
    onRepeatDaysChanged: if (repeatDays !== 0) previousRepeatDays = repeatDays
    readonly property var dayNames: ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]
    readonly property var shortDayNames: ["Mo", "Tu", "We", "Th", "Fr", "Sa", "Su"]
    property real clockNow: Date.now()
    readonly property real scrollLimit: Math.max(0, alarmList.contentHeight - alarmList.height)

    onVisibleChanged: {
        if (visible) clockNow = Date.now()
        else editingAlarm = false
    }
    Timer {
        interval: 15000
        running: panel.visible && !panel.alarm.ringing
        repeat: true
        onTriggered: panel.clockNow = Date.now()
    }
    Connections {
        target: panel.alarm
        function onRingingChanged() { panel.editingAlarm = false }
    }

    function repeatLabel(days: int): string {
        if (days === 0) return "Once"
        if (days === 127) return "Every day"
        if (days === 31) return "Mon–Fri"
        const selected = dayNames.filter((_, index) => days & (1 << index))
        return selected.map(day => day.slice(0, selected.length <= 3 ? 3 : 2)).join(" ")
    }

    function onceDate(timestamp: real): string {
        const day = new Date(timestamp)
        const today = new Date(clockNow)
        if (day.toDateString() === today.toDateString()) return "Today"
        today.setDate(today.getDate() + 1)
        if (day.toDateString() === today.toDateString()) return "Tomorrow"
        return Qt.formatDate(day, "ddd, d MMM")
    }

    function beginEdit(id: int, selectedHour: int, selectedMinute: int, days: int): void {
        clockNow = Date.now()
        editingId = id
        hour = selectedHour
        minute = selectedMinute
        previousRepeatDays = days || 31
        repeatDays = days
        editingAlarm = true
    }

    function newAlarm(): void {
        const now = new Date()
        beginEdit(0, (now.getHours() + 1) % 24, 0, 0)
    }

    function containsScrollPoint(position: point): bool {
        return !editingAlarm && !alarm.ringing && scrollLimit > 0
            && alarmList.contains(alarmList.mapFromItem(panel, position))
    }

    function scrollBy(delta: real): void {
        alarmList.contentY = Math.max(alarmList.originY,
            Math.min(alarmList.originY + scrollLimit, alarmList.contentY + delta))
    }

    function formatHour(value: int): string {
        return String(use24Hour ? value : value % 12 || 12).padStart(2, "0")
    }

    function timeUntil(timestamp: real): string {
        const minutes = Math.max(0, Math.ceil((timestamp - clockNow) / 60000))
        if (minutes === 0) return "Now"
        if (minutes >= 1440) {
            const days = Math.floor(minutes / 1440)
            const hours = Math.floor(minutes % 1440 / 60)
            return "In " + days + "d" + (hours ? " " + hours + "h" : "")
        }
        const hours = Math.floor(minutes / 60)
        const remainder = minutes % 60
        return "In " + (hours ? hours + "h" + (remainder ? " " + remainder + "m" : "") : remainder + "m")
    }

    function adjust(unit: int, direction: int): void {
        if (unit === 0) hour = (hour + direction + 24) % 24
        else minute = (minute + direction + 60) % 60
    }

    component AlarmAction: Controls.Button {
        id: action
        property bool primary: false
        padding: 0
        hoverEnabled: true
        focusPolicy: Qt.NoFocus
        HoverHandler { cursorShape: Qt.PointingHandCursor }
        background: Rectangle {
            radius: 9
            color: action.hovered ? "#39312a" : action.primary ? "#30281f" : "transparent"
            Behavior on color { ColorAnimation { duration: 130 } }
        }
        contentItem: Text {
            text: action.text
            font.family: panel.fontFamily
            font.pixelSize: 13
            font.weight: action.primary ? Font.Medium : Font.Normal
            color: action.hovered ? panel.ink : action.primary ? panel.accent : panel.muted
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }


    Item {
        id: overview
        anchors.horizontalCenter: parent.horizontalCenter
        width: Math.min(336, parent.width)
        height: Math.min(180, parent.height)
        opacity: panel.alarm.ringing ? 0 : (1 - panel.editorReveal)
            * Math.max(0, Math.min(1, (230 - parent.height) / 50))
            * Math.max(0, Math.min(1, (parent.height - 128) / 44))
        visible: opacity > 0
        enabled: !panel.editingAlarm && !panel.alarm.ringing && opacity > 0.8

        Item {
            anchors.horizontalCenter: parent.horizontalCenter
            y: (alarmList.y + addAlarm.y - height) / 2
            width: 60; height: 60
            visible: panel.alarm.entries.count === 0

            Ui.AlarmDial {
                accent: panel.accent
                anchors.fill: parent
                active: true
                hours: new Date(panel.clockNow).getHours()
                minutes: new Date(panel.clockNow).getMinutes()
            }

        }

        AlarmAction {
            id: addAlarm
            anchors.horizontalCenter: parent.horizontalCenter
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 9
            width: 112; height: 27
            primary: true
            text: "+ Add alarm"
            Accessible.name: "Add alarm"
            onClicked: panel.newAlarm()
        }

        ListView {
            id: alarmList

            anchors.left: parent.left
            anchors.right: parent.right
            anchors.top: parent.top
            anchors.bottom: addAlarm.top
            anchors.leftMargin: 19
            anchors.rightMargin: 20
            anchors.topMargin: 44
            anchors.bottomMargin: 2
            clip: true
            interactive: false
            spacing: 1
            model: panel.alarm.entries

            Controls.ScrollBar.vertical: Controls.ScrollBar {
                policy: panel.scrollLimit > 0 ? Controls.ScrollBar.AlwaysOn : Controls.ScrollBar.AlwaysOff
                width: 5
                leftPadding: 1
                rightPadding: 1
                interactive: true
                background: Item {}
                contentItem: Rectangle { radius: 2; color: "#69625a" }
            }

            delegate: Controls.ItemDelegate {
                id: alarmRow

                required property int index
                required property int alarmId
                required property int alarmHour
                required property int alarmMinute
                required property int repeatDays
                required property real nextAt
                required property bool alarmEnabled
                readonly property bool upcoming: alarmId === panel.alarm.nextAlarmId
                readonly property string moment: alarmHour >= 5 && alarmHour < 8 ? "sunrise"
                    : alarmHour >= 8 && alarmHour < 18 ? "sun"
                    : alarmHour >= 18 && alarmHour < 20 ? "sunset" : "moon"
                readonly property color momentInk: !alarmEnabled ? "#877d74"
                    : moment === "moon" ? "#b8bfcf" : moment === "sunset" ? "#cba49b" : "#d8ba93"

                width: alarmList.width - (panel.scrollLimit > 0 ? 7 : 0)
                height: 32
                padding: 0
                hoverEnabled: true
                text: panel.formatHour(alarmHour) + ":" + String(alarmMinute).padStart(2, "0")
                Accessible.name: "Edit alarm " + text
                onClicked: panel.beginEdit(alarmId, alarmHour, alarmMinute, repeatDays)
                HoverHandler { cursorShape: Qt.PointingHandCursor }

                background: Rectangle {
                    radius: 10
                    color: alarmRow.hovered ? "#25211d" : "transparent"
                    Behavior on color { ColorAnimation { duration: 120 } }
                }

                contentItem: Item {
                    Rectangle {
                        x: 10
                        y: alarmRow.index === 0 ? parent.height / 2 : 0
                        width: 1
                        height: alarmRow.index === 0 && alarmRow.index === alarmList.count - 1 ? 0
                            : alarmRow.index === 0 ? parent.height / 2 + alarmList.spacing
                            : alarmRow.index === alarmList.count - 1 ? parent.height / 2
                            : parent.height + alarmList.spacing
                        color: "#4e4238"
                    }

                    Rectangle {
                        x: 0
                        anchors.verticalCenter: parent.verticalCenter
                        width: 21; height: 21; radius: width / 2
                        color: alarmRow.upcoming ? "#372c21" : "#27231f"
                        antialiasing: true

                        Shape {
                            anchors.centerIn: parent
                            width: 16; height: 16
                            preferredRendererType: Shape.CurveRenderer
                            ShapePath {
                                strokeColor: alarmRow.momentInk
                                strokeWidth: 1.15
                                fillColor: "transparent"
                                capStyle: ShapePath.RoundCap
                                joinStyle: ShapePath.RoundJoin
                                PathSvg {
                                    path: alarmRow.moment === "moon" ? "M10.7 2.5 A5.5 5.5 0 1 0 13.5 10.8 A5.5 5.5 0 0 1 10.7 2.5 Z"
                                        : alarmRow.moment === "sun" ? "M8 4.8 A3.2 3.2 0 1 0 8 11.2 A3.2 3.2 0 1 0 8 4.8 M8 1.5 V3 M8 13 V14.5 M1.5 8 H3 M13 8 H14.5 M3.4 3.4 L4.5 4.5 M11.5 11.5 L12.6 12.6 M3.4 12.6 L4.5 11.5 M11.5 4.5 L12.6 3.4"
                                        : "M1.5 12 H14.5 M4 10 A4 4 0 0 1 12 10 M8 2 V5 M3 4.5 L4.5 6 M13 4.5 L11.5 6 M1.5 9 H2.5 M13.5 9 H14.5"
                                }
                            }
                        }
                    }

                    Row {
                        x: 31
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 4

                        Text {
                            id: alarmTime
                            text: alarmRow.text
                            color: alarmRow.upcoming ? panel.accent : alarmRow.alarmEnabled ? panel.ink : "#8d857d"
                            font.family: panel.digitsFamily
                            font.pixelSize: 24
                            font.weight: Font.Medium
                            font.features: ({ "tnum": 1 })
                        }
                        Text {
                            anchors.baseline: alarmTime.baseline
                            visible: !panel.use24Hour
                            text: alarmRow.alarmHour < 12 ? "AM" : "PM"
                            color: alarmRow.alarmEnabled ? panel.muted : "#817970"
                            font.family: panel.fontFamily
                            font.pixelSize: 10
                        }
                    }

                    Column {
                        id: alarmDetails
                        x: 147
                        width: Math.max(0, toggle.x - x - 5)
                        anchors.verticalCenter: parent.verticalCenter
                        spacing: 2

                        Text {
                            width: parent.width
                            text: alarmRow.repeatDays === 0 && alarmRow.alarmEnabled && alarmRow.nextAt > 0
                                ? panel.onceDate(alarmRow.nextAt) + " · Once" : panel.repeatLabel(alarmRow.repeatDays)
                            color: alarmRow.alarmEnabled ? panel.muted : "#817970"
                            font.family: panel.fontFamily
                            font.pixelSize: 11
                            elide: Text.ElideRight
                        }
                        Text {
                            width: parent.width
                            visible: alarmRow.upcoming
                            text: panel.timeUntil(panel.alarm.nextAlarmAt)
                            color: panel.accent
                            font.family: panel.fontFamily
                            font.pixelSize: 10
                            elide: Text.ElideRight
                        }
                    }

                    Controls.Switch {
                        id: toggle

                        anchors.right: parent.right
                        anchors.rightMargin: 2
                        anchors.verticalCenter: parent.verticalCenter
                        width: 43
                        height: 30
                        padding: 0
                        hoverEnabled: true
                        focusPolicy: Qt.NoFocus
                        checked: alarmRow.alarmEnabled
                        Accessible.name: (checked ? "Disable alarm " : "Enable alarm ") + alarmRow.text
                        onToggled: panel.alarm.setEnabled(alarmRow.alarmId, checked)
                        background: Item {}
                        contentItem: Item {}
                        indicator: Rectangle {
                            anchors.centerIn: parent
                            width: 32
                            height: 18
                            radius: height / 2
                            color: toggle.checked ? "#687b69" : "#36312b"
                            Behavior on color { ColorAnimation { duration: 140 } }
                            Rectangle {
                                width: 12
                                height: 12
                                radius: width / 2
                                anchors.verticalCenter: parent.verticalCenter
                                x: toggle.checked ? parent.width - width - 3 : 3
                                color: toggle.checked ? "#e0e6db" : "#a59b8f"
                                Behavior on x { NumberAnimation { duration: 140; easing.type: Easing.OutCubic } }
                            }
                        }
                    }
                }
            }
        }
    }

    Item {
        id: editor
        anchors.fill: parent
        readonly property real scaleY: Math.min(1, Math.max(0.55, height / 360))
        readonly property real inset: Math.min(26, width * 0.065)
        readonly property real nextAt: panel.alarm.nextOccurrence(panel.hour, panel.minute, panel.repeatDays, panel.clockNow)
        opacity: panel.alarm.ringing ? 0 : panel.editorReveal
            * Math.max(0, Math.min(1, (height - 195) / 60))
        visible: opacity > 0
        enabled: panel.editingAlarm && !panel.alarm.ringing && opacity > 0.8

        Text {
            x: editor.inset
            y: 20 * editor.scaleY
            text: panel.editingId > 0 ? "Edit alarm" : "New alarm"
            font.family: panel.fontFamily
            font.pixelSize: 18
            font.weight: Font.Medium
            color: panel.ink
        }

        Controls.Button {
            id: closeEditor
            anchors.right: parent.right
            anchors.rightMargin: editor.inset - 4
            y: 13 * editor.scaleY
            width: 36; height: 36
            padding: 0
            hoverEnabled: true
            focusPolicy: Qt.NoFocus
            Accessible.name: "Cancel alarm edit"
            onClicked: panel.editingAlarm = false
            HoverHandler { cursorShape: Qt.PointingHandCursor }
            background: Rectangle {
                radius: width / 2
                color: closeEditor.hovered ? "#302923" : "transparent"
                Behavior on color { ColorAnimation { duration: 130 } }
            }
            contentItem: Item {
                Shape {
                    anchors.centerIn: parent
                    width: 16; height: 16
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeWidth: 1.5
                        strokeColor: closeEditor.hovered ? panel.ink : panel.muted
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        PathSvg { path: "M4 4 L12 12 M12 4 L4 12" }
                    }
                }
            }
        }

        Row {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 53 * editor.scaleY
            spacing: 15

            Item {
                id: timeGroup
                width: picker.width
                height: picker.height
                Row {
                    id: picker
                    spacing: 14
                    Repeater {
                        model: [0, 1]
                        delegate: Item {
                            id: dial
                            required property int modelData
                            width: 76
                            height: 112 * editor.scaleY

                            Text {
                                anchors.centerIn: parent
                                text: dial.modelData === 0 ? panel.formatHour(panel.hour) : String(panel.minute).padStart(2, "0")
                                font.family: panel.digitsFamily
                                font.pixelSize: 52 * editor.scaleY
                                font.weight: Font.Medium
                                font.variableAxes: ({ "wght": 530 })
                                font.features: ({ "tnum": 1 })
                                color: panel.ink
                            }

                            WheelHandler {
                                target: null
                                acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                                onWheel: event => {
                                    const delta = event.angleDelta.y || event.pixelDelta.y
                                    if (delta !== 0) panel.adjust(dial.modelData, delta > 0 ? 1 : -1)
                                }
                            }

                            Repeater {
                                model: [1, -1]
                                delegate: Controls.Button {
                                    id: adjustButton
                                    required property int modelData
                                    anchors.horizontalCenter: parent.horizontalCenter
                                    y: modelData > 0 ? 0 : parent.height - height
                                    width: 64
                                    height: 28 * editor.scaleY
                                    padding: 0
                                    hoverEnabled: true
                                    focusPolicy: Qt.NoFocus
                                    autoRepeat: true
                                    Accessible.name: (modelData > 0 ? "Increase " : "Decrease ") + (dial.modelData === 0 ? "hour" : "minute")
                                    onClicked: panel.adjust(dial.modelData, modelData)
                                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                                    background: Rectangle {
                                        radius: 9
                                        color: adjustButton.hovered ? "#302923" : "transparent"
                                    }
                                    contentItem: Item {
                                        Shape {
                                            anchors.centerIn: parent
                                            width: 16; height: 14
                                            preferredRendererType: Shape.CurveRenderer
                                            ShapePath {
                                                strokeWidth: 1.6
                                                strokeColor: adjustButton.hovered ? panel.ink : panel.muted
                                                fillColor: "transparent"
                                                capStyle: ShapePath.RoundCap
                                                joinStyle: ShapePath.RoundJoin
                                                PathSvg { path: adjustButton.modelData > 0 ? "M3 9 L8 4 L13 9" : "M3 5 L8 10 L13 5" }
                                            }
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
                Text {
                    anchors.centerIn: parent
                    text: ":"
                    color: panel.muted
                    font.family: panel.digitsFamily
                    font.pixelSize: 43 * editor.scaleY
                }
            }

            Column {
                visible: !panel.use24Hour
                anchors.verticalCenter: parent.verticalCenter
                spacing: 3
                Repeater {
                    model: ["AM", "PM"]
                    AlarmAction {
                        required property string modelData
                        width: 45; height: 29
                        text: modelData
                        primary: (panel.hour < 12) === (modelData === "AM")
                        Accessible.role: Accessible.RadioButton
                        Accessible.checked: primary
                        onClicked: if (!primary) panel.hour = (panel.hour + 12) % 24
                    }
                }
            }
        }

        Text {
            anchors.horizontalCenter: parent.horizontalCenter
            y: 169 * editor.scaleY
            text: panel.onceDate(editor.nextAt) + " · " + panel.timeUntil(editor.nextAt).toLowerCase()
            font.family: panel.fontFamily
            font.pixelSize: 13
            color: panel.muted
        }

        Rectangle {
            x: editor.inset
            width: parent.width - 2 * x
            y: 196 * editor.scaleY
            height: 1
            color: "#302b26"
        }

        Item {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: editor.inset
            anchors.rightMargin: editor.inset
            y: 208 * editor.scaleY
            height: 39 * editor.scaleY

            Row {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                spacing: 9
                Shape {
                    anchors.verticalCenter: parent.verticalCenter
                    width: 18; height: 18
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        strokeWidth: 1.4
                        strokeColor: panel.repeatDays !== 0 ? panel.accent : panel.muted
                        fillColor: "transparent"
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        PathSvg { path: "M3 7 V6 Q3 4 5 4 H14 M11 1 L14 4 L11 7 M15 11 V12 Q15 14 13 14 H4 M7 11 L4 14 L7 17" }
                    }
                }
                Text {
                    text: "Repeat"
                    font.family: panel.fontFamily
                    font.pixelSize: 15
                    font.weight: Font.Medium
                    color: panel.ink
                }
            }

            Rectangle {
                id: repeatSelector
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: 184; height: 34 * editor.scaleY
                radius: 10
                color: "#211e1a"

                Rectangle {
                    x: panel.repeatDays === 0 ? 3 : 77
                    y: 3
                    width: panel.repeatDays === 0 ? 74 : 104
                    height: parent.height - 6
                    radius: 8
                    color: "#49382a"
                    Behavior on x { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                    Behavior on width { NumberAnimation { duration: 180; easing.type: Easing.OutCubic } }
                }

                Row {
                    anchors.centerIn: parent
                    AlarmAction {
                        width: 74; height: repeatSelector.height
                        text: "Once"
                        primary: panel.repeatDays === 0
                        background: Item {}
                        Accessible.role: Accessible.RadioButton
                        Accessible.checked: primary
                        onClicked: panel.repeatDays = 0
                    }
                    AlarmAction {
                        width: 104; height: repeatSelector.height
                        text: panel.repeatDays === 127 ? "Every day" : "Weekly"
                        primary: panel.repeatDays !== 0
                        background: Item {}
                        Accessible.role: Accessible.RadioButton
                        Accessible.checked: primary
                        onClicked: if (panel.repeatDays === 0) panel.repeatDays = panel.previousRepeatDays
                    }
                }
            }
        }

        Item {
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.leftMargin: editor.inset
            anchors.rightMargin: editor.inset
            y: 256 * editor.scaleY
            height: 46 * editor.scaleY

            Repeater {
                model: 6
                Rectangle {
                    required property int index
                    readonly property real step: (days.width + days.spacing) / 7
                    readonly property bool connected: (panel.repeatDays & (3 << index)) === (3 << index)
                    x: (step - days.spacing) / 2 + step * index
                    anchors.verticalCenter: parent.verticalCenter
                    width: step
                    height: connected ? 2 : 1
                    radius: height / 2
                    color: connected ? "#8b6c4e" : "#3b3027"
                    Behavior on color { ColorAnimation { duration: 180 } }
                    Behavior on height { NumberAnimation { duration: 160 } }
                }
            }

            Row {
                id: days
                anchors.fill: parent
                spacing: 6
                Repeater {
                    model: panel.shortDayNames
                    Controls.Button {
                        id: dayChoice
                        required property int index
                        required property string modelData
                        readonly property bool selected: Boolean(panel.repeatDays & (1 << index))
                        width: (days.width - 6 * days.spacing) / 7
                        height: days.height
                        padding: 0
                        hoverEnabled: true
                        focusPolicy: Qt.NoFocus
                        Accessible.name: panel.dayNames[index]
                        Accessible.role: Accessible.CheckBox
                        Accessible.checked: selected
                        onClicked: panel.repeatDays ^= (1 << index)
                        HoverHandler { cursorShape: Qt.PointingHandCursor }
                        background: Item {
                            Rectangle {
                                anchors.centerIn: parent
                                width: Math.min(parent.width, parent.height, 42)
                                height: width; radius: width / 2
                                antialiasing: true
                                color: dayChoice.selected ? "#504030" : dayChoice.hovered ? "#302923" : "#1a1816"
                                border.width: 1
                                border.color: dayChoice.selected ? "#8b6c4e" : "#40372f"
                                Behavior on color { ColorAnimation { duration: 140 } }
                                Behavior on border.color { ColorAnimation { duration: 140 } }
                            }
                        }
                        contentItem: Text {
                            text: dayChoice.modelData
                            font.family: panel.fontFamily
                            font.pixelSize: 13
                            font.weight: dayChoice.selected ? Font.Medium : Font.Normal
                            color: dayChoice.selected ? panel.accent : dayChoice.hovered ? panel.ink : panel.muted
                            horizontalAlignment: Text.AlignHCenter
                            verticalAlignment: Text.AlignVCenter
                        }
                    }
                }
            }
        }

        AlarmAction {
            id: deleteAlarm
            anchors.left: parent.left
            anchors.leftMargin: editor.inset
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14 * editor.scaleY
            width: 105; height: 36 * editor.scaleY
            visible: panel.editingId > 0
            text: "Delete alarm"
            Accessible.name: "Delete alarm"
            background: Rectangle {
                radius: 9
                color: deleteAlarm.hovered ? "#382522" : "transparent"
                Behavior on color { ColorAnimation { duration: 130 } }
            }
            contentItem: Text {
                text: deleteAlarm.text
                font.family: panel.fontFamily
                font.pixelSize: 13
                color: deleteAlarm.hovered ? "#eab1a8" : "#c7968e"
                horizontalAlignment: Text.AlignHCenter
                verticalAlignment: Text.AlignVCenter
            }
            onClicked: {
                panel.alarm.removeAlarm(panel.editingId)
                panel.editingAlarm = false
            }
        }

        AlarmAction {
            anchors.right: parent.right
            anchors.rightMargin: editor.inset
            anchors.bottom: parent.bottom
            anchors.bottomMargin: 14 * editor.scaleY
            width: 110; height: 36 * editor.scaleY
            primary: true
            text: panel.editingId > 0 ? "Save" : "Add alarm"
            onClicked: {
                panel.alarm.setAlarm(panel.editingId, panel.hour, panel.minute, panel.repeatDays)
                panel.editingAlarm = false
            }
        }
    }

    Item {
        id: ringingView
        anchors.centerIn: parent
        width: Math.min(272, parent.width)
        height: Math.min(88, parent.height)
        visible: panel.alarm.ringing
        opacity: Math.max(0, Math.min(1, (parent.height - 52) / 24, (parent.width - 240) / 28))
        enabled: visible && opacity > 0.8

        Item {
            id: bell
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 46; height: 46

            Repeater {
                model: 2
                Rectangle {
                    id: ripple
                    required property int index
                    anchors.centerIn: parent
                    width: 40; height: 40
                    radius: width / 2
                    color: "transparent"
                    border.width: 1
                    border.color: panel.accent
                    antialiasing: true
                    property real progress: 0
                    scale: 0.85 + progress * 0.75
                    opacity: (1 - progress) * 0.30
                    SequentialAnimation on progress {
                        running: ringingView.visible
                        loops: Animation.Infinite
                        PauseAnimation { duration: ripple.index * 850 }
                        NumberAnimation { from: 0; to: 1; duration: 1700; easing.type: Easing.OutSine }
                        PauseAnimation { duration: (1 - ripple.index) * 850 }
                    }
                }
            }

            Rectangle {
                anchors.centerIn: parent
                width: 42; height: 42
                radius: width / 2
                antialiasing: true
                gradient: Gradient {
                    GradientStop { position: 0; color: "#463325" }
                    GradientStop { position: 1; color: "#2a221b" }
                }
                border.width: 1
                border.color: "#6f5039"
            }

            Shape {
                id: bellGlyph
                anchors.centerIn: parent
                width: 24; height: 24
                preferredRendererType: Shape.CurveRenderer
                transformOrigin: Item.Top
                ShapePath {
                    strokeWidth: 1.6
                    strokeColor: panel.accent
                    fillColor: "transparent"
                    capStyle: ShapePath.RoundCap
                    joinStyle: ShapePath.RoundJoin
                    PathSvg { path: "M18 8.5 C18 5.2 15.3 3 12 3 C8.7 3 6 5.2 6 8.5 V12 C6 14 4.5 16 3.5 17.5 H20.5 C19.5 16 18 14 18 12 Z M9.5 20 C10.2 21.5 13.8 21.5 14.5 20" }
                }
                SequentialAnimation on rotation {
                    running: ringingView.visible
                    loops: Animation.Infinite
                    NumberAnimation { to: -10; duration: 100; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 10; duration: 190; easing.type: Easing.InOutSine }
                    NumberAnimation { to: -6; duration: 150; easing.type: Easing.InOutSine }
                    NumberAnimation { to: 0; duration: 120; easing.type: Easing.OutSine }
                    PauseAnimation { duration: 1300 }
                }
            }
        }

        Column {
            x: 66
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3

            Text {
                text: "Alarm"
                font.family: panel.fontFamily
                font.pixelSize: 11
                font.weight: Font.Medium
                color: panel.accent
            }

            Row {
                spacing: 3
                Text {
                    id: alarmReadout
                    text: {
                        const time = new Date(panel.alarm.activeAlarm?.nextAt ?? 0)
                        return panel.formatHour(time.getHours()) + ":" + String(time.getMinutes()).padStart(2, "0")
                    }
                    font.family: panel.digitsFamily
                    font.pixelSize: 29
                    font.weight: Font.Medium
                    font.variableAxes: ({ "wght": 530 })
                    font.features: ({ "tnum": 1 })
                    color: panel.ink
                }
                Text {
                    anchors.baseline: alarmReadout.baseline
                    visible: !panel.use24Hour
                    text: new Date(panel.alarm.activeAlarm?.nextAt ?? 0).getHours() < 12 ? "AM" : "PM"
                    font.family: panel.fontFamily
                    font.pixelSize: 10
                    color: panel.muted
                }
            }
        }

        Column {
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            spacing: 3

            AlarmAction {
                width: 78; height: 30
                primary: true
                text: "Snooze"
                Accessible.name: "Snooze for 5 minutes"
                onClicked: panel.alarm.snooze()
            }
            AlarmAction {
                width: 78; height: 30
                text: "Dismiss"
                onClicked: panel.alarm.dismiss()
            }
        }
    }
}
