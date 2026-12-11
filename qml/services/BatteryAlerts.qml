import QtQuick
import Quickshell

Scope {
    id: alerts

    required property bool enabled
    required property bool onBattery
    required property real level
    required property int threshold

    property bool powerKnown: false
    property bool wasOnBattery: false
    property bool lowSent: false
    property int previousThreshold: -1

    signal notice(string kind)

    onEnabledChanged: {
        if (enabled) {
            updateDelay.restart()
        } else {
            updateDelay.stop()
            powerKnown = false
            lowSent = false
        }
    }
    onOnBatteryChanged: updateDelay.restart()
    onLevelChanged: updateDelay.restart()
    onThresholdChanged: updateDelay.restart()
    Component.onCompleted: updateDelay.restart()

    Timer {
        id: updateDelay

        interval: 250
        onTriggered: {
            if (!alerts.enabled || !Number.isFinite(alerts.level) || alerts.level < 0 || alerts.level > 1)
                return

            const pluggedIn = alerts.powerKnown && alerts.wasOnBattery && !alerts.onBattery
            const percent = Math.round(alerts.level * 100)
            const threshold = alerts.threshold
            const thresholdChanged = alerts.previousThreshold !== threshold
            alerts.powerKnown = true
            alerts.wasOnBattery = alerts.onBattery
            alerts.previousThreshold = threshold

            // Rearm 3 points above the threshold.
            if (!alerts.onBattery || percent >= threshold + 3 || (thresholdChanged && percent > threshold))
                alerts.lowSent = false

            if (pluggedIn) {
                alerts.notice("charging")
            } else if (alerts.onBattery && percent <= threshold && !alerts.lowSent) {
                alerts.lowSent = true
                alerts.notice("low")
            }
        }
    }
}
