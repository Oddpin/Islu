import QtQuick
import QtQuick.Controls.Basic as Controls
import Quickshell.Io

Item {
    id: page

    required property string fontFamily
    required property bool active
    required property bool saving
    required property bool saveFailed
    required property string currentCity
    required property bool manualLocation

    signal editRequested()
    signal locationSelected(var location)
    signal cancelRequested()
    signal searchEdited()

    readonly property string query: active && edited ? cityInput.text.trim() : ""
    property bool edited: false
    property var results: []
    property string message: ""
    implicitHeight: resultsColumn.y + (saveFailed || (active && query.length >= 2 && results.length === 0)
        ? statusLabel.implicitHeight + 7 : resultsColumn.implicitHeight)

    onActiveChanged: {
        if (active) {
            Qt.callLater(() => {
                if (active) {
                    cityInput.forceActiveFocus()
                    cityInput.selectAll()
                }
            })
        } else {
            edited = false
            debounce.stop()
            lookup.running = false
            cityInput.focus = false
            results = []
        }
    }

    onQueryChanged: {
        results = []
        debounce.stop()
        if (active && query.length >= 2) {
            message = "Searching…"
            debounce.restart()
        }
    }

    function search(): void {
        if (!active || query.length < 2 || lookup.running)
            return

        lookup.term = query
        lookup.command = ["curl", "--fail", "--silent", "--max-time", "8",
            "https://geocoding-api.open-meteo.com/v1/search?count=10&name=" + encodeURIComponent(query)]
        lookup.running = true
    }

    Timer {
        id: debounce
        interval: 300
        onTriggered: page.search()
    }

    Process {
        id: lookup

        property string term: ""
        stdout: StdioCollector { id: response }

        // No exit signal if startup fails.
        onRunningChanged: {
            if (!running && page.active && term === page.query && page.message === "Searching…")
                page.message = "Search unavailable"
        }

        onExited: exitCode => {
            if (!page.active)
                return
            if (term !== page.query) {
                if (!debounce.running)
                    Qt.callLater(page.search)
                return
            }

            page.message = "Search unavailable"
            if (exitCode !== 0)
                return

            try {
                const matches = JSON.parse(response.text).results ?? []
                page.results = matches.filter(place => place.name && place.feature_code?.startsWith("PPL")
                    && Number.isFinite(place.latitude) && Number.isFinite(place.longitude)).slice(0, 3)
                page.message = page.results.length ? "" : "No cities found"
            } catch (error) {
                page.results = []
            }
        }
    }

    Text {
        x: 12
        y: 6
        text: "Weather city"
        color: "#e7e7ee"
        font.family: page.fontFamily
        font.pixelSize: 13
        font.variableAxes: ({ "wght": 670 })
    }

    Controls.Button {
        anchors.right: parent.right
        anchors.rightMargin: 12
        y: 2
        height: 25
        width: 52
        text: "Auto"
        enabled: !page.saving && page.manualLocation
        hoverEnabled: true
        Accessible.name: "Use automatic weather location"
        onClicked: page.locationSelected(null)

        contentItem: Text {
            text: parent.text
            color: parent.enabled ? "#e6e6ed" : "#93939e"
            font.family: page.fontFamily
            font.pixelSize: 11
            horizontalAlignment: Text.AlignHCenter
            verticalAlignment: Text.AlignVCenter
        }

        background: Rectangle {
            radius: height / 2
            color: parent.hovered ? "#34343e" : "#24242c"
        }
    }

    Controls.TextField {
        id: cityInput

        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12
        y: 33
        height: 31
        leftPadding: 10
        rightPadding: 10
        placeholderText: page.active ? "Search for a city" : "Automatic location"
        Accessible.name: "Search for a city"
        placeholderTextColor: "#9999a5"
        color: "#eeeeF3"
        selectByMouse: true
        enabled: !page.saving
        maximumLength: 100
        font.family: page.fontFamily
        font.pixelSize: 12
        onPressed: page.editRequested()
        onTextEdited: {
            page.searchEdited()
            page.edited = true
        }
        onAccepted: {
            if (page.results.length === 1)
                page.locationSelected(page.results[0])
        }
        Keys.onEscapePressed: page.cancelRequested()

        Binding {
            cityInput.text: page.currentCity
            when: !page.active
            restoreMode: Binding.RestoreNone
        }

        background: Rectangle {
            radius: 9
            color: "#24202d"
            border.width: cityInput.activeFocus ? 1 : 0
            border.color: "#887b9c"
        }
    }

    Text {
        id: statusLabel
        x: 22
        y: resultsColumn.y + 3
        width: parent.width - 44
        visible: page.saveFailed || (page.active && page.query.length >= 2 && page.results.length === 0)
        text: page.saveFailed ? "Couldn’t save the city"
            : page.message
        elide: Text.ElideRight
        color: "#adaeba"
        font.family: page.fontFamily
        font.pixelSize: 11
    }

    Column {
        id: resultsColumn
        anchors.left: parent.left
        anchors.right: parent.right
        anchors.margins: 12
        y: 69
        visible: !page.saveFailed

        Repeater {
            model: page.results

            Controls.Button {
                id: cityResult

                required property var modelData

                width: parent.width
                height: 28
                enabled: !page.saving
                hoverEnabled: true
                leftPadding: 10
                rightPadding: 10
                text: modelData.name
                onClicked: page.locationSelected(modelData)

                background: Rectangle {
                    radius: 7
                    color: cityResult.down ? "#32323c" : cityResult.hovered ? "#25252e" : "transparent"
                }

                contentItem: Row {
                    spacing: 7

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: Math.min(implicitWidth, parent.width * 0.52)
                        text: cityResult.text
                        elide: Text.ElideRight
                        color: "#eeeeF3"
                        font.family: page.fontFamily
                        font.pixelSize: 12
                        font.variableAxes: ({ "wght": 620 })
                    }

                    Text {
                        anchors.verticalCenter: parent.verticalCenter
                        width: parent.width - x
                        text: [cityResult.modelData.admin1, cityResult.modelData.country]
                            .filter(name => name && name !== cityResult.text).join(", ")
                        elide: Text.ElideRight
                        color: "#aaaab7"
                        font.family: page.fontFamily
                        font.pixelSize: 10
                    }
                }
            }
        }
    }
}
