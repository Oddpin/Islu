import QtQuick
import QtQuick.Shapes
import QtQuick.Window
import QtQuick.Controls.Basic as Controls

Item {
    id: notice

    required property string detail
    required property string kind
    required property bool connected
    required property string fontFamily
    required property real panelOpacity
    property string location: ""
    property string heading: ""
    property string sourceLabel: ""
    property string iconUrl: ""
    property string desktopIconUrl: ""
    property string expandedDetail: detail
    property string expandedRichText: ""
    signal linkActivated(string url)
    property real expansion: 0
    property real compactWidth: 264
    property real expandedWidth: Math.max(compactWidth, detailWidth)
    property real expandedHeight: detailHeight
    readonly property bool hasDetail: detail.length > 0
    readonly property bool bluetooth: kind === "bluetooth" || kind === "bluetooth-pairing"
    readonly property bool usb: kind === "usb" || kind === "usb-safe"
    readonly property bool download: kind === "download"
    readonly property bool transfer: kind === "transfer"
    readonly property bool update: kind === "update"
    readonly property bool networkError: kind === "network-error"
    readonly property bool systemError: kind === "system-error"
    readonly property bool screenshot: kind === "screenshot"
    readonly property bool microphone: kind === "microphone"
    readonly property bool message: kind === "message"
    readonly property bool email: kind === "email"
    readonly property bool reminder: kind === "reminder"
    readonly property bool other: kind === "other"
    readonly property bool inboxNotice: message || email
    readonly property bool appNotice: inboxNotice || reminder || other
    readonly property bool activity: download || transfer || update || networkError || systemError || screenshot
        || microphone || kind === "bluetooth-pairing" || kind === "usb-safe" || appNotice
    readonly property real padding: appNotice ? 12 : 15
    readonly property real iconSlotSize: appNotice ? 28 : 18
    readonly property real textSpacing: inboxNotice ? 4 : 1
    readonly property real verticalPadding: inboxNotice ? 18 : 22
    readonly property color messageInk: "#bcb8b3"
    readonly property real detailWidth: Math.min(activity ? 448 : 384, contentWidth)
    readonly property real contentWidth: Math.ceil(padding * 2 + iconSlotSize + 10
        + Math.max(status.implicitWidth + (sourceLabel ? 10 + Math.min(72, source.implicitWidth) : 0),
            description.implicitWidth + (location ? 6 + fullFolderMetrics.advanceWidth : 0),
            appNotice ? expandedTextMetrics.advanceWidth : 0))
    readonly property bool longActivity: activity && (contentWidth > compactWidth
        || (appNotice && (expandedDetail !== detail || expandedRichText.includes("<a "))))
    readonly property real detailProgress: longActivity ? expansion : 0
    readonly property real detailHeight: longActivity ? Math.max(54, Math.ceil(verticalPadding + 2
        + status.implicitHeight + textSpacing + fullDetails.implicitHeight)) : 54
    readonly property real compactTextWidth: Math.max(0, compactWidth - 2 * padding - iconSlotSize - 10)
    readonly property real compactFolderWidth: Math.max(compactTextWidth * 0.48, compactTextWidth - description.implicitWidth - 6)
    readonly property string lastFolder: location.slice(location.lastIndexOf("/") + 1)
    readonly property string compactLocation: {
        if (!location || fullFolderMetrics.advanceWidth <= compactFolderWidth)
            return location
        return shortFolderMetrics.advanceWidth <= compactFolderWidth ? "…/" + lastFolder : lastFolder
    }

    TextMetrics {
        id: fullFolderMetrics
        text: (notice.hasDetail ? "· " : "") + notice.location
        font: folder.font
    }

    TextMetrics {
        id: shortFolderMetrics
        text: (notice.hasDetail ? "· " : "") + "…/" + notice.lastFolder
        font: folder.font
    }

    TextMetrics {
        id: expandedTextMetrics
        text: notice.expandedDetail.replace(/\n/g, " ")
        font: description.font
    }

    Item {
        id: iconSlot
        anchors.left: parent.left
        anchors.leftMargin: notice.padding
        anchors.verticalCenter: parent.verticalCenter
        width: notice.iconSlotSize
        height: width
    }

    Shape {
        id: noticeGlyph
        anchors.centerIn: iconSlot
        width: 18
        height: 18
        visible: !appIcon.visible && !desktopIcon.visible
        preferredRendererType: Shape.CurveRenderer
        readonly property color ink: notice.networkError || notice.systemError ? "#c5a29a" : notice.connected ? "#c0c0ba" : "#9d9b96"

        ShapePath {
            strokeWidth: 1.5
            strokeColor: noticeGlyph.ink
            fillColor: "transparent"
            capStyle: ShapePath.RoundCap
            PathSvg {
                path: notice.download
                    ? "M9 2.5 V11.5 M5.5 8 L9 11.5 L12.5 8 M2.5 12.5 V15.5 Q2.5 16.5 3.5 16.5 H14.5 Q15.5 16.5 15.5 15.5 V12.5"
                    : notice.networkError || notice.systemError
                    ? "M8.2 2.9 Q9 1.5 9.8 2.9 L16 13.8 Q16.8 15.2 15.2 15.2 H2.8 Q1.2 15.2 2 13.8 Z M9 6.3 V10.2"
                    : notice.screenshot
                    ? "M2 6 V3 Q2 2 3 2 H6 M12 2 H15 Q16 2 16 3 V6 M16 12 V15 Q16 16 15 16 H12 M6 16 H3 Q2 16 2 15 V12 M6 6 H12 V12 H6 Z"
                    : notice.microphone
                    ? (notice.connected
                        ? "M9 2 A2.7 2.7 0 0 1 11.7 4.7 V8.2 A2.7 2.7 0 0 1 6.3 8.2 V4.7 A2.7 2.7 0 0 1 9 2 Z M4.2 8.3 V9 A4.8 4.8 0 0 0 13.8 9 V8.3 M9 13.8 V16.3 M6.5 16.3 H11.5"
                        : "M9 2 A2.7 2.7 0 0 1 11.7 4.7 V7 M6.3 7.5 V8.2 A2.7 2.7 0 0 0 9 10.9 M4.2 8.3 V9 A4.8 4.8 0 0 0 9 13.8 M13.8 8.3 V9 Q13.8 10.5 13 11.7 M9 13.8 V16.3 M6.5 16.3 H11.5 M2 2 L16 16")
                    : notice.message
                    ? "M3 3.5 H15 Q16.5 3.5 16.5 5 V11.5 Q16.5 13 15 13 H7 L3 16 V13 Q1.5 13 1.5 11.5 V5 Q1.5 3.5 3 3.5 Z M5 7 H13 M5 10 H10"
                    : notice.email
                    ? "M3 4 H15 Q16.5 4 16.5 5.5 V12.5 Q16.5 14 15 14 H3 Q1.5 14 1.5 12.5 V5.5 Q1.5 4 3 4 Z M2 5 L9 10.2 L16 5"
                    : notice.reminder
                    ? "M3 3.5 H15 Q16 3.5 16 4.5 V15 Q16 16 15 16 H3 Q2 16 2 15 V4.5 Q2 3.5 3 3.5 Z M5.5 2 V5 M12.5 2 V5 M2 7.5 H16 M6 11 H9"
                    : notice.other
                    ? "M9 2.5 C6 2.5 4.5 4.5 4.5 7 V10.5 L2.8 13 H15.2 L13.5 10.5 V7 C13.5 4.5 12 2.5 9 2.5 Z M7 15 Q9 17 11 15"
                    : notice.transfer
                    ? "M2.5 6 H15.5 M12 2.5 L15.5 6 L12 9.5 M15.5 12 H2.5 M6 8.5 L2.5 12 L6 15.5"
                    : notice.update
                    ? "M15.5 6.7 A6.6 6.6 0 0 0 4.1 4.4 L2.7 6 M2.7 2.7 V6 H6 M2.5 11.3 A6.6 6.6 0 0 0 13.9 13.6 L15.3 12 M15.3 15.3 V12 H12"
                    : notice.usb
                    ? (notice.connected
                        ? "M9 15.5 V2 M6.5 4.5 L9 2 L11.5 4.5 M9 11 L4 8 V6 M9 13 L14 10 V6"
                        : "M9 2 V6 M6.5 4.5 L9 2 L11.5 4.5 M9 13 V15.5 M9 11 L4 8 V6 M12 11.5 L14 10 V6 M1.8 2.5 L16.2 16.9")
                    : notice.bluetooth
                    ? (notice.connected
                        ? "M9 1.5 L9 16.5 L13.5 12.2 L4.5 4.5 M4.5 13.5 L13.5 5.8 L9 1.5"
                        : "M9 1.5 L13.5 5.8 L11.6 7.5 M9 13 L9 16.5 L11 14.6 M4.5 13.5 L6.4 11.9 M2 2 L16 16")
                    : notice.connected
                    ? "M1.5 6.8 A10.6 10.6 0 0 1 16.5 6.8 M4.1 9.5 A6.9 6.9 0 0 1 13.9 9.5 M6.7 12.1 A3.3 3.3 0 0 1 11.3 12.1"
                    : "M7.8 3.8 A10.6 10.6 0 0 1 16.5 6.8 M4.1 9.5 A6.9 6.9 0 0 1 6.0 8.1 M11.7 8.1 A6.9 6.9 0 0 1 13.9 9.5 M6.7 12.1 A3.3 3.3 0 0 1 9 11.2 M1.8 2.5 L16.2 16.9"
            }
        }

        Rectangle {
            x: 7.7; y: 14.1
            width: 2.6; height: 2.6; radius: 1.3
            color: noticeGlyph.ink
            visible: !notice.bluetooth && !notice.usb && !notice.activity
        }

        Rectangle {
            x: 2.5; y: 4.5
            width: 3; height: 3; radius: 1.5
            color: noticeGlyph.ink
            visible: notice.usb && notice.connected
        }

        Rectangle {
            x: 12.5; y: 4.5
            width: 3; height: 3; radius: 0.5
            color: noticeGlyph.ink
            visible: notice.usb
        }

        Rectangle {
            x: 8.2; y: 12
            width: 1.6; height: 1.6; radius: 0.8
            color: noticeGlyph.ink
            visible: notice.networkError || notice.systemError
        }

        Rectangle {
            x: 7.5; y: 14.5
            width: 3; height: 3; radius: 1.5
            color: noticeGlyph.ink
            visible: notice.usb
        }
    }

    Image {
        id: appIcon
        anchors.fill: iconSlot
        source: notice.appNotice ? notice.iconUrl : ""
        sourceSize: Qt.size(Math.ceil(width * Screen.devicePixelRatio), Math.ceil(height * Screen.devicePixelRatio))
        fillMode: Image.PreserveAspectFit
        visible: appIcon.status === Image.Ready
        smooth: true
    }

    Image {
        id: desktopIcon
        anchors.fill: iconSlot
        source: notice.appNotice && !appIcon.visible ? notice.desktopIconUrl : ""
        sourceSize: appIcon.sourceSize
        fillMode: Image.PreserveAspectFit
        visible: desktopIcon.status === Image.Ready && !appIcon.visible
        smooth: true
    }

    Column {
        anchors.left: iconSlot.right
        anchors.leftMargin: 10
        anchors.right: parent.right
        anchors.rightMargin: notice.padding
        anchors.verticalCenter: parent.verticalCenter
        spacing: notice.textSpacing

        Item {
            width: parent.width
            height: status.implicitHeight

            IslandLabel {
                id: status
                width: Math.max(0, parent.width - (notice.sourceLabel ? source.width + 10 : 0))
                panelOpacity: notice.panelOpacity
                text: notice.heading || (notice.download ? "Download complete" : notice.transfer ? "Transfer complete" : notice.update ? "Updates available"
                    : notice.networkError ? "Connection failed"
                    : notice.screenshot ? "Screenshot saved"
                    : (notice.usb ? "USB" : notice.bluetooth ? "Bluetooth" : "Wi-Fi") + (notice.connected ? " connected" : " disconnected"))
                textFormat: Text.PlainText
                color: notice.inboxNotice ? "#f0eeea" : "#deded9"
                font.family: notice.fontFamily
                font.pixelSize: 13
                font.weight: notice.inboxNotice ? Font.Medium : Font.Normal
                elide: Text.ElideRight
            }

            IslandLabel {
                id: source
                anchors.right: parent.right
                anchors.verticalCenter: parent.verticalCenter
                width: Math.min(implicitWidth, 72)
                visible: notice.sourceLabel.length > 0
                panelOpacity: notice.panelOpacity
                text: notice.sourceLabel
                textFormat: Text.PlainText
                color: notice.inboxNotice ? "#93908c" : "#a09e99"
                font.family: notice.fontFamily
                font.pixelSize: 10
                elide: Text.ElideRight
            }
        }

        Item {
            id: detailArea
            width: parent.width
            function availableHeight(panelHeight: real): real {
                return Math.max(0, panelHeight - notice.verticalPadding - status.implicitHeight - parent.spacing)
            }
            height: Math.min(availableHeight(notice.height),
                description.implicitHeight + (fullDetails.implicitHeight - description.implicitHeight) * notice.detailProgress)
            visible: notice.hasDetail || notice.location.length > 0

            IslandLabel {
                id: description
                width: Math.min(implicitWidth, Math.max(0, parent.width - (notice.location ? folder.width + 6 : 0)))
                panelOpacity: notice.panelOpacity
                text: notice.detail
                textFormat: Text.PlainText
                color: notice.inboxNotice ? notice.messageInk : "#a6a49f"
                font.family: notice.fontFamily
                font.pixelSize: notice.inboxNotice ? 12 : 11
                elide: notice.download || notice.transfer ? Text.ElideMiddle : Text.ElideRight
                opacity: Math.max(0, 1 - 2 * notice.detailProgress)
            }

            IslandLabel {
                id: folder
                x: description.width + (notice.hasDetail ? 6 : 0)
                width: Math.min(implicitWidth, Math.max(parent.width * 0.48, parent.width - description.implicitWidth - 6))
                visible: notice.location.length > 0
                panelOpacity: notice.panelOpacity
                text: (notice.hasDetail ? "· " : "") + notice.compactLocation
                textFormat: Text.PlainText
                color: "#a6a49f"
                font.family: notice.fontFamily
                font.pixelSize: 11
                elide: Text.ElideRight
                opacity: description.opacity
            }

            Flickable {
                id: expandedDetails
                readonly property bool overflows: contentHeight > detailArea.availableHeight(notice.expandedHeight) + 1
                anchors.fill: parent
                contentWidth: width
                contentHeight: fullDetails.implicitHeight
                clip: true
                opacity: Math.max(0, 2 * notice.detailProgress - 1)
                visible: notice.longActivity
                enabled: opacity > 0.8
                interactive: overflows && notice.detailProgress >= 0.99
                boundsBehavior: Flickable.StopAtBounds
                flickableDirection: Flickable.VerticalFlick
                onOpacityChanged: if (opacity === 0) contentY = 0
                onOverflowsChanged: if (!overflows) contentY = 0

                Controls.ScrollBar.vertical: Controls.ScrollBar {
                    width: 5
                    policy: expandedDetails.overflows && notice.detailProgress >= 0.99
                        ? Controls.ScrollBar.AlwaysOn : Controls.ScrollBar.AlwaysOff
                    contentItem: Rectangle { radius: 2; color: "#726f6a" }
                }

                Column {
                    id: fullDetails
                    width: Math.max(0, notice.expandedWidth - 2 * notice.padding - notice.iconSlotSize - 10 - 6)
                    spacing: 3

                    IslandLabel {
                        width: parent.width
                        visible: notice.hasDetail
                        panelOpacity: notice.panelOpacity
                        text: notice.expandedRichText || notice.expandedDetail
                        textFormat: notice.expandedRichText ? Text.RichText : Text.PlainText
                        wrapMode: Text.Wrap
                        color: notice.inboxNotice ? notice.messageInk : "#deded9"
                        font.family: notice.fontFamily
                        font.pixelSize: 12
                        onLinkActivated: url => notice.linkActivated(url)
                        HoverHandler {
                            cursorShape: parent.hoveredLink ? Qt.PointingHandCursor : Qt.ArrowCursor
                            blocking: false
                        }
                    }

                    IslandLabel {
                        width: parent.width
                        visible: notice.location.length > 0
                        panelOpacity: notice.panelOpacity
                        text: notice.location
                        textFormat: Text.PlainText
                        wrapMode: Text.Wrap
                        color: "#a6a49f"
                        font.family: notice.fontFamily
                        font.pixelSize: 11
                    }
                }
            }
        }
    }
}
