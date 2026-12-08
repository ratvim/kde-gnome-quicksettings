import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import org.kde.kirigami as Kirigami

/**
 * PillToggle.qml - GNOME Quick Settings Toggle Button
 * Supports two capsule sizes per toggle:
 *   - "pill":   Full-size capsule (2 grid units, icon badge + title + subtitle + chevron)
 *   - "circle": Half-size cylinder/pill (1 grid unit, centered icon + menu dot)
 * Also supports inline Edit Mode for dragging to reorder and toggling size individually.
 */
Rectangle {
    id: root

    // Core Properties
    property string tileKey: ""
    property string title: "Toggle"
    property string subtitle: "Off"
    property string iconName: "dialog-information"
    property string iconFallback: ""
    property bool checked: false
    property bool hasMenu: false
    property bool isDarkTheme: true
    property color activeColor: (Kirigami.Theme.highlightColor !== undefined && Kirigami.Theme.highlightColor.a > 0) ? Kirigami.Theme.highlightColor : "#3584e4"
    property color activeTextColor: (Kirigami.Theme.highlightedTextColor !== undefined && Kirigami.Theme.highlightedTextColor.a > 0) ? Kirigami.Theme.highlightedTextColor : "#ffffff"
    property color inactiveColor: isDarkTheme ? Qt.rgba(1, 1, 1, 0.09) : Qt.rgba(0, 0, 0, 0.06)
    property color inactiveTextColor: isDarkTheme ? "#f6f8fa" : "#1a1a1a"
    property color inactiveSubtextColor: isDarkTheme ? "#9aa0a6" : "#606770"
    property color inactiveIconBg: isDarkTheme ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)
    property color activeIconBg: Qt.rgba(1, 1, 1, 0.22)
    property color inactiveIconColor: isDarkTheme ? Qt.rgba(255, 255, 255, 0.65) : Qt.rgba(0, 0, 0, 0.45)
    property real pillRadius: height / 2
    property int iconSize: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.tileIconSize !== undefined) ? plasmoid.configuration.tileIconSize : 20

    // Two shapes only: "pill" (full size) or "circle" (half-size cylinder)
    property string toggleShape: "pill"
    readonly property bool isCompactShape: toggleShape === "circle"

    // Edit Mode state
    property bool editMode: false
    property bool isDragging: false
    property bool animatePosition: false

    // Uniform icon sizing across both full and half cylinder shapes
    readonly property int effectiveIconSize: Math.max(18, Math.min(26, root.iconSize))

    // Symbolic icons are tinted via isMask; full-color/KDE Connect icons keep native theme palette
    readonly property bool allowIconMask: root.iconName.indexOf("localsend") === -1 && root.iconName.indexOf("kdeconnect") === -1

    signal toggled(bool newState)
    signal menuClicked()
    signal shapeToggleRequested(string key)
    signal tileDragStarted(string key, real px, real py)
    signal tileDragMoved(string key, real px, real py)
    signal tileDragEnded(string key, real px, real py)

    readonly property int capsuleHeight: Math.max(56, root.iconSize + 36)
    implicitWidth: 180
    implicitHeight: capsuleHeight
    height: implicitHeight

    radius: root.height / 2

    readonly property color effectiveBgColor: checked ? activeColor : ((mouseArea.containsMouse && !root.editMode) ? (isDarkTheme ? Qt.rgba(1, 1, 1, 0.14) : Qt.rgba(0, 0, 0, 0.09)) : inactiveColor)
    readonly property color effectiveBorderColor: {
        if (root.isDragging) return root.activeColor
        if (root.editMode) return isDarkTheme ? Qt.rgba(255, 255, 255, 0.30) : Qt.rgba(0, 0, 0, 0.25)
        return checked ? Qt.rgba(1, 1, 1, 0.15) : (isDarkTheme ? Qt.rgba(255, 255, 255, 0.06) : Qt.rgba(0, 0, 0, 0.08))
    }

    color: root.effectiveBgColor
    border.color: root.effectiveBorderColor
    border.width: root.isDragging ? 2 : 1

    scale: root.isDragging ? 1.04 : ((mouseArea.pressed && !root.editMode) ? 0.97 : (mouseArea.containsMouse ? 1.01 : 1.0))
    opacity: root.isDragging ? 0.92 : 1.0

    Behavior on x {
        enabled: root.animatePosition && !root.isDragging
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }
    Behavior on y {
        enabled: root.animatePosition && !root.isDragging
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }
    Behavior on width {
        enabled: root.animatePosition && !root.isDragging
        NumberAnimation { duration: 180; easing.type: Easing.OutCubic }
    }
    Behavior on color {
        ColorAnimation { duration: 180; easing.type: Easing.OutCubic }
    }
    Behavior on scale {
        NumberAnimation { duration: 120; easing.type: Easing.OutQuad }
    }

    // Unified Toggle Layout (Full-Size Pill shows text; Half-Size Cylinder hides text)
    RowLayout {
        anchors.fill: parent
        anchors.leftMargin: (root.isCompactShape && (!root.hasMenu || root.editMode)) ? (root.editMode ? 8 : 0) : 10
        anchors.rightMargin: root.editMode ? 34 : (root.hasMenu ? (root.isCompactShape ? 4 : 4) : (root.isCompactShape ? 0 : 14))
        spacing: root.isCompactShape ? 4 : 10

        Item {
            Layout.fillWidth: true
            visible: root.isCompactShape && !root.hasMenu && !root.editMode
        }

        Rectangle {
            id: iconBadge
            readonly property int badgeDim: Math.min(root.height - 14, Math.max(36, root.effectiveIconSize + 16))
            Layout.preferredWidth: badgeDim
            Layout.preferredHeight: badgeDim
            Layout.alignment: Qt.AlignVCenter
            radius: badgeDim / 2
            color: root.checked ? root.activeIconBg : root.inactiveIconBg

            Behavior on color {
                ColorAnimation { duration: 180 }
            }

            Kirigami.Icon {
                id: kirigamiIcon
                readonly property color targetColor: root.checked ? root.activeTextColor : root.inactiveIconColor
                anchors.centerIn: parent
                width: root.effectiveIconSize
                height: root.effectiveIconSize
                implicitWidth: width
                implicitHeight: height
                source: root.iconName
                fallback: root.iconFallback
                color: root.allowIconMask ? targetColor : "transparent"
                isMask: root.allowIconMask
                Kirigami.Theme.inherit: root.allowIconMask
                Kirigami.Theme.colorSet: Kirigami.Theme.Window
                Kirigami.Theme.textColor: targetColor
            }
        }

        Item {
            Layout.fillWidth: true
            visible: root.isCompactShape
        }

        ColumnLayout {
            visible: !root.isCompactShape
            Layout.fillWidth: true
            Layout.alignment: Qt.AlignVCenter
            spacing: 2

            Text {
                Layout.fillWidth: true
                text: root.title
                font.pixelSize: 13
                font.weight: Font.DemiBold
                color: root.checked ? root.activeTextColor : root.inactiveTextColor
                elide: Text.ElideRight
            }

            Text {
                Layout.fillWidth: true
                text: root.subtitle
                font.pixelSize: 11
                color: root.checked ? root.activeTextColor : root.inactiveSubtextColor
                opacity: root.checked ? 0.85 : 1.0
                elide: Text.ElideRight
            }
        }

        Item {
            id: chevronContainer
            visible: root.hasMenu && !root.editMode
            Layout.preferredWidth: root.isCompactShape ? 26 : 32
            Layout.preferredHeight: parent.height - 12
            Layout.alignment: Qt.AlignVCenter

            Rectangle {
                width: 1
                height: 20
                anchors.left: parent.left
                anchors.verticalCenter: parent.verticalCenter
                color: root.checked ? Qt.rgba(1, 1, 1, 0.25) : (root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.12) : Qt.rgba(0, 0, 0, 0.1))
            }

            Rectangle {
                id: chevronBg
                anchors.fill: parent
                anchors.leftMargin: 2
                radius: height / 2
                color: chevronMouse.containsMouse ? (root.checked ? Qt.rgba(1, 1, 1, 0.2) : Qt.rgba(1, 1, 1, 0.1)) : "transparent"

                Kirigami.Icon {
                    anchors.centerIn: parent
                    width: 14
                    height: 14
                    source: "go-next-symbolic"
                    isMask: true
                    color: root.checked ? root.activeTextColor : root.inactiveSubtextColor
                }

                MouseArea {
                    id: chevronMouse
                    anchors.fill: parent
                    enabled: root.hasMenu && !root.editMode
                    hoverEnabled: enabled
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        root.menuClicked()
                    }
                }
            }
        }
    }

    ToolTip {
        visible: !root.isDragging && root.isCompactShape && mouseArea.containsMouse && !editShapeMouse.containsMouse && !chevronMouse.containsMouse
        delay: 350
        text: root.title + ((root.subtitle && root.subtitle !== "") ? (" • " + root.subtitle) : "")
    }

    // Per-Toggle Size Switch Button (Visible only in Edit Mode)
    Rectangle {
        id: editShapeBtn
        visible: root.editMode
        z: 20
        anchors.verticalCenter: parent.verticalCenter
        anchors.right: parent.right
        anchors.rightMargin: root.isCompactShape ? 8 : 10
        width: 24
        height: 24
        radius: 12
        color: {
            if (editShapeMouse.containsMouse) {
                return root.checked ? Qt.rgba(1, 1, 1, 0.36) : (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.24) : Qt.rgba(0, 0, 0, 0.18))
            }
            return root.checked ? Qt.rgba(1, 1, 1, 0.22) : (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.13) : Qt.rgba(0, 0, 0, 0.09))
        }
        border.width: 1
        border.color: root.checked ? Qt.rgba(1, 1, 1, 0.35) : (root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.22) : Qt.rgba(0, 0, 0, 0.15))

        Kirigami.Icon {
            anchors.centerIn: parent
            width: 13
            height: 13
            source: root.isCompactShape ? "view-fullscreen-symbolic" : "view-restore-symbolic"
            isMask: true
            color: root.checked ? root.activeTextColor : root.inactiveTextColor
        }

        MouseArea {
            id: editShapeMouse
            anchors.fill: parent
            hoverEnabled: true
            cursorShape: Qt.PointingHandCursor
            onClicked: {
                root.shapeToggleRequested(root.tileKey)
            }
        }

        ToolTip.visible: editShapeMouse.containsMouse
        ToolTip.delay: 250
        ToolTip.text: root.isCompactShape ? i18n("Switch to Full Size") : i18n("Switch to Half Size")
    }

    // Main interaction / Edit Mode drag handler
    MouseArea {
        id: mouseArea
        anchors.fill: parent
        anchors.rightMargin: root.editMode ? 34 : (root.hasMenu ? (chevronContainer.width + 6) : 0)
        hoverEnabled: true
        preventStealing: root.editMode
        cursorShape: root.editMode ? (root.isDragging ? Qt.ClosedHandCursor : Qt.OpenHandCursor) : Qt.PointingHandCursor
        acceptedButtons: root.editMode ? Qt.LeftButton : (Qt.LeftButton | Qt.RightButton)

        property real pressStartX: 0
        property real pressStartY: 0
        property bool dragActivated: false

        onPressed: function(mouse) {
            if (!root.editMode) return
            var pt = mapToItem(null, mouse.x, mouse.y)
            pressStartX = pt.x
            pressStartY = pt.y
            dragActivated = false
        }

        onPositionChanged: function(mouse) {
            if (!root.editMode || !pressed) return
            var pt = mapToItem(null, mouse.x, mouse.y)
            var dx = pt.x - pressStartX
            var dy = pt.y - pressStartY
            if (!dragActivated) {
                if (Math.abs(dx) > 6 || Math.abs(dy) > 6) {
                    dragActivated = true
                    root.isDragging = true
                    root.tileDragStarted(root.tileKey, pt.x, pt.y)
                }
            } else {
                root.tileDragMoved(root.tileKey, pt.x, pt.y)
            }
        }

        onReleased: function(mouse) {
            if (root.editMode) {
                if (dragActivated) {
                    var pt = mapToItem(null, mouse.x, mouse.y)
                    dragActivated = false
                    root.isDragging = false
                    root.tileDragEnded(root.tileKey, pt.x, pt.y)
                }
                return
            }
        }

        onCanceled: {
            if (dragActivated) {
                dragActivated = false
                root.isDragging = false
                root.tileDragEnded(root.tileKey, -1, -1)
            }
        }

        onClicked: function(mouse) {
            if (root.editMode) return
            if (mouse.button === Qt.RightButton) {
                if (root.hasMenu) {
                    root.menuClicked()
                } else {
                    root.toggled(!root.checked)
                }
                return
            }
            root.toggled(!root.checked)
        }
    }
}
