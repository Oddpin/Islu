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
    readonly property point addCenter: Qt.point(content.x + entry.x + addButton.x + addButton.width / 2,
        content.y + entry.y + addButton.y + addButton.height / 2)
    property bool editing: false
    property int editingTaskKey: -1
    property int nextTaskKey: 0
    property string newTaskDraft: ""
    readonly property bool editingTask: editingTaskKey >= 0
    readonly property int completedCount: {
        let count = 0
        for (let i = 0; i < tasks.count; i++)
            if (tasks.get(i).done) count++
        return count
    }
    readonly property real scrollLimit: Math.max(0, taskList.contentHeight - taskList.height)
    readonly property color foreground: "#f2eee8"
    readonly property color muted: "#b4aba3"
    readonly property color accent: "#aed4b7"
    function containsScrollPoint(position: point): bool {
        return scrollLimit > 0 && taskList.contains(taskList.mapFromItem(page, position))
    }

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
        cancelTaskEdit()
        editing = false
        input.focus = false
    }

    function editTask(key: int, title: string): void {
        if (!editingTask)
            newTaskDraft = input.text
        editingTaskKey = key
        input.text = title
        editing = true
        input.forceActiveFocus()
        input.selectAll()
    }

    function cancelTaskEdit(): void {
        if (!editingTask)
            return
        editingTaskKey = -1
        input.text = newTaskDraft
        newTaskDraft = ""
    }

    function addTask(): void {
        const title = input.text.trim()
        if (!title)
            return

        if (editingTask) {
            for (let i = 0; i < tasks.count; i++) {
                if (tasks.get(i).taskKey === editingTaskKey) {
                    tasks.setProperty(i, "title", title)
                    break
                }
            }
            cancelTaskEdit()
        } else {
            tasks.insert(0, { title, done: false, taskKey: nextTaskKey++ })
            taskList.positionViewAtBeginning()
            input.clear()
        }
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
                const valid = entries.filter(task => typeof task?.title === "string" && task.title.trim())
                const sorted = valid.filter(task => task.done !== true).concat(valid.filter(task => task.done === true))
                for (const task of sorted)
                    tasks.append({ title: task.title, done: task.done === true, taskKey: nextTaskKey++ })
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
        id: content

        anchors.fill: parent
        anchors.leftMargin: 25
        anchors.rightMargin: 25
        anchors.topMargin: 15
        anchors.bottomMargin: 12

        Text {
            id: heading

            text: "To-do"
            color: page.foreground
            font.family: page.fontFamily
            font.pixelSize: 16
            font.weight: Font.Medium
        }

        Text {
            anchors.right: parent.right
            anchors.baseline: heading.baseline
            visible: tasks.count > 0
            text: page.completedCount + "/" + tasks.count + " done"
            color: page.completedCount === tasks.count ? page.accent : page.muted
            font.family: page.fontFamily
            font.pixelSize: 11
        }

        ListView {
            id: taskList

            anchors.top: entry.bottom
            anchors.topMargin: 6
            width: parent.width
            height: Math.max(0, parent.height - y)
            clip: true
            interactive: false
            spacing: 1
            model: tasks

            move: Transition {
                NumberAnimation { properties: "x,y"; duration: 200; easing.type: Easing.OutCubic }
            }
            moveDisplaced: Transition {
                NumberAnimation { properties: "x,y"; duration: 200; easing.type: Easing.OutCubic }
            }

            Controls.ScrollBar.vertical: Controls.ScrollBar {
                id: listScrollBar

                policy: page.scrollLimit > 0 ? Controls.ScrollBar.AlwaysOn : Controls.ScrollBar.AlwaysOff
                interactive: true
                width: 9
                leftPadding: 3
                rightPadding: 3
                topPadding: 2
                bottomPadding: 2
                minimumSize: 0.16
                background: Item {}
                contentItem: Rectangle {
                    radius: 2
                    color: listScrollBar.pressed ? page.accent
                        : listScrollBar.hovered ? "#a49c93" : "#69625a"
                    Behavior on color { ColorAnimation { duration: 120 } }
                }
            }

            delegate: Controls.CheckDelegate {
                id: row

                required property int index
                required property string title
                required property bool done
                required property int taskKey

                width: taskList.width - (page.scrollLimit > 0 ? 9 : 0)
                height: 28
                leftPadding: 28
                rightPadding: removeButton.width + editButton.width + 10
                hoverEnabled: true
                checked: done
                text: title
                onToggled: {
                    const oldIndex = index
                    tasks.setProperty(oldIndex, "done", checked)
                    const destination = checked ? tasks.count - 1 : 0
                    if (destination !== oldIndex)
                        tasks.move(oldIndex, destination, 1)
                    page.save()
                }

                background: Rectangle {
                    radius: 8
                    color: rowHover.hovered || row.visualFocus ? "#272420" : "transparent"
                    Behavior on color { ColorAnimation { duration: 130 } }
                }

                HoverHandler {
                    id: rowHover

                    blocking: false
                    cursorShape: Qt.PointingHandCursor
                }

                indicator: Rectangle {
                    x: 5
                    anchors.verticalCenter: parent.verticalCenter
                    width: 14
                    height: width
                    radius: width / 2
                    antialiasing: true
                    color: row.done ? "#405747" : "transparent"
                    border.width: row.done ? 0 : 1
                    border.color: row.hovered ? page.accent : "#837c73"

                    Shape {
                        anchors.centerIn: parent
                        visible: row.done
                        width: 12
                        height: 12
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            fillColor: "transparent"
                            strokeColor: page.accent
                            strokeWidth: 1.5
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin
                            PathSvg { path: "M3 6 L5.2 8.2 L9 4" }
                        }
                    }
                }

                contentItem: Text {
                    text: row.title
                    textFormat: Text.PlainText
                    elide: Text.ElideRight
                    verticalAlignment: Text.AlignVCenter
                    color: row.done ? "#969087" : page.foreground
                    font.family: page.fontFamily
                    font.pixelSize: 13
                    font.weight: Font.Normal
                    font.strikeout: row.done
                    Behavior on color { ColorAnimation { duration: 150 } }
                }

                Controls.Button {
                    id: editButton

                    anchors.right: removeButton.left
                    anchors.rightMargin: 2
                    anchors.verticalCenter: parent.verticalCenter
                    width: 25
                    height: 25
                    padding: 0
                    opacity: removeButton.opacity
                    visible: opacity > 0
                    enabled: rowHover.hovered
                    hoverEnabled: true
                    focusPolicy: Qt.NoFocus
                    Accessible.name: "Edit " + row.title
                    onClicked: page.editTask(row.taskKey, row.title)

                    background: Rectangle {
                        radius: 7
                        color: editButton.hovered ? "#343832" : "transparent"
                    }

                    Shape {
                        anchors.centerIn: parent
                        width: 16
                        height: 16
                        preferredRendererType: Shape.CurveRenderer
                        ShapePath {
                            strokeColor: editButton.hovered ? page.accent : page.muted
                            strokeWidth: 1.3
                            fillColor: "transparent"
                            capStyle: ShapePath.RoundCap
                            joinStyle: ShapePath.RoundJoin
                            PathSvg { path: "M3 10.5 L10.5 3 L13 5.5 L5.5 13 L3 13 Z M9.5 4 L12 6.5" }
                        }
                    }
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
                        if (page.editingTaskKey === row.taskKey)
                            page.cancelTaskEdit()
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
                        color: removeButton.hovered ? "#372b28" : "transparent"
                        Behavior on color { ColorAnimation { duration: 130 } }
                    }

                    Shape {
                        anchors.centerIn: parent
                        width: 16
                        height: 16
                        preferredRendererType: Shape.CurveRenderer
                        scale: removeButton.down ? 0.88 : rowHover.hovered ? 1 : 0.87

                        Behavior on scale {
                            NumberAnimation { duration: 155; easing.type: Easing.OutCubic }
                        }

                        ShapePath {
                            strokeWidth: 1.25
                            strokeColor: removeButton.hovered ? "#e3aca5" : page.muted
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

            Column {
                anchors.centerIn: parent
                visible: tasks.count === 0
                spacing: 6

                Shape {
                    anchors.horizontalCenter: parent.horizontalCenter
                    width: 24
                    height: 24
                    preferredRendererType: Shape.CurveRenderer
                    ShapePath {
                        fillColor: "transparent"
                        strokeColor: "#8ca594"
                        strokeWidth: 1.6
                        capStyle: ShapePath.RoundCap
                        joinStyle: ShapePath.RoundJoin
                        PathSvg { path: "M5 6 H7 M11 6 H19 M5 12 L7 14 L10 10 M13 12 H19 M5 18 H7 M11 18 H19" }
                    }
                }

                Text {
                    anchors.horizontalCenter: parent.horizontalCenter
                    text: "No tasks yet"
                    color: page.muted
                    font.family: page.fontFamily
                    font.pixelSize: 12
                }
            }
        }

        Rectangle {
            id: entry

            anchors.top: heading.bottom
            anchors.topMargin: 7
            width: parent.width
            height: 32
            radius: 10
            color: "#25221f"
            border.width: 1
            border.color: page.editing ? "#64806b" : "#39342f"
            Behavior on border.color { ColorAnimation { duration: 140 } }

            Controls.TextField {
                id: input

                anchors.fill: parent
                anchors.rightMargin: page.editingTask ? 63 : 34
                leftPadding: 10
                rightPadding: 4
                placeholderText: page.editingTask ? "Edit task" : "Add a task"
                Accessible.name: placeholderText
                placeholderTextColor: page.muted
                color: page.foreground
                font.family: page.fontFamily
                font.pixelSize: 13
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
                id: cancelEdit

                anchors.right: addButton.left
                anchors.verticalCenter: parent.verticalCenter
                width: 27
                height: 26
                padding: 0
                visible: page.editingTask
                hoverEnabled: true
                focusPolicy: Qt.NoFocus
                Accessible.name: "Cancel edit"
                onClicked: page.cancelTaskEdit()
                background: Item {}
                contentItem: Text {
                    text: "×"
                    color: cancelEdit.hovered ? page.foreground : page.muted
                    font.pixelSize: 17
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }

            Controls.Button {
                id: addButton

                anchors.right: parent.right
                anchors.rightMargin: 2
                anchors.verticalCenter: parent.verticalCenter
                width: 28
                height: 26
                padding: 0
                hoverEnabled: true
                focusPolicy: Qt.NoFocus
                enabled: input.text.trim().length > 0
                Accessible.name: page.editingTask ? "Save task" : "Add task"
                onClicked: page.addTask()

                background: Rectangle {
                    radius: 7
                    color: addButton.enabled ? (addButton.hovered ? "#405649" : "#324236") : "transparent"
                    Behavior on color { ColorAnimation { duration: 130 } }
                }

                contentItem: Text {
                    text: page.editingTask ? "✓" : "+"
                    color: addButton.enabled ? page.accent : "#918b82"
                    font.pixelSize: 18
                    horizontalAlignment: Text.AlignHCenter
                    verticalAlignment: Text.AlignVCenter
                }
            }
        }
    }

}
