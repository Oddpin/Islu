pragma ComponentBehavior: Bound

import QtQuick
import "../components" as Ui
import QtQuick.Controls.Basic as Controls

Item {
    id: page

    property bool displaySaveFailed: false
    property bool startupVisible: false
    property bool startupAvailable: false
    property bool startupEnabled: false
    property bool startupBusy: false
    property string startupError: ""
    required property bool notificationsEnabled
    signal notificationsToggled(bool enabled)
    signal startupToggled(bool enabled)

    required property string fontFamily
    required property bool showDate
    required property bool showWeather
    required property bool showBattery
    required property int backgroundOpacity
    required property int batteryAlertThreshold
    required property int focusMinutes
    required property int breakMinutes
    required property bool focusChimeEnabled
    required property int maxSessionMinutes
    required property string clockFormat
    required property string temperatureUnit
    required property string currentCity
    required property bool manualCityLocation
    required property bool cityReady
    required property bool citySaving
    required property bool citySaveFailed

    property bool cityEditing: false
    property NumberSetting numberEditing: null
    readonly property bool editing: cityEditing || numberEditing !== null
    readonly property point twentyFourHourCenter: clockChoice.optionCenter(page, 0)

    readonly property bool atTop: viewport.contentY <= 0.5
    readonly property color foreground: "#f7f3fc"
    readonly property color secondary: "#c5bdd1"
    readonly property color accent: "#deccff"
    readonly property color controlColor: Qt.rgba(1, 1, 1, 0.045)
    readonly property real inset: 19

    signal backgroundOpacityMoved(int percent)
    signal batteryAlertThresholdMoved(int percent)
    signal focusMinutesChangedByUser(int minutes)
    signal breakMinutesChangedByUser(int minutes)
    signal focusChimeToggled(bool enabled)
    signal citySelected(var place)
    signal citySearchEdited()
    signal dateToggled(bool shown)
    signal weatherToggled(bool shown)
    signal batteryToggled(bool shown)
    signal timeFormatChanged(string format)
    signal temperatureUnitSelected(string unit)

    function scrollBy(pixels: real): void {
        viewport.contentY = Math.max(0, Math.min(viewport.contentHeight - viewport.height, viewport.contentY + pixels))
    }

    function resetScroll(): void {
        viewport.contentY = 0
    }

    function finishEditing(): void {
        numberEditing?.finish(true)
        cityEditing = false
    }

    function revealCityResults(): void {
        if (!cityEditing)
            return
        const top = city.mapToItem(groups, 0, 0).y
        scrollBy(Math.max(0, Math.min(top, top + city.height - viewport.height) - viewport.contentY))
    }

    component SettingLabel: Ui.IslandLabel {
        panelOpacity: page.backgroundOpacity / 100
    }

    component RowLabel: SettingLabel {
        textFormat: Text.PlainText
        color: page.foreground
        font.family: page.fontFamily
        font.pixelSize: 14
        font.variableAxes: ({ "wght": 590 })
        verticalAlignment: Text.AlignVCenter
        elide: Text.ElideRight
    }

    component NumberSetting: Item {
        id: setting

        required property string label
        required property int amount
        required property int maximum
        required property string unit
        property string accessibleLabel: label
        readonly property bool active: page.numberEditing === setting

        signal committed(int value)

        width: parent.width
        height: 46

        function finish(save: bool): void {
            if (!active)
                return
            if (save && input.acceptableInput) {
                const value = Number(input.text)
                if (value !== amount)
                    committed(value)
            }
            page.numberEditing = null
            input.focus = false
        }

        RowLabel {
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            text: setting.label
        }

        Controls.TextField {
            id: input

            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 78
            height: 30
            rightPadding: suffix.width + 16
            horizontalAlignment: Text.AlignRight
            verticalAlignment: Text.AlignVCenter
            color: page.accent
            font.family: page.fontFamily
            font.pixelSize: 13
            inputMethodHints: Qt.ImhDigitsOnly
            maximumLength: 3
            validator: IntValidator { bottom: 1; top: setting.maximum; locale: "C" }
            Accessible.name: setting.accessibleLabel

            Binding {
                input.text: setting.amount.toString()
                when: !setting.active
                restoreMode: Binding.RestoreNone
            }

            onPressed: {
                if (setting.active)
                    return
                page.numberEditing?.finish(true)
                page.numberEditing = setting
                page.cityEditing = false
                Qt.callLater(() => {
                    if (setting.active) {
                        forceActiveFocus()
                        selectAll()
                    }
                })
            }
            onFocusChanged: {
                if (!focus)
                    setting.finish(true)
            }
            onAccepted: setting.finish(true)
            Keys.onEscapePressed: setting.finish(false)

            background: Rectangle {
                radius: 8
                color: page.controlColor
                border.width: input.activeFocus ? 1 : 0
                border.color: page.accent
            }

            Text {
                id: suffix
                anchors.right: parent.right
                anchors.rightMargin: 9
                anchors.verticalCenter: parent.verticalCenter
                text: setting.unit
                color: page.secondary
                font: input.font
            }
        }
    }

    component ChoiceRow: Item {
        id: choice

        required property string label
        required property var values
        required property var labels
        required property string value
        property int optionsWidth: 92
        signal selected(string value)

        function optionCenter(target: Item, index: int): point {
            return options.mapToItem(target, 2 + (index + 0.5) * options.segmentWidth, options.height / 2)
        }

        width: parent.width
        height: 42

        RowLabel {
            x: 12
            anchors.verticalCenter: parent.verticalCenter
            text: choice.label
        }

        Rectangle {
            id: options

            readonly property int selectedIndex: choice.values.indexOf(choice.value)
            readonly property real segmentWidth: (width - 4) / choice.values.length

            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: choice.optionsWidth
            height: 27
            radius: 8
            color: page.controlColor

            Rectangle {
                visible: options.selectedIndex >= 0
                x: 2 + Math.max(0, options.selectedIndex) * width
                y: 2
                width: options.segmentWidth
                height: options.height - 4
                radius: 6
                color: Qt.rgba(0.77, 0.66, 0.9, 0.17)
                Behavior on x { NumberAnimation { duration: 110; easing.type: Easing.OutCubic } }
            }

            Repeater {
                model: choice.values

                Controls.Button {
                    id: option

                    required property int index
                    required property string modelData
                    x: 2 + index * width
                    y: 2
                    width: options.segmentWidth
                    height: options.height - 4
                    padding: 0
                    text: choice.labels[index]
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: index === options.selectedIndex
                    onClicked: choice.selected(modelData)
                    background: Item {}

                    contentItem: Text {
                        text: option.text
                        color: option.index === options.selectedIndex ? page.accent : page.secondary
                        font.family: page.fontFamily
                        font.pixelSize: 11
                        horizontalAlignment: Text.AlignHCenter
                        verticalAlignment: Text.AlignVCenter
                    }
                }
            }
        }
    }

    component SectionHeading: Item {
        id: heading

        required property string label
        width: parent.width
        height: 27

        SettingLabel {
            id: name

            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: heading.label
            color: page.secondary
            font.family: page.fontFamily
            font.pixelSize: 12
            font.weight: Font.DemiBold
            Accessible.role: Accessible.Heading
        }

        Rectangle {
            anchors.left: name.right
            anchors.leftMargin: 12
            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            height: 1
            color: Qt.rgba(1, 1, 1, 0.065)
        }
    }

    component SettingsGroup: Item {
        id: group

        required property string label
        default property alias rows: groupRows.data

        width: parent.width
        height: groupRows.implicitHeight

        data: Column {
            id: groupRows
            width: parent.width
            SectionHeading { label: group.label }
        }
    }

    component SettingsSwitch: Controls.Switch {
        id: control

        width: parent.width
        height: 42
        leftPadding: 12
        rightPadding: 12
        hoverEnabled: true

        background: Rectangle {
            anchors.fill: parent
            anchors.leftMargin: 5
            anchors.rightMargin: 5
            anchors.topMargin: 2
            anchors.bottomMargin: 2
            radius: 8
            color: Qt.rgba(1, 1, 1, control.down ? 0.075 : control.hovered ? 0.035 : 0)
            border.width: control.visualFocus ? 1 : 0
            border.color: page.accent
        }

        contentItem: RowLabel {
            text: control.text
            rightPadding: 52
        }

        indicator: Item {
            x: control.width - control.rightPadding - width
            y: (control.height - height) / 2
            width: 38
            height: 18

            Rectangle {
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                width: 7
                height: width
                radius: width / 2
                color: control.checked ? page.accent : "transparent"
                border.width: control.checked ? 0 : 1
                border.color: "#93879f"
            }

            SettingLabel {
                x: 14
                anchors.verticalCenter: parent.verticalCenter
                text: control.checked ? "On" : "Off"
                color: control.checked ? page.accent : page.secondary
                font.family: page.fontFamily
                font.pixelSize: 12
            }
        }
    }

    component StepButton: Controls.Button {
        id: step
        required property int direction
        required property var setting

        width: 30
        height: 29
        padding: 0
        text: direction < 0 ? "−" : "+"
        Accessible.name: (direction < 0 ? "Decrease " : "Increase ") + step.setting.label
        enabled: direction < 0 ? step.setting.amount > step.setting.minimum : step.setting.amount < 100
        hoverEnabled: true
        autoRepeat: true
        onClicked: step.setting.moved(Math.max(step.setting.minimum, Math.min(100, step.setting.amount + direction)))

        background: Rectangle {
            radius: 8
            color: Qt.rgba(1, 1, 1, step.down ? 0.12 : step.hovered ? 0.075 : 0.045)
            border.width: step.visualFocus ? 1 : 0
            border.color: page.accent
        }

        contentItem: Text {
            text: step.text
            color: step.enabled ? page.foreground : page.secondary
            opacity: step.enabled ? 1 : 0.45
            font.family: page.fontFamily
            font.pixelSize: 17
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }
    }

    component PercentControl: Item {
        id: control

        required property string label
        required property int amount
        property int minimum: 0

        signal moved(int percent)

        width: parent.width
        height: 60

        RowLabel {
            x: 12
            y: 7
            text: control.label
        }

        SettingLabel {
            anchors.right: parent.right
            anchors.rightMargin: 12
            y: 7
            text: control.amount + "%"
            color: page.accent
            font.family: page.fontFamily
            font.pixelSize: 12
            font.features: ({ "tnum": 1 })
        }

        StepButton { id: minus; x: 12; y: 24; setting: control; direction: -1 }
        StepButton { id: plus; x: control.width - width - 12; y: 24; setting: control; direction: 1 }

        Controls.Slider {
            id: slider

            anchors.left: minus.right
            anchors.leftMargin: 8
            anchors.right: plus.left
            anchors.rightMargin: 8
            y: 24
            height: 29
            leftPadding: 1
            rightPadding: 1
            from: control.minimum
            to: 100
            stepSize: 1
            snapMode: Controls.Slider.SnapAlways
            wheelEnabled: false
            value: control.amount
            Accessible.name: control.label
            onMoved: control.moved(Math.round(value))

            background: Rectangle {
                x: slider.leftPadding
                y: (slider.height - height) / 2
                width: slider.availableWidth
                height: 4
                radius: height / 2
                color: "#43394e"

                Rectangle {
                    width: slider.visualPosition * parent.width
                    height: parent.height
                    radius: parent.radius
                    color: page.accent
                }
            }

            handle: Rectangle {
                x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                y: (slider.height - height) / 2
                width: 13
                height: width
                radius: width / 2
                color: slider.pressed ? "#ffffff" : "#e5d9ff"
            }
        }
    }

    SettingLabel {
        id: title

        x: page.inset + 12
        y: 17
        text: "Settings"
        color: page.foreground
        font.family: page.fontFamily
        font.pixelSize: 22
        font.weight: Font.DemiBold
        font.variableAxes: ({ "wght": 690 })
        Accessible.role: Accessible.Heading
    }

    SettingLabel {
        anchors.right: parent.right
        anchors.rightMargin: page.inset + 12
        anchors.verticalCenter: title.verticalCenter
        visible: page.displaySaveFailed
        text: "Couldn’t save changes"
        color: "#e7b5ad"
        font.family: page.fontFamily
        font.pixelSize: 12
        Accessible.role: Accessible.AlertMessage
    }

    Flickable {
        id: viewport

        x: page.inset
        y: title.y + title.height + 11
        width: Math.max(0, page.width - 2 * page.inset)
        height: Math.max(0, page.height - y - 18)
        contentWidth: width
        contentHeight: groups.implicitHeight
        interactive: false
        clip: true

        Controls.ScrollBar.vertical: Controls.ScrollBar {
            parent: page
            anchors.left: viewport.right
            anchors.leftMargin: 4
            anchors.top: viewport.top
            anchors.bottom: viewport.bottom
            width: 7
            padding: 2
            policy: viewport.contentHeight > viewport.height + 1
                ? Controls.ScrollBar.AlwaysOn : Controls.ScrollBar.AlwaysOff
            contentItem: Rectangle {
                radius: width / 2
                color: "#85768f"
            }
        }

        Column {
            id: groups

            width: viewport.width
            spacing: 9

            SettingsGroup {
                label: "Display"

                SettingsSwitch {
                    text: "Show date"
                    checked: page.showDate
                    onToggled: page.dateToggled(checked)
                }

                ChoiceRow {
                    id: clockChoice
                    label: "Time format"
                    values: ["24", "12"]
                    labels: ["24h", "12h"]
                    value: page.clockFormat
                    onSelected: value => page.timeFormatChanged(value)
                }

                PercentControl {
                    label: "Background opacity"
                    amount: page.backgroundOpacity
                    onMoved: percent => page.backgroundOpacityMoved(percent)
                }
            }

            SettingsGroup {
                label: "Startup"
                visible: page.startupVisible

                SettingsSwitch {
                    text: "Open on startup"
                    checked: page.startupEnabled
                    checkable: false
                    enabled: !page.startupBusy && (page.startupAvailable || page.startupEnabled)
                    onClicked: page.startupToggled(!page.startupEnabled)
                }

                RowLabel {
                    x: 12
                    width: parent.width - 24
                    bottomPadding: 5
                    text: page.startupError || (page.startupBusy ? "Checking…"
                        : page.startupAvailable ? "" : "Requires a systemd-managed Hyprland session.")
                    visible: text !== ""
                    color: page.secondary
                    font.pixelSize: 12
                    elide: Text.ElideNone
                    wrapMode: Text.WordWrap
                }
            }

            SettingsGroup {
                label: "Weather"

                SettingsSwitch {
                    text: "Show weather"
                    checked: page.showWeather
                    onToggled: page.weatherToggled(checked)
                }

                ChoiceRow {
                    label: "Temperature unit"
                    values: ["C", "F"]
                    labels: ["°C", "°F"]
                    value: page.temperatureUnit
                    onSelected: value => page.temperatureUnitSelected(value)
                }

                WeatherCityPicker {
                    id: city

                    width: parent.width
                    height: implicitHeight
                    enabled: page.cityReady
                    fontFamily: page.fontFamily
                    active: page.cityEditing
                    saving: page.citySaving
                    saveFailed: page.citySaveFailed
                    currentCity: page.currentCity
                    manualLocation: page.manualCityLocation

                    onEditRequested: {
                        page.numberEditing?.finish(true)
                        page.cityEditing = true
                    }
                    onLocationSelected: place => page.citySelected(place)
                    onCancelRequested: page.cityEditing = false
                    onSearchEdited: page.citySearchEdited()
                    onHeightChanged: {
                        if (page.cityEditing)
                            Qt.callLater(page.revealCityResults)
                    }
                }
            }

            SettingsGroup {
                label: "Battery"

                SettingsSwitch {
                    text: "Show battery"
                    checked: page.showBattery
                    onToggled: page.batteryToggled(checked)
                }

                NumberSetting {
                    label: "Battery alert at"
                    accessibleLabel: "Battery alert percentage"
                    amount: page.batteryAlertThreshold
                    maximum: 100
                    unit: "%"
                    onCommitted: value => page.batteryAlertThresholdMoved(value)
                }
            }

            SettingsGroup {
                label: "Focus"

                NumberSetting {
                    label: "Focus minutes"
                    amount: page.focusMinutes
                    maximum: page.maxSessionMinutes
                    unit: "min"
                    onCommitted: value => page.focusMinutesChangedByUser(value)
                }

                NumberSetting {
                    label: "Break minutes"
                    amount: page.breakMinutes
                    maximum: page.maxSessionMinutes
                    unit: "min"
                    onCommitted: value => page.breakMinutesChangedByUser(value)
                }

                SettingsSwitch {
                    text: "End-of-timer chime"
                    checked: page.focusChimeEnabled
                    onToggled: page.focusChimeToggled(checked)
                }
            }

            SettingsGroup {
                label: "Notifications"

                SettingsSwitch {
                    text: "App alerts"
                    Accessible.name: "Notifications"
                    checked: page.notificationsEnabled
                    onToggled: page.notificationsToggled(checked)
                }
            }

            RowLabel {
                x: 12
                width: parent.width - 24
                topPadding: 5
                bottomPadding: 7
                text: "See the README for browser setup."
                color: page.secondary
                font.pixelSize: 12
                elide: Text.ElideNone
                wrapMode: Text.WordWrap
            }
        }
    }
}
