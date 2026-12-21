import QtQuick

QtObject {
    id: blend

    required property int count
    required property int destination
    required property bool animated

    property int targetIndex: 0
    property real progress: 1
    property var origin: Array.from({length: count}, (_, index) => index === 0 ? 1 : 0)
    readonly property var weights: origin.map((weight, index) =>
        weight * (1 - progress) + (index === targetIndex ? progress : 0))

    // A new selection starts from the exact mix already on screen.
    function select(): void {
        if (destination < 0 || destination >= count)
            return
        if (!animated) {
            motion.stop()
            targetIndex = destination
            progress = 1
        } else if (targetIndex !== destination) {
            const current = weights
            motion.stop()
            origin = current
            targetIndex = destination
            progress = 0
            motion.start()
        }
    }

    function offset(index: int): real {
        return weights.reduce((distance, weight, other) => distance + Math.sign(index - other) * weight, 0)
    }

    onDestinationChanged: select()
    onAnimatedChanged: if (!animated) select()
    Component.onCompleted: select()

    property NumberAnimation motion: NumberAnimation {
        target: blend
        property: "progress"
        to: 1
        duration: 280
        easing.type: Easing.InOutSine
    }
}
