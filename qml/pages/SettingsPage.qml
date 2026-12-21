pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Shapes
import "../components" as Ui
import QtQuick.Controls.Basic as Controls

Item {
    id: page

    property bool displaySaveFailed: false
    property string homeThemeMode: ""
    property bool startupVisible: false
    property bool startupAvailable: false
    property bool startupEnabled: false
    property bool startupBusy: false
    property string startupError: ""
    property bool quickAppsAvailable: false
    property var selectedQuickApps: []
    property var quickAppCatalog: []
    property int quickAppLimit: 4
    property bool quickAppsOpen: false
    property real quickAppsProgress: quickAppsOpen ? 1 : 0
    signal quickAppAdded(string id)
    signal quickAppRemoved(string id)
    required property bool notificationsEnabled
    signal notificationsToggled(bool enabled)
    signal startupToggled(bool enabled)

    required property string fontFamily
    required property bool showDate
    required property bool showWeather
    required property bool showBattery
    required property int backgroundOpacity
    property real effectiveBackgroundOpacity: backgroundOpacity / 100
    required property int batteryAlertThreshold
    required property int focusMinutes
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
    readonly property bool editing: cityEditing || numberEditing !== null || (quickAppsOpen && quickAppsEditor.searchEditing)
    readonly property point twentyFourHourCenter: clockChoice.optionCenter(page, 0)

    readonly property bool atTop: viewport.contentY <= 0.5
    readonly property color foreground: "#e2dfdb"
    readonly property color secondary: "#a6a39e"
    readonly property color accent: "#b8c9b9"
    readonly property color groupColor: Qt.rgba(0.14, 0.135, 0.125, 0.84 * effectiveBackgroundOpacity)
    readonly property color controlColor: "#302e2b"
    readonly property color dividerColor: Qt.rgba(1, 1, 1, 0.055)
    readonly property real inset: 20

    signal backgroundOpacityMoved(int percent)
    signal homeThemeModeSelected(string mode)
    signal batteryAlertThresholdMoved(int percent)
    signal focusMinutesChangedByUser(int minutes)
    signal focusChimeToggled(bool enabled)
    signal citySelected(var place)
    signal citySearchEdited()
    signal dateToggled(bool shown)
    signal weatherToggled(bool shown)
    signal batteryToggled(bool shown)
    signal timeFormatChanged(string format)
    signal temperatureUnitSelected(string unit)

    Behavior on quickAppsProgress {
        NumberAnimation { duration: 180; easing.type: Easing.InOutCubic }
    }

    function scrollBy(pixels: real): void {
        if (quickAppsOpen) {
            quickAppsEditor.scrollBy(pixels)
            return
        }
        viewport.contentY = Math.max(0, Math.min(viewport.contentHeight - viewport.height, viewport.contentY + pixels))
    }

    function resetScroll(): void {
        closeQuickApps()
        viewport.contentY = 0
    }

    function finishEditing(): void {
        numberEditing?.finish(true)
        cityEditing = false
        if (quickAppsOpen)
            quickAppsEditor.releaseSearchFocus()
    }

    function closeQuickApps(): void {
        if (!quickAppsOpen)
            return
        quickAppsEditor.closePicker()
        quickAppsOpen = false
    }

    TapHandler {
        enabled: page.editing
        acceptedButtons: Qt.LeftButton
        gesturePolicy: TapHandler.DragThreshold
        onTapped: eventPoint => {
            const position = eventPoint.position
            const number = page.numberEditing
            const finishNumber = number && !number.containsInputPoint(number.mapFromItem(page, position))
            const finishCity = page.cityEditing && !city.containsEditingPoint(city.mapFromItem(page, position))
            // Deliver the tap to the chosen control before closing a search that may resize the list.
            if (finishNumber || finishCity) {
                Qt.callLater(() => {
                    if (finishNumber && page.numberEditing === number)
                        number.finish(true)
                    if (finishCity && page.cityEditing)
                        page.cityEditing = false
                })
            }
        }
    }

    function revealCityResults(): void {
        if (!cityEditing)
            return
        const top = city.mapToItem(groups, 0, 0).y
        scrollBy(Math.max(0, Math.min(top, top + city.height - viewport.height) - viewport.contentY))
    }

    component SettingLabel: Ui.IslandLabel {
        panelOpacity: page.effectiveBackgroundOpacity
    }

    component RowLabel: SettingLabel {
        textFormat: Text.PlainText
        color: page.foreground
        font.family: page.fontFamily
        font.pixelSize: 14
        font.weight: Font.Normal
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
        height: 44

        function containsInputPoint(position: point): bool {
            return input.contains(input.mapFromItem(setting, position))
        }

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
            width: input.x - x - 12
            anchors.verticalCenter: parent.verticalCenter
            text: setting.label
        }

        Controls.TextField {
            id: input

            anchors.right: parent.right
            anchors.rightMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            width: 88
            height: 30
            rightPadding: suffix.width + 16
            horizontalAlignment: Text.AlignRight
            verticalAlignment: Text.AlignVCenter
            color: setting.active ? page.foreground : page.secondary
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
                radius: 7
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
        property int optionsWidth: 108
        signal selected(string value)

        function optionCenter(target: Item, index: int): point {
            let x = 2 + (index + 0.5) * options.segmentWidth
            let y = options.height / 2
            for (let item = options; item && item !== target; item = item.parent) {
                x += item.x
                y += item.y
            }
            return Qt.point(x, y)
        }

        width: parent.width
        height: 44

        RowLabel {
            x: 12
            width: options.x - x - 12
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
            height: 29
            radius: 8
            color: page.controlColor

            Rectangle {
                visible: options.selectedIndex >= 0
                x: 2 + Math.max(0, options.selectedIndex) * width
                y: 2
                width: options.segmentWidth
                height: options.height - 4
                radius: 6
                color: "#45423e"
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
                    hoverEnabled: true
                    Accessible.role: Accessible.RadioButton
                    Accessible.checked: index === options.selectedIndex
                    Accessible.name: choice.label + ", " + text
                    onClicked: {
                        choice.selected(modelData)
                        page.finishEditing()
                    }
                    background: Item {}

                    contentItem: Text {
                        text: option.text
                        color: option.index === options.selectedIndex || option.hovered ? page.foreground : page.secondary
                        font.family: page.fontFamily
                        font.pixelSize: 12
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
        height: 29

        SettingLabel {
            anchors.left: parent.left
            anchors.leftMargin: 12
            anchors.verticalCenter: parent.verticalCenter
            text: heading.label
            color: page.secondary
            font.family: page.fontFamily
            font.pixelSize: 12
            font.weight: Font.Normal
            Accessible.role: Accessible.Heading
        }
    }

    component SettingsGroup: Item {
        id: group

        required property string label
        default property alias rows: groupRows.data

        width: parent.width
        height: heading.height + groupRows.implicitHeight

        data: [
            SectionHeading {
                id: heading
                label: group.label
            },
            Rectangle {
                y: heading.height
                width: group.width
                height: groupRows.implicitHeight
                radius: 12
                color: page.groupColor
                border.width: 1
                border.color: page.dividerColor
            },
            Column {
                id: groupRows
                y: heading.height
                width: group.width
            },
            Repeater {
                model: Math.max(0, groupRows.visibleChildren.length - 1)
                Rectangle {
                    required property int index
                    x: 12
                    y: groupRows.y + (groupRows.visibleChildren[index + 1]?.y ?? 0)
                    width: Math.max(0, group.width - 24)
                    height: 1
                    color: page.dividerColor
                }
            }
        ]
    }

    component SettingsSwitch: Controls.Switch {
        id: control

        width: parent.width
        height: 44
        leftPadding: 12
        rightPadding: 12
        hoverEnabled: true

        Connections {
            target: control
            function onClicked() { page.finishEditing() }
        }

        background: null

        contentItem: RowLabel {
            text: control.text
            rightPadding: 52
        }

        indicator: Rectangle {
            x: control.width - control.rightPadding - width
            y: (control.height - height) / 2
            width: 36
            height: 20
            radius: height / 2
            opacity: control.enabled ? 1 : 0.5
            color: control.checked ? "#57705e" : "#45423e"
            border.width: control.visualFocus ? 1 : 0
            border.color: page.accent
            Behavior on color { ColorAnimation { duration: 150 } }

            Rectangle {
                anchors.verticalCenter: parent.verticalCenter
                x: control.checked ? parent.width - width - 3 : 3
                width: 14
                height: width
                radius: width / 2
                color: control.checked ? "#d8e2d7" : "#a4a09a"
                Behavior on x { NumberAnimation { duration: 150; easing.type: Easing.OutCubic } }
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
        onClicked: {
            step.setting.moved(Math.max(step.setting.minimum, Math.min(100, step.setting.amount + direction)))
            page.finishEditing()
        }

        background: Rectangle {
            radius: 8
            color: Qt.rgba(1, 1, 1, step.down ? 0.08 : step.hovered ? 0.04 : 0)
            border.width: step.visualFocus ? 1 : 0
            border.color: page.accent
        }

        contentItem: Text {
            text: step.text
            color: step.enabled ? page.foreground : page.secondary
            opacity: step.enabled ? 1 : 0.45
            font.family: page.fontFamily
            font.pixelSize: 16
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
        height: 63

        RowLabel {
            x: 12
            y: 9
            text: control.label
        }

        SettingLabel {
            anchors.right: parent.right
            anchors.rightMargin: 12
            y: 9
            text: control.amount + "%"
            color: page.secondary
            font.family: page.fontFamily
            font.pixelSize: 12
            font.features: ({ "tnum": 1 })
        }

        StepButton { id: minus; x: 12; y: 29; setting: control; direction: -1 }
        StepButton { id: plus; x: control.width - width - 12; y: 29; setting: control; direction: 1 }

        Controls.Slider {
            id: slider

            anchors.left: minus.right
            anchors.leftMargin: 8
            anchors.right: plus.left
            anchors.rightMargin: 8
            y: 29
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
            onPressedChanged: if (!pressed) page.finishEditing()

            background: Rectangle {
                x: slider.leftPadding + slider.handle.width / 2
                y: (slider.height - height) / 2
                width: Math.max(0, slider.availableWidth - slider.handle.width)
                height: 4
                radius: height / 2
                color: "#403d38"

                Rectangle {
                    width: slider.visualPosition * parent.width
                    height: parent.height
                    radius: parent.radius
                    color: "#829584"
                }
            }

            handle: Rectangle {
                x: slider.leftPadding + slider.visualPosition * (slider.availableWidth - width)
                y: (slider.height - height) / 2
                width: 13
                height: width
                radius: width / 2
                color: slider.pressed ? "#dce4d9" : "#c7d2c5"
            }
        }
    }

    SettingLabel {
        id: title

        x: page.inset + 2
        y: 17
        text: "Settings"
        color: page.foreground
        font.family: page.fontFamily
        font.pixelSize: 19
        font.weight: Font.Medium
        Accessible.role: Accessible.Heading
        opacity: 1 - page.quickAppsProgress
        visible: opacity > 0
    }

    SettingLabel {
        anchors.right: parent.right
        anchors.rightMargin: page.inset + 2
        anchors.verticalCenter: title.verticalCenter
        visible: page.displaySaveFailed && opacity > 0
        opacity: 1 - page.quickAppsProgress
        text: "Couldn’t save changes"
        color: "#e7b5ad"
        font.family: page.fontFamily
        font.pixelSize: 12
        Accessible.role: Accessible.AlertMessage
    }

    Flickable {
        id: viewport

        x: page.inset
        y: title.y + title.height + 12
        width: Math.max(0, page.width - 2 * page.inset)
        height: Math.max(0, page.height - y - 18)
        contentWidth: width
        contentHeight: groups.implicitHeight
        interactive: false
        clip: true
        opacity: 1 - page.quickAppsProgress
        visible: opacity > 0
        enabled: !page.quickAppsOpen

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
                visible: viewport.visible && viewport.contentHeight > viewport.height + 1
            opacity: viewport.opacity
            enabled: !page.quickAppsOpen
            onPressedChanged: if (!pressed) page.finishEditing()
            contentItem: Rectangle {
                radius: width / 2
                color: "#6b675f"
            }
        }

        Column {
            id: groups

            width: viewport.width
            spacing: 13

            SettingsGroup {
                label: "Appearance"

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

                ChoiceRow {
                    label: "Time-based background"
                    visible: page.homeThemeMode !== ""
                    optionsWidth: 216
                    values: ["auto", "hover", "amoled"]
                    labels: ["Always", "On hover", "Off"]
                    value: page.homeThemeMode
                    onSelected: mode => page.homeThemeModeSelected(mode)
                }

                PercentControl {
                    label: "Background opacity"
                    amount: page.backgroundOpacity
                    onMoved: percent => page.backgroundOpacityMoved(percent)
                }

                Controls.Button {
                    id: quickAppsRow
                    width: parent.width
                    height: 48
                    visible: page.quickAppsAvailable
                    padding: 0
                    text: "Quick Apps"
                    Accessible.name: "Manage Quick Apps"
                    hoverEnabled: true
                    HoverHandler { cursorShape: Qt.PointingHandCursor }
                    onClicked: {
                        page.finishEditing()
                        page.quickAppsOpen = true
                    }
                    background: Rectangle {
                        anchors.fill: parent
                        anchors.margins: 3
                        radius: 9
                        color: Qt.rgba(1, 1, 1, quickAppsRow.down ? 0.06 : quickAppsRow.hovered ? 0.025 : 0)
                        border.width: quickAppsRow.visualFocus ? 1 : 0
                        border.color: page.accent
                    }
                    contentItem: Item {
                        RowLabel {
                            anchors.left: parent.left
                            anchors.leftMargin: 12
                            anchors.right: quickAppsPreview.left
                            anchors.rightMargin: 8
                            anchors.verticalCenter: parent.verticalCenter
                            text: quickAppsRow.text
                        }
                        Row {
                            id: quickAppsPreview
                            anchors.right: parent.right
                            anchors.rightMargin: 12
                            anchors.verticalCenter: parent.verticalCenter
                            spacing: 7
                            Repeater {
                                model: page.selectedQuickApps
                                delegate: Ui.QuickAppIcon {
                                    required property var modelData
                                    anchors.verticalCenter: quickAppsPreview.verticalCenter
                                    width: 21
                                    height: 21
                                    app: modelData
                                }
                            }
                            SettingLabel {
                                anchors.verticalCenter: parent.verticalCenter
                                text: page.selectedQuickApps.length + "/" + page.quickAppLimit
                                font.family: page.fontFamily
                                font.pixelSize: 12
                                color: page.secondary
                            }
                            Shape {
                                anchors.verticalCenter: parent.verticalCenter
                                width: 14
                                height: 16
                                preferredRendererType: Shape.CurveRenderer
                                ShapePath {
                                    strokeColor: page.secondary
                                    fillColor: "transparent"
                                    strokeWidth: 1.45
                                    capStyle: ShapePath.RoundCap
                                    joinStyle: ShapePath.RoundJoin
                                    PathSvg { path: "M5 4 L9 8 L5 12" }
                                }
                            }
                        }
                    }
                }
            }

            SettingsGroup {
                label: "General"

                SettingsSwitch {
                    text: "Launch on login"
                    visible: page.startupVisible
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
                    visible: page.startupVisible && text !== ""
                    color: page.secondary
                    font.pixelSize: 12
                    elide: Text.ElideNone
                    wrapMode: Text.WordWrap
                }

                SettingsSwitch {
                    text: "App notifications"
                    Accessible.name: "Notifications"
                    checked: page.notificationsEnabled
                    onToggled: page.notificationsToggled(checked)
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
                    foreground: page.foreground
                    secondary: page.secondary
                    accent: page.accent
                    controlColor: page.controlColor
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
                    label: "Low battery alert"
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
                    label: "Focus duration"
                    amount: page.focusMinutes
                    maximum: page.maxSessionMinutes
                    unit: "min"
                    onCommitted: value => page.focusMinutesChangedByUser(value)
                }

                SettingsSwitch {
                    text: "Completion chime"
                    checked: page.focusChimeEnabled
                    onToggled: page.focusChimeToggled(checked)
                }
            }

        }
    }

    QuickAppsSettings {
        id: quickAppsEditor
        anchors.fill: parent
        opacity: page.quickAppsProgress
        visible: page.quickAppsOpen || opacity > 0
        enabled: page.quickAppsOpen
        transform: Translate { x: 10 * (1 - page.quickAppsProgress) }
        fontFamily: page.fontFamily
        selectedApps: page.selectedQuickApps
        catalog: page.quickAppCatalog
        limit: page.quickAppLimit
        foreground: page.foreground
        secondary: page.secondary
        accent: page.accent
        groupColor: page.groupColor
        controlColor: page.controlColor
        dividerColor: page.dividerColor
        saveFailed: page.displaySaveFailed
        onCloseRequested: page.closeQuickApps()
        onAddRequested: id => page.quickAppAdded(id)
        onRemoveRequested: id => page.quickAppRemoved(id)
    }
}
