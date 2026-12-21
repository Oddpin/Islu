import QtQuick
import Quickshell
import Quickshell.Io

Scope {
    id: weather

    required property bool active
    required property bool detectLocation
    required property var manualLocation
    required property string temperatureUnit
    property var automaticLocation: null
    property real locationRefreshedAt: 0
    property real nextLocationRequestAt: 0
    property real nextRequestAt: 0
    property real temperature: NaN
    property int code: -1
    property int reportedDaylight: -1
    property var daylightWindows: []
    property real daylightTime: 0
    readonly property int daylight: daylightWindows.length > 0
        ? (daylightWindows.some(window => daylightTime >= window.sunrise && daylightTime < window.sunset) ? 1 : 0)
        : reportedDaylight

    readonly property string condition: !hasTemperature ? "Unavailable" : ({
        0: "Clear", 1: "Mostly clear", 2: "Partly cloudy", 3: "Overcast",
        45: "Fog", 48: "Freezing fog", 51: "Drizzle", 53: "Drizzle", 55: "Heavy drizzle",
        56: "Freezing drizzle", 57: "Freezing drizzle", 61: "Light rain", 63: "Rain", 65: "Heavy rain",
        66: "Freezing rain", 67: "Freezing rain", 71: "Light snow", 73: "Snow", 75: "Heavy snow",
        77: "Snow grains", 80: "Showers", 81: "Showers", 82: "Heavy showers",
        85: "Snow showers", 86: "Snow showers", 95: "Thunderstorm",
        96: "Storm with hail", 99: "Storm with hail"
    })[code] || ""
    property real temperatureUpdatedAt: 0

    readonly property var location: manualLocation ?? automaticLocation
    readonly property string locationKey: location
        ? (manualLocation ? "manual:" : "auto:") + location.latitude + "," + location.longitude : ""
    readonly property bool hasTemperature: Number.isFinite(temperature)
    readonly property string temperatureLabel: hasTemperature
        ? Math.round(temperatureUnit === "F" ? temperature * 9 / 5 + 32 : temperature) + "°" + temperatureUnit
        : "—"

    onActiveChanged: refresh()
    onDetectLocationChanged: Qt.callLater(refresh)
    onLocationKeyChanged: {
        temperature = NaN
        reportedDaylight = -1
        daylightWindows = []
        nextRequestAt = 0
        Qt.callLater(refresh)
    }
    onManualLocationChanged: {
        if (manualLocation && request.running && request.locating)
            request.running = false
        automaticLocation = null
        locationRefreshedAt = 0
        nextLocationRequestAt = 0
        Qt.callLater(refresh)
    }

    function refresh(): void {
        const now = Date.now()
        daylightTime = now / 1000
        if (hasTemperature && now - temperatureUpdatedAt >= 60 * 60 * 1000)
            temperature = NaN
        if (request.running)
            return

        const locate = detectLocation && !manualLocation && now >= nextLocationRequestAt
            && (!automaticLocation || now - locationRefreshedAt >= 6 * 60 * 60 * 1000)
        if (!locate && (!active || !location || now < nextRequestAt))
            return

        const url = locate
            ? "https://ipwho.is/?fields=success,city,region,latitude,longitude,country_code,timezone.id"
            : "https://api.open-meteo.com/v1/forecast?current=temperature_2m,weather_code,is_day"
                + "&daily=sunrise,sunset&timezone=auto&timeformat=unixtime&forecast_days=2"
                + "&latitude=" + location.latitude.toFixed(2)
                + "&longitude=" + location.longitude.toFixed(2)
        request.locating = locate
        request.locationKey = locationKey
        request.command = ["curl", "--fail", "--silent", "--max-time", "8", url]
        if (locate)
            nextLocationRequestAt = now + 5 * 60 * 1000
        else
            nextRequestAt = now + 60 * 1000
        request.running = true
    }

    function updateDaylight(data: var): void {
        const isDay = data.current.is_day
        reportedDaylight = isDay === 0 || isDay === 1 ? isDay : -1
        const sunrises = data.daily?.sunrise ?? []
        const sunsets = data.daily?.sunset ?? []
        const windows = sunrises.map((sunrise, index) => ({ sunrise, sunset: sunsets[index] }))
        daylightWindows = windows.every(window => Number.isFinite(window.sunrise) && window.sunrise > 0
            && Number.isFinite(window.sunset) && window.sunrise < window.sunset) ? windows : []
        daylightTime = Date.now() / 1000
    }

    Component.onCompleted: Qt.callLater(refresh)

    Timer {
        running: weather.active || weather.detectLocation
        interval: 60 * 1000
        repeat: true
        onTriggered: weather.refresh()
    }

    Process {
        id: request

        property bool locating: false
        property string locationKey: ""
        stdout: StdioCollector { id: response }

        onExited: exitCode => {
            if (locating ? !weather.detectLocation || !!weather.manualLocation : locationKey !== weather.locationKey) {
                Qt.callLater(weather.refresh)
                return
            }
            if (exitCode !== 0)
                return

            let data
            try {
                data = JSON.parse(response.text)
            } catch (error) {
                return
            }

            if (locating) {
                if (data?.success !== true || !Number.isFinite(data.latitude) || !Number.isFinite(data.longitude))
                    return
                weather.automaticLocation = data
                weather.locationRefreshedAt = Date.now()
                weather.nextRequestAt = 0
                Qt.callLater(weather.refresh)
            } else if (Number.isFinite(data?.current?.temperature_2m)) {
                weather.nextRequestAt = Date.now() + 15 * 60 * 1000
                weather.temperatureUpdatedAt = Date.now()
                weather.code = data.current.weather_code ?? -1
                weather.updateDaylight(data)
                weather.temperature = data.current.temperature_2m
            }
        }
    }
}
