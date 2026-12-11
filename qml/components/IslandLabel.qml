import QtQuick

Text {
    required property real panelOpacity

    style: panelOpacity < 0.5 ? Text.Outline : Text.Normal
    styleColor: Qt.rgba(0.035, 0.03, 0.045, Math.max(0, 1 - 2 * panelOpacity))
}
