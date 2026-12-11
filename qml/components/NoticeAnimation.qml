import QtQuick

Behavior {
    id: motion

    NumberAnimation {
        duration: motion.targetValue > 0 ? 355 : 250
        easing.type: Easing.BezierSpline
        easing.bezierCurve: motion.targetValue > 0
            ? [0.25, 0, 0.22, 1, 1, 1] : [0.38, 0, 0.62, 1, 1, 1]
    }
}
