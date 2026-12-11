pragma ComponentBehavior: Bound

import QtQuick
import QtQuick.Controls.Basic as Controls
import QtQuick.Shapes
import QtCore
import Quickshell

Item {
    id: page

    required property string fontFamily
    property bool persistent: true
    property alias draftText: input.text
    readonly property point addCenter: addButton.mapToItem(page, addButton.width / 2, addButton.height / 2)
    property bool editing: false
    readonly property real scrollLimit: Math.max(0, taskList.contentHeight - taskList.height)

    function scrollBy(delta: real): bool {
        if (scrollLimit <= 0)
            return false

        const top = taskList.originY
        const next = Math.max(top, Math.min(top + scrollLimit, taskList.contentY + delta))
        if (Math.abs(next - taskList.contentY) < 0.5)
            return false

        taskList.contentY = next
        return true
    }

    function finishEditing(): void {
        editing = false
        input.focus = false
    }

    function addTask(): void {
        const title = input.text.trim()
        if (!title)
            return

        tasks.insert(0, { title, done: false })
        taskList.positionViewAtBeginning()
        input.clear()
        save()
    }

    function save(): void {
        if (!persistent)
            return
        const entries = []
        for (let i = 0; i < tasks.count; i++) {
            const task = tasks.get(i)
            entries.push({ title: task.title, done: task.done })
        }
        storage.setValue("entries", JSON.stringify(entries))
        storage.sync()
    }

    Component.onCompleted: {
        if (!persistent)
            return
        try {
            const entries = JSON.parse(storage.value("entries", "[]"))
            if (Array.isArray(entries)) {
                for (const task of entries) {
                    if (typeof task?.title === "string" && task.title.trim())
                        tasks.append({ title: task.title, done: task.done === true })
                }
            }
        } catch (error) {
            console.warn("Islu could not read its tasks:", error)
        }
    }
    onEnabledChanged: {
        if (!enabled)
            finishEditing()
    }

    Settings {
        id: storage

        location: "file://" + Quickshell.statePath("todo.ini")
    }

    ListModel { id: tasks }

    Item {
        anchors.fill: parent
        anchors.leftMargin: 21
        anchors.rightMargin: 21
        anchors.topMargin: 14
        anchors.bottomMargin: 13

        Text {
            id: heading

            x: 4
            text: "To-Do"
            color: "#f0edf6"
            font.family: page.fontFamily
            font.pixelSize: 14
            font.weight: Font.DemiBold
        }

        ListView {
            id: taskList

            anchors.top: heading.bottom
            anchors.topMargin: 7
            width: parent.width
            height: Math.max(0, entry.y - y - 7)
            clip: true
            interactive: false
            model: tasks

            Controls.ScrollBar.vertical: Controls.ScrollBar {
                policy: page.scrollLimit > 0 ? Controls.ScrollBar.AlwaysOn : Controls.ScrollBar.AlwaysOff
                interactive: false
                width: 3
            }

            delegate: Controls.CheckDelegate {
                id: row

                required property int index
                required property string title
                required property bool done

                width: taskList.width - 6
                height: 27
                leftPadding: 27
                rightPadding: removeButton.width + 8
                hoverEnabled: true
                checked: done
                text: title
                onToggled: {
                    tasks.setProperty(index, "done", checked)
                    page.save()
                }

                background: Rectangle {
                    radius: 8
                    color: rowHover.hovered || row.visualFocus ? "#22202a" : "transparent"
                }

                HoverHandler {
                    id: rowHover

                    blocking: false
                }

                indicator: Rectangle {
                    x: 5
                    anchors.verticalCenter: parent.verticalCenter
                    width: 14
                    height: width
                    radius: width / 2
                    color: row.done ? "#302b3b" : "transparent"
                    border.width: row.done ? 0 : 1
                    border.color: "#746c85"

                    Text {
                        anchors.centerIn: parent
                        visible: row.done
                        text: "✓"
                        color: "#a59ab8"
                        font.pixelSize: 10
                    }
                }

                contentItem: Text {
                    text: row.title
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                    color: row.done ? "#928b9f" : "#eeeaf3"
                    font.family: page.fontFamily
                    font.pixelSize: 13
                    font.strikeout: row.done
                    Behavior on color { ColorAnimation { duration: 150 } }
                }

                Controls.Button {
                    id: removeButton

                    anchors.right: parent.right
                    anchors.rightMargin: 3
                    anchors.verticalCenter: parent.verticalCenter
                    width: 25
                    height: 25
                    padding: 0
                    opacity: rowHover.hovered ? 1 : 0
                    visible: opacity > 0
                    enabled: rowHover.hovered
                    hoverEnabled: true
                    focusPolicy: Qt.NoFocus
                    Accessible.name: "Delete " + row.title
                    onClicked: {
                        tasks.remove(row.index)
                        taskList.forceLayout()
                        taskList.returnToBounds()
                        page.save()
                    }

                    Behavior on opacity {
                        NumberAnimation { duration: 145; easing.type: Easing.OutCubic }
                    }

                    background: Rectangle {
                        radius: 8
                        color: removeButton.hovered ? "#352731" : "transparent"
                        Behavior on color { ColorAnimation { duration: 130 } }
                    }

                    Shape {
                        anchors.centerIn: parent
                        width: 16
                        height: 16
                        scale: removeButton.down ? 0.88 : rowHover.hovered ? 1 : 0.87

                        Behavior on scale {
                            NumberAnimation { duration: 155; easing.type: Easing.OutCubic }
                        }

                        ShapePath {
                            strokeWidth: 1.25
                            strokeColor: removeButton.hovered ? "#edb6c4" : "#b0a6ba"
                            fillColor: "transparent"
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin
                            Behavior on strokeColor { ColorAnimation { duration: 130 } }

                            PathSvg {
                                path: "M2.75 4.65 H13.25"
                                    + " M6.1 4.55 V3.65 Q6.1 2.8 7 2.8 H9 Q9.9 2.8 9.9 3.65 V4.55"
                                    + " M4.15 6.5 L4.65 11.75 Q4.8 13.3 6.4 13.3 H9.6 Q11.2 13.3 11.35 11.75 L11.85 6.5"
                                    + " M6.8 7.65 L6.95 10.6 M9.2 7.65 L9.05 10.6"
                            }
                        }
                    }
                }
            }

            Text {
                anchors.centerIn: parent
                visible: tasks.count === 0
                text: "No tasks yet"
                color: "#928b9f"
                font.family: page.fontFamily
                font.pixelSize: 12
            }
        }

        Rectangle {
            id: entry

            anchors.bottom: parent.bottom
            width: parent.width
            height: 30
            radius: 9
            color: "#211e2a"
            border.width: page.editing ? 1 : 0
            border.color: "#716582"

            Controls.TextField {
                id: input

                anchors.fill: parent
                anchors.rightMargin: 34
                leftPadding: 10
                rightPadding: 4
                placeholderText: "Add a task"
                Accessible.name: placeholderText
                placeholderTextColor: "#aaa2b5"
                color: "#f0edf6"
                font.family: page.fontFamily
                font.pixelSize: 12
                background: Item {}
                selectByMouse: true
                onPressed: {
                    page.editing = true
                    forceActiveFocus()
                }
                onAccepted: page.addTask()
                Keys.onEscapePressed: page.finishEditing()
            }

            Controls.Button {
                id: addButton

                anchors.right: parent.right
                anchors.rightMargin: 2
                anchors.verticalCenter: parent.verticalCenter
                width: 29
                height: 26
                padding: 0
                hoverEnabled: true
                focusPolicy: Qt.NoFocus
                enabled: input.text.trim().length > 0
                Accessible.name: "Add task"
                onClicked: page.addTask()

                background: Rectangle {
                    radius: 7
                    color: addButton.hovered ? "#41374e" : "transparent"
                }

                contentItem: Text {
                    text: "+"
                    color: addButton.enabled ? "#ded3f0" : "#777081"
                    font.pixelSize: 18
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }
}
