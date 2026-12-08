import QtQuick
import QtQuick.Controls
import QtQuick.Layouts
import org.kde.kirigami as Kirigami
import org.kde.kcmutils as KCM

KCM.SimpleKCM {
    id: root

    property alias cfg_toggleRowsPerPage: rowsSpinBox.value
    property string cfg_panelBackgroundMode: "follow_panel"
    property real cfg_customOpacity: 0.75
    property alias cfg_panelBlurEnabled: blurCheck.checked
    property string cfg_accentColorScheme: "system"

    ColumnLayout {
        spacing: Kirigami.Units.largeSpacing

        // Section 1: Page Layout & Pagination
        Kirigami.Separator {
            Kirigami.FormData.label: i18n("Page Layout & Pagination")
            Kirigami.FormData.isSection: true
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            Label {
                text: i18n("Toggle Rows per Page:")
                font.bold: true
            }

            SpinBox {
                id: rowsSpinBox
                from: 3
                to: 8
                value: 4
                editable: false
            }

            Label {
                text: i18n("(up to %1 full or %2 half toggles per page)", rowsSpinBox.value * 2, rowsSpinBox.value * 4)
                color: Kirigami.Theme.disabledTextColor
            }

            Item { Layout.fillWidth: true }
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            type: Kirigami.MessageType.Information
            text: i18n("Toggle size (Full Capsule / Half Cylinder) and toggle positions are configured directly in the Quick Settings panel using the Edit button next to the battery.")
            visible: true
        }

        // Section 2: Panel Background & Blur
        Kirigami.Separator {
            Kirigami.FormData.label: i18n("Panel Background, Transparency & Blur")
            Kirigami.FormData.isSection: true
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            Label {
                text: i18n("Background Appearance:")
                font.bold: true
            }

            ComboBox {
                id: bgModeCombo
                textRole: "text"
                valueRole: "value"
                model: [
                    { text: i18n("Follow Attached Panel (Automatic)"), value: "follow_panel" },
                    { text: i18n("Frosted Glass Translucent"), value: "translucent" },
                    { text: i18n("Solid Opaque"), value: "opaque" }
                ]
                currentIndex: {
                    for (var i = 0; i < model.length; i++) {
                        if (model[i].value === root.cfg_panelBackgroundMode) return i
                    }
                    return 0
                }
                onActivated: {
                    root.cfg_panelBackgroundMode = currentValue
                }
            }

            Item { Layout.fillWidth: true }
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing
            visible: root.cfg_panelBackgroundMode === "translucent"

            Label {
                text: i18n("Custom Opacity:")
                font.bold: true
            }

            Slider {
                id: opacitySlider
                from: 0.20
                to: 1.00
                stepSize: 0.05
                value: root.cfg_customOpacity
                onMoved: {
                    root.cfg_customOpacity = Math.round(value * 100) / 100
                }
            }

            Label {
                text: Math.round(opacitySlider.value * 100) + "%"
                color: Kirigami.Theme.disabledTextColor
            }

            Item { Layout.fillWidth: true }
        }

        CheckBox {
            id: blurCheck
            text: i18n("Enable blur behind card (restricted to curved card region via KWin)")
            checked: true
        }

        Kirigami.InlineMessage {
            Layout.fillWidth: true
            type: Kirigami.MessageType.Information
            text: i18n("In 'Follow Attached Panel' mode, Quick Settings automatically adopts the attached panel's background color, opacity (including custom panel colorizer presets), and blur behind window.")
            visible: true
        }

        // Section 3: Accent Color Scheme
        Kirigami.Separator {
            Kirigami.FormData.label: i18n("Color Scheme & Accent")
            Kirigami.FormData.isSection: true
        }

        RowLayout {
            Layout.fillWidth: true
            spacing: Kirigami.Units.largeSpacing

            Label {
                text: i18n("Accent Color:")
                font.bold: true
            }

            ComboBox {
                id: accentSchemeCombo
                textRole: "text"
                valueRole: "value"
                model: [
                    { text: i18n("Follow System Accent (Default)"), value: "system" },
                    { text: i18n("GNOME Blue"), value: "blue" },
                    { text: i18n("Teal"), value: "teal" },
                    { text: i18n("Emerald Green"), value: "green" },
                    { text: i18n("Purple"), value: "purple" },
                    { text: i18n("Orange"), value: "orange" },
                    { text: i18n("Crimson Red"), value: "red" },
                    { text: i18n("Pink"), value: "pink" }
                ]
                currentIndex: {
                    for (var i = 0; i < model.length; i++) {
                        if (model[i].value === root.cfg_accentColorScheme) return i
                    }
                    return 0
                }
                onActivated: {
                    root.cfg_accentColorScheme = currentValue
                }
            }

            Item { Layout.fillWidth: true }
        }
    }
}
