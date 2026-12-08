import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import org.kde.kirigami as Kirigami

/**
 * LocalSendView.qml - Clean, professional Send Local (LocalSend) device & file transfer sub-view
 * Designed strictly to KDE Plasma 6 & GNOME HIG: zero duplicate buttons, clear status, direct peer sending.
 */
Rectangle {
    id: root

    property bool isDarkTheme: true
    property var devicesModel: []
    property var backend: null
    property var selectedDevice: null

    property color accentColor: (Kirigami.Theme.highlightColor !== undefined && Kirigami.Theme.highlightColor.a > 0) ? Kirigami.Theme.highlightColor : "#3584e4"
    property color accentTextColor: (Kirigami.Theme.highlightedTextColor !== undefined && Kirigami.Theme.highlightedTextColor.a > 0) ? Kirigami.Theme.highlightedTextColor : "#ffffff"

    signal backClicked()
    signal refreshClicked()
    signal openLocalSendClicked()
    signal browseFilesClicked()
    signal clearStagedFilesClicked()
    signal toggleReceiveClicked()
    signal sendToPeerClicked(string peerIp, int peerPort, string peerName, string filePath)

    color: "transparent"

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        // Header: Back Navigation, Title, and Refresh Button
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                radius: 16
                color: backMouse.containsMouse ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0, 0, 0, 0.1)) : "transparent"

                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    source: "go-previous-symbolic"
                    isMask: true
                    color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                }

                MouseArea {
                    id: backMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.backClicked()
                }
            }

            Text {
                text: i18n("Send Local")
                font.pixelSize: 15
                font.weight: Font.Bold
                color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                Layout.fillWidth: true
            }

            // Refresh Button
            Rectangle {
                Layout.preferredWidth: 32
                Layout.preferredHeight: 32
                radius: 16
                color: refreshMouse.containsMouse ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0, 0, 0, 0.1)) : "transparent"

                Kirigami.Icon {
                    id: refreshIcon
                    anchors.centerIn: parent
                    width: 16
                    height: 16
                    source: "view-refresh-symbolic"
                    isMask: true
                    color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                }

                MouseArea {
                    id: refreshMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        refreshAnim.start()
                        root.refreshClicked()
                    }
                }

                RotationAnimation {
                    id: refreshAnim
                    target: refreshIcon
                    from: 0
                    to: 360
                    duration: 600
                    easing.type: Easing.OutCubic
                }
            }
        }

        // Subtle Section Divider
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.08) : Qt.rgba(0, 0, 0, 0.08)
        }

        // Service & Network Status Card
        Rectangle {
            Layout.fillWidth: true
            implicitHeight: 52
            radius: 12
            color: (root.backend && root.backend.localsendRunning)
                   ? (root.isDarkTheme ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.16) : Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.10))
                   : (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.03))
            border.color: (root.backend && root.backend.localsendRunning) ? root.accentColor : (root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.08) : Qt.rgba(0, 0, 0, 0.08))
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 12
                anchors.rightMargin: 12
                spacing: 10

                // Status Indicator Dot
                Rectangle {
                    Layout.preferredWidth: 10
                    Layout.preferredHeight: 10
                    radius: 5
                    color: (root.backend && root.backend.localsendRunning) ? root.accentColor : "#9aa0a6"
                }

                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: 2

                    Text {
                        text: (backend && backend.localsendRunning)
                              ? i18n("Receive Mode Active")
                              : i18n("Receive Mode Idle")
                        font.pixelSize: 13
                        font.weight: Font.DemiBold
                        color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                    }

                    Text {
                        text: (backend && backend.localsendRunning)
                              ? ((backend.localsendLocalIp ? (backend.localsendLocalIp + " : 53317 • ") : "") + i18n("Listening (always on when idle)"))
                              : i18n("Always active when not sending")
                        font.pixelSize: 11
                        color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.6) : Qt.rgba(0, 0, 0, 0.55)
                    }
                }

                // Receive Mode Status / Restart Button
                Rectangle {
                    implicitWidth: (backend && backend.localsendRunning) ? 80 : 88
                    implicitHeight: 28
                    radius: 14
                    color: (backend && backend.localsendRunning)
                           ? (root.isDarkTheme ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.22) : Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.14))
                           : (receiveBtnMouse.containsMouse ? Qt.darker(root.accentColor, 1.15) : root.accentColor)
                    border.color: (backend && backend.localsendRunning) ? root.accentColor : "transparent"
                    border.width: 1

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 4

                        Kirigami.Icon {
                            implicitWidth: 12
                            implicitHeight: 12
                            source: (backend && backend.localsendRunning) ? "emblem-default-symbolic" : "document-save-symbolic"
                            fallback: Qt.resolvedUrl("../../icons/document-save-symbolic.svg")
                            isMask: true
                            color: (backend && backend.localsendRunning) ? root.accentColor : root.accentTextColor
                        }

                        Text {
                            text: (backend && backend.localsendRunning) ? i18n("Active") : i18n("Start")
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: (backend && backend.localsendRunning) ? (root.isDarkTheme ? "#ffffff" : root.accentColor) : root.accentTextColor
                        }
                    }

                    MouseArea {
                        id: receiveBtnMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (backend) {
                                backend.startLocalSendReceive()
                                backend.refreshLocalSend()
                            }
                        }
                    }
                }
            }
        }

        // Staged File Card & Send Button (Appears when files are selected for a target device)
        Rectangle {
            id: stagedTransferCard
            visible: Boolean(backend && backend.localsendStagedFiles && backend.localsendStagedFiles.length > 0)
            Layout.fillWidth: true
            implicitHeight: stagedLayout.implicitHeight + 20
            radius: 12
            color: root.isDarkTheme ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.15) : Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.1)
            border.color: root.accentColor
            border.width: 1.5

            ColumnLayout {
                id: stagedLayout
                anchors.top: parent.top
                anchors.left: parent.left
                anchors.right: parent.right
                anchors.margins: 12
                spacing: 8

                // Target and Clear Row
                RowLayout {
                    Layout.fillWidth: true
                    spacing: 8

                    Kirigami.Icon {
                        implicitWidth: 16
                        implicitHeight: 16
                        source: "document-send-symbolic"
                        fallback: Qt.resolvedUrl("../../icons/document-send-symbolic.svg")
                        isMask: true
                        color: root.accentColor
                    }

                    Text {
                        text: root.selectedDevice
                              ? (i18n("Target: ") + (root.selectedDevice.name || root.selectedDevice.alias || root.selectedDevice.ip))
                              : i18n("Select a device below to send")
                        font.pixelSize: 12
                        font.weight: Font.Bold
                        color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    // Clear / Change button
                    Rectangle {
                        implicitWidth: 24
                        implicitHeight: 24
                        radius: 12
                        color: clearMouse.containsMouse ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(0, 0, 0, 0.15)) : "transparent"

                        Text {
                            anchors.centerIn: parent
                            text: "✕"
                            font.pixelSize: 11
                            color: root.isDarkTheme ? "#aaaaaa" : "#666666"
                        }

                        MouseArea {
                            id: clearMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (backend) backend.clearLocalSendStagedFiles()
                            }
                        }
                    }
                }

                // File Info Row
                Rectangle {
                    Layout.fillWidth: true
                    implicitHeight: 34
                    radius: 8
                    color: root.isDarkTheme ? Qt.rgba(0, 0, 0, 0.25) : Qt.rgba(255, 255, 255, 0.6)

                    RowLayout {
                        anchors.fill: parent
                        anchors.leftMargin: 10
                        anchors.rightMargin: 10
                        spacing: 8

                        Kirigami.Icon {
                            implicitWidth: 14
                            implicitHeight: 14
                            source: "text-x-generic-symbolic"
                            fallback: Qt.resolvedUrl("../../icons/document-send-symbolic.svg")
                            isMask: true
                            color: root.isDarkTheme ? "#dddddd" : "#333333"
                        }

                        Text {
                            Layout.fillWidth: true
                            text: (backend && backend.localsendStagedSummary) ? backend.localsendStagedSummary : i18n("File selected")
                            font.pixelSize: 11
                            color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                            elide: Text.ElideMiddle
                        }

                        Text {
                            text: i18n("Change…")
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: root.accentColor

                            MouseArea {
                                anchors.fill: parent
                                cursorShape: Qt.PointingHandCursor
                                onClicked: root.browseFilesClicked()
                            }
                        }
                    }
                }

                // Primary Send Button
                Rectangle {
                    visible: Boolean(root.selectedDevice)
                    Layout.fillWidth: true
                    implicitHeight: 36
                    radius: 8
                    color: sendStagedMouse.containsMouse ? Qt.darker(root.accentColor, 1.15) : root.accentColor

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Kirigami.Icon {
                            implicitWidth: 14
                            implicitHeight: 14
                            source: "document-send-symbolic"
                            fallback: Qt.resolvedUrl("../../icons/document-send-symbolic.svg")
                            isMask: true
                            color: root.accentTextColor
                        }

                        Text {
                            text: root.selectedDevice
                                  ? (i18n("Send to ") + (root.selectedDevice.name || root.selectedDevice.alias || root.selectedDevice.ip))
                                  : i18n("Send File")
                            font.pixelSize: 12
                            font.weight: Font.Bold
                            color: root.accentTextColor
                        }
                    }

                    MouseArea {
                        id: sendStagedMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            if (root.selectedDevice) {
                                root.sendToPeerClicked(root.selectedDevice.ip || "", root.selectedDevice.port || 53317, root.selectedDevice.name || "", "")
                            }
                        }
                    }
                }
            }
        }

        // Section Title: Devices to Receive Data
        RowLayout {
            Layout.fillWidth: true
            spacing: 6

            Text {
                text: i18n("Devices to Receive Data")
                font.pixelSize: 12
                font.weight: Font.Bold
                color: root.accentColor
                Layout.fillWidth: true
            }

            Text {
                visible: Boolean(root.devicesModel && root.devicesModel.length > 0)
                text: root.devicesModel.length + " " + i18n("online")
                font.pixelSize: 11
                color: root.isDarkTheme ? "#9aa0a6" : "#606770"
            }
        }

        // Discovered Nearby Peers List
        ListView {
            id: listView
            Layout.fillWidth: true
            Layout.fillHeight: true
            clip: true
            spacing: 8
            visible: Boolean(root.devicesModel && root.devicesModel.length > 0)
            model: root.devicesModel

            delegate: Rectangle {
                id: deviceCard
                width: listView.width
                implicitHeight: 58
                radius: 12
                readonly property bool isSelected: Boolean(root.selectedDevice && root.selectedDevice.ip === modelData.ip)
                color: isSelected
                       ? (root.isDarkTheme ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.22) : Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.12))
                       : (deviceCardMouse.containsMouse ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(0, 0, 0, 0.07)) : (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.03)))
                border.color: isSelected ? root.accentColor : (root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.08) : Qt.rgba(0, 0, 0, 0.08))
                border.width: 1

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: 12
                    anchors.rightMargin: 12
                    spacing: 10

                    Kirigami.Icon {
                        implicitWidth: 22
                        implicitHeight: 22
                        source: {
                            var t = (modelData.type || modelData.deviceType || "").toLowerCase()
                            if (t === "tablet") return "tablet-symbolic"
                            if (t === "laptop" || t === "desktop" || t === "computer") return "computer-symbolic"
                            return "phone-symbolic"
                        }
                        fallback: Qt.resolvedUrl("../../icons/phone-symbolic.svg")
                        isMask: true
                        color: isSelected ? root.accentColor : (root.isDarkTheme ? "#ffffff" : "#1a1a1a")
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 1

                        Text {
                            text: modelData.name || modelData.alias || modelData.ip || i18n("Nearby Device")
                            font.pixelSize: 13
                            font.weight: Font.DemiBold
                            color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }

                        Text {
                            text: (modelData.ip ? modelData.ip : "") + (modelData.deviceModel ? (" • " + modelData.deviceModel) : "")
                            font.pixelSize: 11
                            color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                            elide: Text.ElideRight
                            Layout.fillWidth: true
                        }
                    }

                    // Action Button: Select / Send
                    Rectangle {
                        implicitWidth: (backend && backend.localsendStagedFiles && backend.localsendStagedFiles.length > 0) ? 80 : 88
                        implicitHeight: 28
                        radius: 14
                        color: sendPeerMouse.containsMouse ? Qt.darker(root.accentColor, 1.15) : root.accentColor

                        RowLayout {
                            anchors.centerIn: parent
                            spacing: 4

                            Kirigami.Icon {
                                implicitWidth: 12
                                implicitHeight: 12
                                source: "document-send-symbolic"
                                fallback: Qt.resolvedUrl("../../icons/document-send-symbolic.svg")
                                isMask: true
                                color: root.accentTextColor
                            }

                            Text {
                                text: (backend && backend.localsendStagedFiles && backend.localsendStagedFiles.length > 0)
                                      ? (isSelected ? i18n("Send") : i18n("Send Here"))
                                      : i18n("Send File")
                                font.pixelSize: 11
                                font.weight: Font.DemiBold
                                color: root.accentTextColor
                            }
                        }

                        MouseArea {
                            id: sendPeerMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.selectedDevice = modelData
                                if (backend && backend.localsendStagedFiles && backend.localsendStagedFiles.length > 0) {
                                    root.sendToPeerClicked(modelData.ip || "", modelData.port || 53317, modelData.name || "", "")
                                } else if (backend) {
                                    backend.sendDirectToPeer(modelData.ip || "", modelData.port || 53317, modelData.name || "")
                                }
                            }
                        }
                    }
                }

                MouseArea {
                    id: deviceCardMouse
                    anchors.fill: parent
                    anchors.rightMargin: 96
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.selectedDevice = modelData
                        if (backend && backend.localsendStagedFiles && backend.localsendStagedFiles.length > 0) {
                            root.sendToPeerClicked(modelData.ip || "", modelData.port || 53317, modelData.name || "", "")
                        } else if (backend) {
                            backend.sendDirectToPeer(modelData.ip || "", modelData.port || 53317, modelData.name || "")
                        }
                    }
                }
            }
        }

        // Clean Empty State when no peers are discovered
        Item {
            Layout.fillWidth: true
            Layout.fillHeight: true
            visible: (!root.devicesModel || root.devicesModel.length === 0)

            ColumnLayout {
                anchors.centerIn: parent
                width: parent.width
                spacing: 10

                Kirigami.Icon {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 44
                    implicitHeight: 44
                    source: "org.localsend.localsend_app"
                    fallback: Qt.resolvedUrl("../../icons/document-send-symbolic.svg")
                    opacity: 0.65
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    text: i18n("No Nearby Devices Discovered")
                    font.pixelSize: 13
                    font.weight: Font.Bold
                    color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                }

                Text {
                    Layout.alignment: Qt.AlignHCenter
                    Layout.maximumWidth: parent.width - 40
                    horizontalAlignment: Text.AlignHCenter
                    wrapMode: Text.WordWrap
                    text: i18n("Make sure the target phone or computer is on this Wi-Fi network and has LocalSend open or listening.")
                    font.pixelSize: 11
                    color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                }

                // Quick Send by Direct IP button for routers that block UDP multicast
                Rectangle {
                    Layout.alignment: Qt.AlignHCenter
                    implicitWidth: 160
                    implicitHeight: 30
                    radius: 15
                    color: manualIpMouse.containsMouse ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0, 0, 0, 0.1)) : (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05))
                    border.color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.1) : Qt.rgba(0, 0, 0, 0.1)

                    RowLayout {
                        anchors.centerIn: parent
                        spacing: 6

                        Kirigami.Icon {
                            implicitWidth: 14
                            implicitHeight: 14
                            source: "network-wireless-symbolic"
                            isMask: true
                            color: root.accentColor
                        }

                        Text {
                            text: i18n("Send to IP Address…")
                            font.pixelSize: 11
                            color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                        }
                    }

                    MouseArea {
                        id: manualIpMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            manualIpDialog.visible = !manualIpDialog.visible
                        }
                    }
                }

            }
        }

        // Inline Manual IP Input Box (Available whether peers exist or not)
        Rectangle {
            id: manualIpDialog
            visible: false
            Layout.fillWidth: true
            implicitHeight: 40
            radius: 10
            color: root.isDarkTheme ? Qt.rgba(0, 0, 0, 0.3) : Qt.rgba(255, 255, 255, 0.85)
            border.color: root.accentColor
            border.width: 1

            RowLayout {
                anchors.fill: parent
                anchors.leftMargin: 10
                anchors.rightMargin: 6
                spacing: 6

                TextInput {
                    id: manualIpInput
                    Layout.fillWidth: true
                    font.pixelSize: 12
                    color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                    text: "192.168.1."
                    clip: true
                }

                Rectangle {
                    implicitWidth: 64
                    implicitHeight: 26
                    radius: 13
                    color: root.accentColor

                    Text {
                        anchors.centerIn: parent
                        text: i18n("Browse")
                        font.pixelSize: 11
                        font.weight: Font.DemiBold
                        color: root.accentTextColor
                    }

                    MouseArea {
                        anchors.fill: parent
                        cursorShape: Qt.PointingHandCursor
                        onClicked: {
                            var ip = manualIpInput.text.trim()
                            if (ip) {
                                root.selectedDevice = { ip: ip, port: 53317, name: ip }
                                if (backend) {
                                    backend.sendDirectToPeer(ip, 53317, ip)
                                }
                            }
                        }
                    }
                }
            }
        }

        // Bottom Footer Buttons: Add/Configure IP & Open LocalSend Window
        RowLayout {
            Layout.fillWidth: true
            spacing: 8

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                radius: 12
                color: cfgDeviceMouse.containsMouse ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)) : (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.04))
                border.color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.06) : Qt.rgba(0, 0, 0, 0.06)
                border.width: 1

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    Kirigami.Icon {
                        implicitWidth: 14
                        implicitHeight: 14
                        source: "list-add-symbolic"
                        isMask: true
                        color: root.accentColor
                    }

                    Text {
                        text: i18n("Configure Device")
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                    }
                }

                MouseArea {
                    id: cfgDeviceMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: manualIpDialog.visible = !manualIpDialog.visible
                }
            }

            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 38
                radius: 12
                color: bottomBtnMouse.containsMouse ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)) : (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.04))
                border.color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.06) : Qt.rgba(0, 0, 0, 0.06)
                border.width: 1

                RowLayout {
                    anchors.centerIn: parent
                    spacing: 6

                    Kirigami.Icon {
                        implicitWidth: 14
                        implicitHeight: 14
                        source: "org.localsend.localsend_app"
                        fallback: Qt.resolvedUrl("../../icons/document-send-symbolic.svg")
                    }

                    Text {
                        text: i18n("Open App")
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                    }
                }

                MouseArea {
                    id: bottomBtnMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: root.openLocalSendClicked()
                }
            }
        }
    }
}

