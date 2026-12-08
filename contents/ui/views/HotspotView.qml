import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import org.kde.kirigami as Kirigami

/**
 * HotspotView.qml - GNOME-style Mobile Hotspot Sub-View (Plasma 6)
 * Displays Hotspot active status, SSID, password, bidirectional editing,
 * and seamless synchronization with KDE Global Settings (~/.config/plasma-nm).
 */
Rectangle {
    id: root

    property bool isDarkTheme: true
    property bool hotspotEnabled: false
    property string hotspotSsid: ""
    property string hotspotPassword: ""
    property var hotspotClients: []
    property bool showPassword: false

    property color accentColor: (Kirigami.Theme.highlightColor !== undefined && Kirigami.Theme.highlightColor.a > 0) ? Kirigami.Theme.highlightColor : "#3584e4"
    property color accentTextColor: (Kirigami.Theme.highlightedTextColor !== undefined && Kirigami.Theme.highlightedTextColor.a > 0) ? Kirigami.Theme.highlightedTextColor : "#ffffff"

    signal backClicked()
    signal toggleHotspot()
    signal refreshClicked()
    signal openSettingsClicked()

    color: "transparent"

    ColumnLayout {
        anchors.fill: parent
        anchors.margins: 14
        spacing: 10

        // ============================================================
        // Header: Back button & Master Hotspot Switch
        // ============================================================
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
                text: "Wi-Fi Hotspot"
                font.pixelSize: 15
                font.weight: Font.Bold
                color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                Layout.fillWidth: true
            }

            // Master Hotspot Switch (On = Active, Off = Disabled)
            Switch {
                checked: root.hotspotEnabled
                onToggled: root.toggleHotspot()
            }
        }

        // Divider
        Rectangle {
            Layout.fillWidth: true
            Layout.preferredHeight: 1
            color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.08) : Qt.rgba(0, 0, 0, 0.08)
        }

        // Subtitle explanation
        Text {
            Layout.fillWidth: true
            text: {
                if (root.hotspotEnabled) {
                    return "Broadcasting Wi-Fi network. Other devices can connect using the credentials below:"
                }
                return "Share your internet connection with other devices over Wi-Fi. Simultaneous Wi-Fi client and Hotspot are supported on multi-interface and concurrency-capable hardware."
            }
            font.pixelSize: 11
            color: root.isDarkTheme ? "#9aa0a6" : "#606770"
            wrapMode: Text.WordWrap
        }

        // ============================================================
        // Hotspot Info, Connected Devices & Settings Redirect
        // ============================================================
        ColumnLayout {
            Layout.fillWidth: true
            spacing: 8

            // 1. Network Name (SSID) Card
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 56
                radius: 14
                color: root.hotspotEnabled
                       ? (root.isDarkTheme ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.20) : Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.12))
                       : (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.03))
                border.color: root.hotspotEnabled ? root.accentColor : (root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.08) : Qt.rgba(0, 0, 0, 0.08))
                border.width: 1

                // Left Icon Badge
                Rectangle {
                    id: ssidBadge
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36
                    height: 36
                    radius: 10
                    color: root.hotspotEnabled
                           ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.22)
                           : (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05))

                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 20
                        height: 20
                        source: "network-wireless-hotspot-symbolic"
                        fallback: Qt.resolvedUrl("../../icons/network-wireless-hotspot-symbolic.svg")
                        isMask: true
                        color: root.hotspotEnabled ? root.accentColor : (root.isDarkTheme ? "#f6f8fa" : "#1a1a1a")
                    }
                }

                // Right Status Badge (Active or Inactive)
                Rectangle {
                    id: activeBadge
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: root.hotspotEnabled ? 68 : 72
                    height: 28
                    radius: 14
                    color: root.hotspotEnabled ? (root.isDarkTheme ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.20) : Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.14))
                                               : (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05))
                    border.color: root.hotspotEnabled ? root.accentColor : (root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.12) : Qt.rgba(0, 0, 0, 0.12))
                    border.width: 1

                    Row {
                        anchors.centerIn: parent
                        spacing: 4

                        Rectangle {
                            anchors.verticalCenter: parent.verticalCenter
                            width: 6
                            height: 6
                            radius: 3
                            color: root.hotspotEnabled ? root.accentColor : (root.isDarkTheme ? "#888888" : "#999999")
                        }

                        Text {
                            anchors.verticalCenter: parent.verticalCenter
                            text: root.hotspotEnabled ? "Active" : "Inactive"
                            font.pixelSize: 11
                            font.weight: Font.DemiBold
                            color: root.hotspotEnabled ? (root.isDarkTheme ? "#ffffff" : root.accentColor) : (root.isDarkTheme ? "#9aa0a6" : "#606770")
                        }
                    }
                }

                // Middle Text: Network Name
                Column {
                    anchors.left: ssidBadge.right
                    anchors.leftMargin: 12
                    anchors.right: activeBadge.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        width: parent.width
                        text: "Network Name (SSID)"
                        font.pixelSize: 10
                        color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: root.hotspotSsid || "Hotspot"
                        font.pixelSize: 14
                        font.weight: Font.Bold
                        color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                        elide: Text.ElideRight
                    }
                }
            }

            // 2. Wi-Fi Password Card
            Rectangle {
                Layout.fillWidth: true
                Layout.preferredHeight: 56
                radius: 14
                color: root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.06) : Qt.rgba(0, 0, 0, 0.03)
                border.color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.08) : Qt.rgba(0, 0, 0, 0.08)
                border.width: 1

                // Left Icon Badge
                Rectangle {
                    id: passBadge
                    anchors.left: parent.left
                    anchors.leftMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 36
                    height: 36
                    radius: 10
                    color: root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05)

                    Kirigami.Icon {
                        anchors.centerIn: parent
                        width: 20
                        height: 20
                        source: "system-lock-screen-symbolic"
                        fallback: Qt.resolvedUrl("../../icons/system-lock-screen-symbolic.svg")
                        isMask: true
                        color: root.isDarkTheme ? "#f6f8fa" : "#1a1a1a"
                    }
                }

                // Right Show/Hide Action Button
                Rectangle {
                    id: showPassBtn
                    anchors.right: parent.right
                    anchors.rightMargin: 12
                    anchors.verticalCenter: parent.verticalCenter
                    width: 64
                    height: 28
                    radius: 14
                    color: passMouse.containsMouse ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0, 0, 0, 0.10))
                                                   : (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05))
                    border.color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.12) : Qt.rgba(0, 0, 0, 0.12)
                    border.width: 1

                    Text {
                        anchors.centerIn: parent
                        text: root.showPassword ? "Hide" : "Show"
                        font.pixelSize: 11
                        font.weight: Font.Medium
                        color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                    }

                    MouseArea {
                        id: passMouse
                        anchors.fill: parent
                        hoverEnabled: true
                        cursorShape: Qt.PointingHandCursor
                        onClicked: root.showPassword = !root.showPassword
                    }
                }

                // Middle Text: Password
                Column {
                    anchors.left: passBadge.right
                    anchors.leftMargin: 12
                    anchors.right: showPassBtn.left
                    anchors.rightMargin: 10
                    anchors.verticalCenter: parent.verticalCenter
                    spacing: 2

                    Text {
                        width: parent.width
                        text: "Wi-Fi Password"
                        font.pixelSize: 10
                        color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                        elide: Text.ElideRight
                    }

                    Text {
                        width: parent.width
                        text: {
                            if (!root.hotspotPassword) return "None (Open Network)"
                            return root.showPassword ? root.hotspotPassword : "••••••••••••"
                        }
                        font.pixelSize: 14
                        font.weight: Font.Bold
                        font.family: root.showPassword ? "monospace" : "default"
                        color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                        elide: Text.ElideRight
                    }
                }
            }

            // 3. Connected Devices Section
            Rectangle {
                Layout.fillWidth: true
                visible: root.hotspotEnabled
                radius: 14
                color: root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.025)
                border.color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.08) : Qt.rgba(0, 0, 0, 0.08)
                border.width: 1
                implicitHeight: clientsCol.implicitHeight + 18

                ColumnLayout {
                    id: clientsCol
                    anchors.fill: parent
                    anchors.margins: 9
                    spacing: 6

                    RowLayout {
                        Layout.fillWidth: true
                        spacing: 6

                        Text {
                            text: i18n("Connected Devices")
                            font.pixelSize: 11
                            font.weight: Font.Bold
                            color: root.accentColor
                            Layout.fillWidth: true
                        }

                        Text {
                            text: (root.hotspotClients ? root.hotspotClients.length : 0) + " " + i18n("connected")
                            font.pixelSize: 10
                            color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                        }
                    }

                    Text {
                        visible: !root.hotspotClients || root.hotspotClients.length === 0
                        Layout.fillWidth: true
                        text: i18n("No devices connected to your hotspot yet.")
                        font.pixelSize: 11
                        color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                    }

                    Repeater {
                        model: root.hotspotClients || []

                        Rectangle {
                            Layout.fillWidth: true
                            implicitHeight: 40
                            radius: 10
                            color: root.isDarkTheme ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.14) : Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.08)
                            border.color: root.accentColor
                            border.width: 1

                            RowLayout {
                                anchors.fill: parent
                                anchors.leftMargin: 10
                                anchors.rightMargin: 10
                                spacing: 8

                                Kirigami.Icon {
                                    width: 16
                                    height: 16
                                    source: "network-wired-symbolic"
                                    fallback: Qt.resolvedUrl("../../icons/phone-symbolic.svg")
                                    isMask: true
                                    color: root.accentColor
                                }

                                ColumnLayout {
                                    Layout.fillWidth: true
                                    spacing: 1

                                    Text {
                                        Layout.fillWidth: true
                                        text: modelData.name || modelData.ip || modelData.mac || i18n("Device")
                                        font.pixelSize: 12
                                        font.weight: Font.DemiBold
                                        color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                                        elide: Text.ElideRight
                                    }

                                    Text {
                                        Layout.fillWidth: true
                                        text: (modelData.ip ? (modelData.ip + " • ") : "") + (modelData.mac || "")
                                        font.pixelSize: 10
                                        color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                                        elide: Text.ElideRight
                                    }
                                }
                            }
                        }
                    }
                }
            }

            // 4. Single Action Button: Redirects to System Hotspot Configuration
            Button {
                Layout.fillWidth: true
                text: "Configure Hotspot..."
                icon.name: "settings-configure-symbolic"
                onClicked: root.openSettingsClicked()
            }
        }

        Item {
            Layout.fillHeight: true
        }
    }

    Component.onCompleted: root.refreshClicked()
}
