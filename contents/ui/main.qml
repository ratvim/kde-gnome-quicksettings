import QtQuick
import QtQuick.Layouts
import QtQuick.Controls
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import org.kde.plasma.plasma5support as Plasma5Support
import org.kde.notificationmanager as NotificationManager

/**
 * main.qml - GNOME Quick Settings Control Center for KDE Plasma 6
 * Real system backend integration via Plasma5Support.DataSource and native CLI hooks.
 */
PlasmoidItem {
    id: mainItem

    preferredRepresentation: compactRepresentation

    Layout.fillWidth: false
    Layout.fillHeight: true
    Layout.preferredWidth: compactRepresentationItem ? compactRepresentationItem.implicitWidth : 36
    Layout.minimumWidth: compactRepresentationItem ? compactRepresentationItem.Layout.minimumWidth : 36
    Layout.alignment: Qt.AlignVCenter
    Layout.leftMargin: 2
    Layout.rightMargin: 8

    // Suppress Plasma desktop's default applet tooltip ("GNOME Quick Settings")
    // so it doesn't conflict with our per-indicator capsule hover status tooltips
    toolTipMainText: ""
    toolTipSubText: ""
    toolTipItem: Item {
        visible: false
        width: 0
        height: 0
    }

    compactRepresentation: CompactRepresentation {}

    readonly property int panelLocation: {
        if (mainItem.Plasmoid) {
            if (mainItem.Plasmoid.containment && mainItem.Plasmoid.containment.location !== undefined) {
                return mainItem.Plasmoid.containment.location
            }
            if (mainItem.Plasmoid.location !== undefined) {
                return mainItem.Plasmoid.location
            }
        }
        return PlasmaCore.Types.BottomEdge
    }
    fullRepresentation: FullRepresentation {
        Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
        Plasmoid.userBackgroundHints: PlasmaCore.Types.NoBackground
    }

    // Scoped Kirigami Item bound to Window colorSet to accurately read the global desktop theme (BreezeLight vs BreezeDark)
    // without being overridden by Plasma's panel Complementary colorSet.
    Item {
        id: systemWindowScope
        Kirigami.Theme.colorSet: Kirigami.Theme.Window
        Kirigami.Theme.inherit: false
    }

    // Dynamic Authoritative System Theme Detection
    property bool scriptReportedDark: false
    readonly property bool systemIsDark: {
        var bg = systemWindowScope.Kirigami.Theme.backgroundColor
        var fg = systemWindowScope.Kirigami.Theme.textColor
        if (bg && bg.a > 0 && fg && fg.a > 0 && (bg.r !== 0 || bg.g !== 0 || bg.b !== 0 || fg.r !== 0 || fg.g !== 0 || fg.b !== 0)) {
            var bgLum = bg.r * 0.299 + bg.g * 0.587 + bg.b * 0.114
            var fgLum = fg.r * 0.299 + fg.g * 0.587 + fg.b * 0.114
            return (bgLum < 0.5) || (fgLum > 0.6)
        }
        return scriptReportedDark
    }

    // Dynamic attributes detected from the attached panel
    property bool hasCustomPanelColor: false
    property color detectedPanelColor: Qt.rgba(0, 0, 0, 0)
    property real detectedPanelOpacity: 0.70
    property bool detectedPanelBlur: true
    property color detectedPanelTextColor: Qt.rgba(0, 0, 0, 0)

    function updatePanelDetection() {
        if (compactRepresentationItem && typeof compactRepresentationItem.detectPanelProperties === "function") {
            compactRepresentationItem.detectPanelProperties()
        }
    }

    // Effective background appearance honoring attached panel or user overrides
    readonly property real effectiveBackgroundOpacity: {
        if (panelBackgroundMode === "opaque") return 1.0
        if (panelBackgroundMode === "translucent") return Math.max(0.20, Math.min(1.0, customOpacity))
        // "follow_panel": dynamically follows the attached panel
        return Math.max(0.35, Math.min(1.0, detectedPanelOpacity))
    }

    readonly property color effectivePanelColor: {
        if (panelBackgroundMode === "follow_panel" && hasCustomPanelColor && detectedPanelColor && detectedPanelColor.a > 0) {
            return detectedPanelColor
        }
        return systemIsDark ? Qt.color("#1e1e24") : Qt.color("#f6f8fa")
    }

    readonly property color effectiveCardColor: {
        var c = effectivePanelColor
        return Qt.rgba(c.r, c.g, c.b, effectiveBackgroundOpacity)
    }

    readonly property bool effectiveBlurEnabled: {
        if (!panelBlurEnabled) return false
        if (panelBackgroundMode === "opaque") return false
        if (effectiveBackgroundOpacity >= 0.98) return false
        return true
    }

    readonly property bool effectiveIsDark: {
        var c = effectivePanelColor
        var lum = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
        return lum < 0.55
    }

    property bool manualThemeOverride: false
    property bool manualDark: false
    property bool isDarkTheme: manualThemeOverride ? manualDark : (hasCustomPanelColor ? effectiveIsDark : systemIsDark)

    Connections {
        target: Kirigami.Theme
        function onColorsChanged() {
            mainItem.manualThemeOverride = false
            mainItem.updatePanelDetection()
            if (executable && typeof getScriptPath === "function") {
                executable.exec("bash '" + getScriptPath("devices.sh") + "' status")
            }
            if (mainItem.fullRepresentationItem && typeof mainItem.fullRepresentationItem.removePlasmaBackground === "function") {
                mainItem.fullRepresentationItem.removePlasmaBackground()
                mainItem.fullRepresentationItem.syncWindowGeometry()
                mainItem.fullRepresentationItem.restartBackgroundFixTimers()
            }
        }
    }

    // Configuration Properties (persisted via KConfigXT)
    property bool showVolume: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.showVolume !== undefined) ? plasmoid.configuration.showVolume : true
    property bool showBattery: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.showBattery !== undefined) ? plasmoid.configuration.showBattery : true
    property bool showBatteryPercent: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.showBatteryPercent !== undefined) ? plasmoid.configuration.showBatteryPercent : true
    property bool showVolumePercent: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.showVolumePercent !== undefined) ? plasmoid.configuration.showVolumePercent : false
    property bool showWifi: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.showWifi !== undefined) ? plasmoid.configuration.showWifi : true
    property bool showBluetooth: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.showBluetooth !== undefined) ? plasmoid.configuration.showBluetooth : true
    // Icon Sizing & Background Follow Config
    property int panelIconSize: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.panelIconSize !== undefined) ? plasmoid.configuration.panelIconSize : 15
    property int tileIconSize: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.tileIconSize !== undefined) ? plasmoid.configuration.tileIconSize : 20
    property string panelBackgroundMode: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.panelBackgroundMode !== undefined) ? plasmoid.configuration.panelBackgroundMode : "follow_panel"
    property real customOpacity: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.customOpacity !== undefined) ? plasmoid.configuration.customOpacity : 0.75
    property bool panelBlurEnabled: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.panelBlurEnabled !== undefined) ? plasmoid.configuration.panelBlurEnabled : true
    property string accentColorScheme: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.accentColorScheme !== undefined && plasmoid.configuration.accentColorScheme !== "") ? plasmoid.configuration.accentColorScheme : "system"

    readonly property color effectiveAccentColor: {
        switch (accentColorScheme) {
            case "blue": return Qt.color("#3584e4")
            case "teal": return Qt.color("#0097a7")
            case "green": return Qt.color("#2ec27e")
            case "purple": return Qt.color("#9141ac")
            case "orange": return Qt.color("#e66100")
            case "red": return Qt.color("#e01b24")
            case "pink": return Qt.color("#e91e63")
            default:
                return (Kirigami.Theme.highlightColor !== undefined && Kirigami.Theme.highlightColor.a > 0) ? Kirigami.Theme.highlightColor : Qt.color("#3584e4")
        }
    }

    readonly property color effectiveAccentTextColor: {
        if (accentColorScheme === "system") {
            return (Kirigami.Theme.highlightedTextColor !== undefined && Kirigami.Theme.highlightedTextColor.a > 0) ? Kirigami.Theme.highlightedTextColor : Qt.color("#ffffff")
        }
        return Qt.color("#ffffff")
    }

    // Panel Status Capsule Toggle Icons Visibility (persisted via KConfigXT)
    property bool panelShowWifi: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.panelShowWifi !== undefined) ? plasmoid.configuration.panelShowWifi : ((typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.showWifi !== undefined) ? plasmoid.configuration.showWifi : true)
    property bool panelShowBluetooth: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.panelShowBluetooth !== undefined) ? plasmoid.configuration.panelShowBluetooth : ((typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.showBluetooth !== undefined) ? plasmoid.configuration.showBluetooth : true)
    property bool panelShowNightLight: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.panelShowNightLight !== undefined) ? plasmoid.configuration.panelShowNightLight : true
    property bool panelShowAirplane: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.panelShowAirplane !== undefined) ? plasmoid.configuration.panelShowAirplane : true
    property bool panelShowDnd: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.panelShowDnd !== undefined) ? plasmoid.configuration.panelShowDnd : true
    property bool panelShowHotspot: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.panelShowHotspot !== undefined) ? plasmoid.configuration.panelShowHotspot : true
    property bool panelShowDarkTheme: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.panelShowDarkTheme !== undefined) ? plasmoid.configuration.panelShowDarkTheme : true
    property bool panelShowPowerProfile: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.panelShowPowerProfile !== undefined) ? plasmoid.configuration.panelShowPowerProfile : true
    property bool panelShowLocation: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.panelShowLocation !== undefined) ? plasmoid.configuration.panelShowLocation : true
    property bool panelShowCamera: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.panelShowCamera !== undefined) ? plasmoid.configuration.panelShowCamera : true
    property bool panelShowMic: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.panelShowMic !== undefined) ? plasmoid.configuration.panelShowMic : true
    property bool panelShowKdeConnect: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.panelShowKdeConnect !== undefined) ? plasmoid.configuration.panelShowKdeConnect : true
    property bool panelShowSendLocal: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.panelShowSendLocal !== undefined) ? plasmoid.configuration.panelShowSendLocal : true

    // Quick Settings Tiles Visibility
    property bool tileShowWifi: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.tileShowWifi !== undefined) ? plasmoid.configuration.tileShowWifi : true
    property bool tileShowBluetooth: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.tileShowBluetooth !== undefined) ? plasmoid.configuration.tileShowBluetooth : true
    property bool tileShowNightLight: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.tileShowNightLight !== undefined) ? plasmoid.configuration.tileShowNightLight : true
    property bool tileShowAirplane: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.tileShowAirplane !== undefined) ? plasmoid.configuration.tileShowAirplane : true
    property bool tileShowDnd: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.tileShowDnd !== undefined) ? plasmoid.configuration.tileShowDnd : true
    property bool tileShowHotspot: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.tileShowHotspot !== undefined) ? plasmoid.configuration.tileShowHotspot : true
    property bool tileShowDarkTheme: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.tileShowDarkTheme !== undefined) ? plasmoid.configuration.tileShowDarkTheme : true
    property bool tileShowPowerSaver: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.tileShowPowerSaver !== undefined) ? plasmoid.configuration.tileShowPowerSaver : true
    property bool tileShowLocation: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.tileShowLocation !== undefined) ? plasmoid.configuration.tileShowLocation : true
    property bool tileShowCamera: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.tileShowCamera !== undefined) ? plasmoid.configuration.tileShowCamera : true
    property bool tileShowMic: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.tileShowMic !== undefined) ? plasmoid.configuration.tileShowMic : true
    property bool tileShowKdeConnect: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.tileShowKdeConnect !== undefined) ? plasmoid.configuration.tileShowKdeConnect : true
    property bool tileShowSendLocal: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.tileShowSendLocal !== undefined) ? plasmoid.configuration.tileShowSendLocal : true
    property string connectivityApp: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.connectivityApp !== undefined) ? plasmoid.configuration.connectivityApp : "kdeconnect"
    property string tilesOrder: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.tilesOrder !== undefined && plasmoid.configuration.tilesOrder.length > 0) ? plasmoid.configuration.tilesOrder : "wifi,bluetooth,location,mic,camera,kdeconnect,localsend,dark,night,airplane,dnd,hotspot,power"
    property string toggleShape: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.toggleShape !== undefined && plasmoid.configuration.toggleShape !== "") ? (plasmoid.configuration.toggleShape === "pill" ? "pill" : "circle") : "pill"
    property string tileShapes: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.tileShapes !== undefined && plasmoid.configuration.tileShapes !== "") ? plasmoid.configuration.tileShapes : "{}"
    property int toggleRowsPerPage: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.toggleRowsPerPage !== undefined) ? Math.max(3, Math.min(8, plasmoid.configuration.toggleRowsPerPage)) : 4

    // Keep visibility properties synced when configuration changes
    Connections {
        target: (typeof plasmoid !== "undefined" && plasmoid.configuration) ? plasmoid.configuration : null
        function onTileShowWifiChanged() { mainItem.tileShowWifi = plasmoid.configuration.tileShowWifi }
        function onTileShowBluetoothChanged() { mainItem.tileShowBluetooth = plasmoid.configuration.tileShowBluetooth }
        function onTileShowNightLightChanged() { mainItem.tileShowNightLight = plasmoid.configuration.tileShowNightLight }
        function onTileShowAirplaneChanged() { mainItem.tileShowAirplane = plasmoid.configuration.tileShowAirplane }
        function onTileShowDndChanged() { mainItem.tileShowDnd = plasmoid.configuration.tileShowDnd }
        function onTileShowHotspotChanged() { mainItem.tileShowHotspot = plasmoid.configuration.tileShowHotspot }
        function onTileShowDarkThemeChanged() { mainItem.tileShowDarkTheme = plasmoid.configuration.tileShowDarkTheme }
        function onTileShowPowerSaverChanged() { mainItem.tileShowPowerSaver = plasmoid.configuration.tileShowPowerSaver }
        function onTileShowLocationChanged() { mainItem.tileShowLocation = plasmoid.configuration.tileShowLocation }
        function onTileShowCameraChanged() { mainItem.tileShowCamera = plasmoid.configuration.tileShowCamera }
        function onTileShowMicChanged() { mainItem.tileShowMic = plasmoid.configuration.tileShowMic }
        function onTileShowKdeConnectChanged() { mainItem.tileShowKdeConnect = plasmoid.configuration.tileShowKdeConnect }
        function onTileShowSendLocalChanged() { mainItem.tileShowSendLocal = plasmoid.configuration.tileShowSendLocal }
        function onTilesOrderChanged() { mainItem.tilesOrder = plasmoid.configuration.tilesOrder }
        function onToggleShapeChanged() { mainItem.toggleShape = (plasmoid.configuration.toggleShape === "pill" ? "pill" : "circle") }
        function onTileShapesChanged() { mainItem.tileShapes = (plasmoid.configuration.tileShapes && plasmoid.configuration.tileShapes !== "") ? plasmoid.configuration.tileShapes : "{}" }
        function onToggleRowsPerPageChanged() { mainItem.toggleRowsPerPage = Math.max(3, Math.min(8, plasmoid.configuration.toggleRowsPerPage)) }

        function onPanelShowWifiChanged() { mainItem.panelShowWifi = plasmoid.configuration.panelShowWifi }
        function onPanelShowBluetoothChanged() { mainItem.panelShowBluetooth = plasmoid.configuration.panelShowBluetooth }
        function onPanelShowNightLightChanged() { mainItem.panelShowNightLight = plasmoid.configuration.panelShowNightLight }
        function onPanelShowAirplaneChanged() { mainItem.panelShowAirplane = plasmoid.configuration.panelShowAirplane }
        function onPanelShowDndChanged() { mainItem.panelShowDnd = plasmoid.configuration.panelShowDnd }
        function onPanelShowHotspotChanged() { mainItem.panelShowHotspot = plasmoid.configuration.panelShowHotspot }
        function onPanelShowDarkThemeChanged() { mainItem.panelShowDarkTheme = plasmoid.configuration.panelShowDarkTheme }
        function onPanelShowPowerProfileChanged() { mainItem.panelShowPowerProfile = plasmoid.configuration.panelShowPowerProfile }
        function onPanelShowLocationChanged() { mainItem.panelShowLocation = plasmoid.configuration.panelShowLocation }
        function onPanelShowCameraChanged() { mainItem.panelShowCamera = plasmoid.configuration.panelShowCamera }
        function onPanelShowMicChanged() { mainItem.panelShowMic = plasmoid.configuration.panelShowMic }
        function onPanelShowKdeConnectChanged() { mainItem.panelShowKdeConnect = plasmoid.configuration.panelShowKdeConnect }
        function onPanelShowSendLocalChanged() { mainItem.panelShowSendLocal = plasmoid.configuration.panelShowSendLocal }
        function onConnectivityAppChanged() { mainItem.connectivityApp = plasmoid.configuration.connectivityApp }
        function onPanelBackgroundModeChanged() { mainItem.panelBackgroundMode = plasmoid.configuration.panelBackgroundMode }
        function onCustomOpacityChanged() { mainItem.customOpacity = plasmoid.configuration.customOpacity }
        function onPanelBlurEnabledChanged() { mainItem.panelBlurEnabled = plasmoid.configuration.panelBlurEnabled }
        function onAccentColorSchemeChanged() { mainItem.accentColorScheme = (plasmoid.configuration.accentColorScheme && plasmoid.configuration.accentColorScheme !== "") ? plasmoid.configuration.accentColorScheme : "system" }
        function onDisplayAbmLevelChanged() { if (plasmoid.configuration.displayAbmLevel !== undefined) mainItem.displayAbmLevel = plasmoid.configuration.displayAbmLevel }
        function onDisplayColorProfileChanged() { if (plasmoid.configuration.displayColorProfile !== undefined) mainItem.displayColorProfile = plasmoid.configuration.displayColorProfile }
        function onDisplaySrgbIntensityChanged() { if (plasmoid.configuration.displaySrgbIntensity !== undefined) mainItem.displaySrgbIntensity = plasmoid.configuration.displaySrgbIntensity }
    }

    // Wi-Fi icon — follows the active system icon pack exactly
    readonly property string wifiIconName: {
        if (!mainItem.wifiEnabled || !mainItem.wifiConnected) {
            return "network-wireless-offline-symbolic"
        }
        var s = mainItem.wifiSignal
        if (s >= 75) return "network-wireless-signal-excellent-symbolic"
        if (s >= 50) return "network-wireless-signal-good-symbolic"
        if (s >= 25) return "network-wireless-signal-ok-symbolic"
        if (s >  0)  return "network-wireless-signal-weak-symbolic"
        return "network-wireless-symbolic"
    }

    // Dynamic Volume icon matching KDE Plasma System Tray
    readonly property string volumeIconName: {
        if (mainItem.isMuted || mainItem.volume === 0) {
            return "audio-volume-muted-symbolic"
        }
        if (mainItem.volume > 66) {
            return "audio-volume-high-symbolic"
        }
        if (mainItem.volume > 33) {
            return "audio-volume-medium-symbolic"
        }
        return "audio-volume-low-symbolic"
    }

    // Dynamic Bluetooth icon matching KDE Plasma System Tray
    readonly property string btIconName: {
        if (mainItem.btConnected) {
            return "network-bluetooth-activated-symbolic"
        }
        if (mainItem.btEnabled) {
            return "network-bluetooth-symbolic"
        }
        return "network-bluetooth-inactive-symbolic"
    }

    // Dynamic Battery icon matching KDE Plasma System Tray
    readonly property string batteryIconName: {
        var level = Math.max(0, Math.min(100, Math.round(mainItem.batteryLevel / 10) * 10))
        var levelStr = ("000" + level).slice(-3)
        if (mainItem.batteryCharging) {
            return "battery-" + levelStr + "-charging"
        }
        return "battery-" + levelStr
    }

    // Dynamic Power Profile icon matching KDE Plasma
    readonly property string powerProfileIconName: {
        if (mainItem.powerProfile === "performance") {
            return "battery-profile-performance-symbolic"
        }
        if (mainItem.powerProfile === "power-saver") {
            return "battery-profile-powersave-symbolic"
        }
        return "battery-profile-balanced-symbolic"
    }

    // Device & Privacy States
    property bool locationEnabled: false
    property var locationApps: []
    property bool cameraBlocked: false
    property var cameraApps: []
    property bool micMuted: false
    property var micApps: []
    property bool kdeConnectConnected: false
    property string kdeConnectName: "No Device"
    property string kdeConnectId: ""
    property int kdeConnectBattery: -1
    property var kdeConnectDevices: []

    // Send File & Connectivity tools
    property bool sendfileConnected: false
    property string sendfileDeviceName: ""
    property string sendfileDeviceMac: ""
    property var sendfileDevices: []
    property bool hasKdeConnect: true
    property bool hasSendFile: false
    property var installedConnectivityTools: []

    // Advanced Display Properties
    property int displayAbmLevel: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.displayAbmLevel !== undefined) ? plasmoid.configuration.displayAbmLevel : 1
    property bool displayAbmSupported: true
    property string displayColorProfile: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.displayColorProfile !== undefined) ? plasmoid.configuration.displayColorProfile : "sRGB"
    property int displaySrgbIntensity: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.displaySrgbIntensity !== undefined) ? plasmoid.configuration.displaySrgbIntensity : 100
    property string displayOutputName: "eDP-1"

    // Wi-Fi
    property bool wifiEnabled: false
    property bool wifiConnected: false
    property string wifiSsid: "Checking..."
    property int wifiSignal: 0
    property var wifiNetworks: []

    // Bluetooth
    property bool btEnabled: false
    property bool btConnected: false
    property string btDeviceName: ""
    property string btDeviceMac: ""
    property int btBattery: 0
    property var btDevices: []
    property bool btScanning: false
    property string btPairingMac: ""

    // Display & Sound
    property int volume: 50
    property bool isMuted: false
    property var audioSinks: []
    property var audioSinkInputs: []
    property var audioSources: []
    property string defaultSinkName: ""
    property int brightness: 100

    // Toggles
    property bool nightLightEnabled: false
    property int nightLightTemp: 4500
    property bool airplaneMode: false
    property bool dndEnabled: false
    property string dndMode: "until_off"
    property string lastDndMode: "until_off"
    property string dndUntilText: ""
    property bool hotspotEnabled: false
    property string hotspotSsid: ""
    property string hotspotPassword: ""
    property var hotspotClients: []
    property string powerProfile: "balanced"
    property string lastSelectedPowerProfile: "power-saver"
    property bool powerSaverEnabled: powerProfile !== "balanced"

    // KDE Plasma native Notification Manager integration for real Do Not Disturb
    NotificationManager.Settings {
        id: notifSettings
        onSettingsChanged: {
            mainItem.syncDndState()
        }
    }

    // Battery
    property int batteryLevel: 100
    property bool batteryCharging: false

    // User Profile
    property string userRealName: "User"
    property string userName: "user"
    property string userAvatarPath: ""
    property string userRole: "Administrator"

    // Media
    property string mediaTitle: ""
    property string mediaArtist: ""
    property string mediaAlbumArt: ""
    property bool mediaPlaying: false
    property real mediaProgress: 0.0

    // Screenshot Tool
    property bool hasScreenshotTool: false
    property bool hasSpectacle: false
    property bool hasFlameshot: false
    property bool hasGnomeScreenshot: false
    property bool hasKsnip: false
    property bool hasXfceScreenshooter: false
    property bool hasScrot: false
    property bool hasGrim: false
    property var installedScreenshotTools: [
        { "text": "Auto Detect (Desktop Default)", "value": "auto" }
    ]
    property string screenshotTool: (typeof plasmoid !== "undefined" && plasmoid.configuration && plasmoid.configuration.screenshotTool !== undefined && plasmoid.configuration.screenshotTool !== "") ? plasmoid.configuration.screenshotTool : "auto"

    // LocalSend / Send Local
    property bool localsendInstalled: true
    property bool localsendRunning: false
    property bool localsendIsSending: false
    property string localsendStatusText: "Ready"
    property string localsendLocalIp: ""
    property var localsendDevices: []
    property var localsendStagedFiles: []
    property string localsendStagedSummary: ""
    property var localsendSelectedTarget: null

    // Executable DataEngine to run system scripts natively in Plasma 6
    Plasma5Support.DataSource {
        id: executable
        engine: "executable"
        connectedSources: []

        onNewData: function(source, data) {
            var stdout = data["stdout"] ? data["stdout"].trim() : ""
            disconnectSource(source)

            if (!stdout) return

            try {
                if (source.indexOf("network.sh") !== -1) {
                    if (source.indexOf("list_wifi") !== -1) {
                        var nList = JSON.parse(stdout)
                        if (Array.isArray(nList)) {
                            mainItem.wifiNetworks = nList
                        }
                    } else {
                        var net = JSON.parse(stdout)
                        if (net.wifi_enabled !== undefined) {
                            mainItem.wifiEnabled = !!net.wifi_enabled
                            mainItem.wifiConnected = !!net.connected
                            mainItem.wifiSsid = net.ssid || (net.connected ? "Connected" : "Disconnected")
                            mainItem.wifiSignal = parseInt(net.signal) || 0
                        }
                        if (net.hotspot) {
                            mainItem.hotspotEnabled = !!net.hotspot.hotspot_enabled
                            if (net.hotspot.ssid) mainItem.hotspotSsid = net.hotspot.ssid
                            if (net.hotspot.password) mainItem.hotspotPassword = net.hotspot.password
                            mainItem.hotspotClients = Array.isArray(net.hotspot.clients) ? net.hotspot.clients : []
                        } else if (net.hotspot_enabled !== undefined) {
                            mainItem.hotspotEnabled = !!net.hotspot_enabled
                            if (net.ssid) mainItem.hotspotSsid = net.ssid
                            if (net.password) mainItem.hotspotPassword = net.password
                            mainItem.hotspotClients = Array.isArray(net.clients) ? net.clients : []
                        }
                        // Refresh wifi list immediately on state changes if expanded
                        if (mainItem.expanded && source.indexOf("status") === -1) {
                            mainItem.refreshWifi()
                        }
                    }
                } else if (source.indexOf("audio.sh") !== -1) {
                    try {
                        var aud = JSON.parse(stdout)
                        if (aud.volume !== undefined) mainItem.volume = parseInt(aud.volume) || 0
                        if (aud.muted !== undefined) mainItem.isMuted = !!aud.muted
                        if (aud.sinks !== undefined) mainItem.audioSinks = aud.sinks || []
                        if (aud.sink_inputs !== undefined) mainItem.audioSinkInputs = aud.sink_inputs || []
                        if (aud.sources !== undefined) mainItem.audioSources = aud.sources || []
                        if (aud.default_sink !== undefined) mainItem.defaultSinkName = aud.default_sink || ""
                    } catch (e) {
                        console.warn("Could not parse audio.sh output:", e)
                    }
                } else if (source.indexOf("brightness.sh") !== -1) {
                    try {
                        var jsonStr = stdout.trim()
                        var sIdx = jsonStr.indexOf("{")
                        var eIdx = jsonStr.lastIndexOf("}")
                        if (sIdx !== -1 && eIdx !== -1) {
                            jsonStr = jsonStr.substring(sIdx, eIdx + 1)
                        }
                        var bri = JSON.parse(jsonStr)
                        if (bri.brightness !== undefined) mainItem.brightness = parseInt(bri.brightness) || 0
                        if (bri.abm_level !== undefined) {
                            mainItem.displayAbmLevel = parseInt(bri.abm_level)
                            setWidgetConfig("displayAbmLevel", parseInt(bri.abm_level))
                        }
                        if (bri.abm_supported !== undefined) mainItem.displayAbmSupported = !!bri.abm_supported
                        if (bri.color_profile_source !== undefined) {
                            mainItem.displayColorProfile = bri.color_profile_source
                            setWidgetConfig("displayColorProfile", bri.color_profile_source)
                        }
                        if (bri.srgb_intensity !== undefined) {
                            mainItem.displaySrgbIntensity = parseInt(bri.srgb_intensity)
                            setWidgetConfig("displaySrgbIntensity", parseInt(bri.srgb_intensity))
                        }
                        if (bri.output_name !== undefined) mainItem.displayOutputName = bri.output_name
                    } catch (e) {
                        console.warn("Could not parse brightness.sh output:", e)
                    }
                } else if (source.indexOf("bluetooth.sh' status") !== -1 || source.indexOf("bluetooth.sh status") !== -1) {
                    var bt = JSON.parse(stdout)
                    mainItem.btEnabled = !!bt.enabled
                    mainItem.btConnected = !!bt.connected
                    mainItem.btDeviceName = bt.device_name || ""
                    mainItem.btDeviceMac = bt.device_mac || ""
                    mainItem.btBattery = parseInt(bt.battery) || 0
                } else if (source.indexOf("bluetooth.sh' devices") !== -1 || source.indexOf("bluetooth.sh devices") !== -1 || source.indexOf("bluetooth.sh' scan") !== -1 || source.indexOf("bluetooth.sh scan") !== -1) {
                    try {
                        var bList = JSON.parse(stdout)
                        if (Array.isArray(bList)) {
                            mainItem.btDevices = bList
                            if (mainItem.btPairingMac) {
                                var dev = bList.find(function(d) { return d.mac === mainItem.btPairingMac })
                                if (dev && (dev.paired || dev.connected)) {
                                    mainItem.btPairingMac = ""
                                }
                            }
                        }
                    } catch (e) {
                        console.warn("Could not parse Bluetooth devices JSON:", e)
                    }
                    mainItem.btScanning = false
                } else if (source.indexOf("power.sh") !== -1) {
                    var bat = JSON.parse(stdout)
                    if (bat.percentage !== undefined) {
                        mainItem.batteryLevel = parseInt(bat.percentage) || 100
                        mainItem.batteryCharging = !!bat.charging
                    }
                    if (bat.dark_mode !== undefined) {
                        mainItem.scriptReportedDark = !!bat.dark_mode
                        if (!mainItem.manualThemeOverride) {
                            mainItem.manualDark = !!bat.dark_mode
                        }
                    }
                    if (bat.power_profile !== undefined) {
                        mainItem.powerProfile = bat.power_profile
                        if (bat.power_profile && bat.power_profile !== "balanced") {
                            mainItem.lastSelectedPowerProfile = bat.power_profile
                        }
                    }
                    if (bat.night_light !== undefined) {
                        mainItem.nightLightEnabled = !!bat.night_light
                    }
                    if (bat.night_light_temp !== undefined) {
                        mainItem.nightLightTemp = parseInt(bat.night_light_temp) || 4500
                    }
                } else if (source.indexOf("check_connectivity_tools") !== -1) {
                    var ct = JSON.parse(stdout)
                    mainItem.hasKdeConnect = !!ct.has_kdeconnect
                    mainItem.hasSendFile = !!ct.has_sendfile
                    mainItem.localsendInstalled = !!ct.has_localsend
                    mainItem.installedConnectivityTools = ct.installed_connectivity_tools || ct.installed_tools || []
                } else if (source.indexOf("sendfile_status") !== -1 || source.indexOf("localsend_status") !== -1) {
                    var sf = JSON.parse(stdout)
                    mainItem.sendfileConnected = !!(sf.running || sf.connected)
                    mainItem.sendfileDeviceName = sf.status_text || sf.device_name || ""
                    mainItem.sendfileDeviceMac = sf.device_mac || ""
                    mainItem.sendfileDevices = sf.devices || []
                    mainItem.localsendInstalled = !!sf.installed
                    mainItem.localsendRunning = !!sf.running
                    mainItem.localsendStatusText = sf.status_text || "Ready"
                    mainItem.localsendLocalIp = sf.local_ip || ""
                    mainItem.localsendDevices = sf.devices || []

                    // Send local should always turn to receive mode when not in use
                    if (mainItem.localsendInstalled && !mainItem.localsendIsSending && !mainItem.localsendRunning) {
                        mainItem.startLocalSendReceive()
                    }
                } else if (source.indexOf("localsend_toggle_receive") !== -1 || source.indexOf("localsend_start_receive") !== -1 || source.indexOf("localsend_stop_receive") !== -1) {
                    try {
                        var lsr = JSON.parse(stdout)
                        if (lsr && typeof lsr.running === "boolean") {
                            mainItem.localsendRunning = lsr.running
                            mainItem.sendfileConnected = lsr.running
                        }
                    } catch(e) {}
                    mainItem.refreshLocalSend()
                } else if (source.indexOf("localsend_browse_file") !== -1) {
                    try {
                        var bf = JSON.parse(stdout)
                        if (bf && bf.success && Array.isArray(bf.files) && bf.files.length > 0) {
                            mainItem.localsendStagedFiles = bf.files
                            mainItem.localsendStagedSummary = bf.summary || (bf.files.length + " file(s) selected")
                        } else if (bf && bf.canceled) {
                            // Canceled by user
                        }
                    } catch(e) {}
                } else if (source.indexOf("localsend_send_to_peer") !== -1) {
                    mainItem.localsendIsSending = false
                    mainItem.startLocalSendReceive()
                    mainItem.refreshLocalSend()
                } else if (source.indexOf("kdeconnect_list") !== -1 || source.indexOf("kdeconnect_devices") !== -1 || source.indexOf("kdeconnect_refresh") !== -1) {
                    var kList = JSON.parse(stdout)
                    if (Array.isArray(kList)) {
                        mainItem.kdeConnectDevices = kList
                        if (kList.length > 0) {
                            var firstActive = kList.find(function(d) { return d.paired && d.reachable }) || kList[0]
                            mainItem.kdeConnectConnected = !!(firstActive.paired && firstActive.reachable)
                            mainItem.kdeConnectName = firstActive.name || "Device"
                            mainItem.kdeConnectId = firstActive.id || ""
                            mainItem.kdeConnectBattery = (typeof firstActive.battery === "number") ? firstActive.battery : -1
                        }
                    }
                } else if (source.indexOf("devices.sh") !== -1) {
                    var dev = JSON.parse(stdout)
                    if (dev.mic_muted !== undefined) mainItem.micMuted = !!dev.mic_muted
                    if (dev.mic_apps !== undefined) mainItem.micApps = dev.mic_apps
                    if (dev.location_apps !== undefined) {
                        mainItem.locationApps = dev.location_apps
                        if (dev.location_apps && dev.location_apps.length > 0) {
                            mainItem.locationEnabled = true
                        }
                    }
                    if (dev.location_enabled !== undefined) {
                        mainItem.locationEnabled = !!dev.location_enabled || (mainItem.locationApps && mainItem.locationApps.length > 0)
                    }
                    if (dev.camera_blocked !== undefined) mainItem.cameraBlocked = !!dev.camera_blocked
                    if (dev.camera_apps !== undefined) mainItem.cameraApps = dev.camera_apps
                    if (dev.kdeconnect) {
                        mainItem.kdeConnectConnected = !!dev.kdeconnect.connected
                        mainItem.kdeConnectName = dev.kdeconnect.device_name || "No Device"
                        mainItem.kdeConnectId = dev.kdeconnect.device_id || ""
                        mainItem.kdeConnectBattery = (typeof dev.kdeconnect.battery === "number") ? dev.kdeconnect.battery : -1
                    }
                    if (dev.localsend !== undefined || dev.sendfile !== undefined) {
                        var ls = dev.localsend || dev.sendfile
                        mainItem.sendfileConnected = !!(ls.running || ls.connected)
                        mainItem.sendfileDeviceName = ls.status_text || ls.device_name || ""
                        mainItem.sendfileDeviceMac = ls.device_mac || ""
                        mainItem.sendfileDevices = ls.devices || []
                        mainItem.localsendInstalled = !!ls.installed
                        mainItem.localsendRunning = !!ls.running
                        mainItem.localsendStatusText = ls.status_text || "Ready"
                        mainItem.localsendLocalIp = ls.local_ip || ""
                        mainItem.localsendDevices = ls.devices || []
                    }
                    if (dev.connectivity_tools) {
                        mainItem.hasKdeConnect = !!dev.connectivity_tools.has_kdeconnect
                        mainItem.hasSendFile = !!(dev.connectivity_tools.has_localsend || dev.connectivity_tools.has_sendfile)
                        mainItem.localsendInstalled = !!dev.connectivity_tools.has_localsend
                        mainItem.installedConnectivityTools = dev.connectivity_tools.installed_connectivity_tools || dev.connectivity_tools.installed_tools || []
                    }
                    if (dev.user) {
                        if (dev.user.user_real_name) mainItem.userRealName = dev.user.user_real_name
                        if (dev.user.user_name) mainItem.userName = dev.user.user_name
                        if (dev.user.user_avatar !== undefined) mainItem.userAvatarPath = dev.user.user_avatar
                        if (dev.user.user_role) mainItem.userRole = dev.user.user_role
                    }
                    if (dev.dark_mode !== undefined) {
                        mainItem.scriptReportedDark = !!dev.dark_mode
                    }
                    if (dev.airplane_mode !== undefined) {
                        mainItem.airplaneMode = !!dev.airplane_mode
                    }
                    if (dev.has_spectacle !== undefined) mainItem.hasSpectacle = !!dev.has_spectacle
                    if (dev.has_flameshot !== undefined) mainItem.hasFlameshot = !!dev.has_flameshot
                    if (dev.has_gnome_screenshot !== undefined) mainItem.hasGnomeScreenshot = !!dev.has_gnome_screenshot
                    if (dev.has_ksnip !== undefined) mainItem.hasKsnip = !!dev.has_ksnip
                    if (dev.has_xfce_screenshooter !== undefined) mainItem.hasXfceScreenshooter = !!dev.has_xfce_screenshooter
                    if (dev.has_scrot !== undefined) mainItem.hasScrot = !!dev.has_scrot
                    if (dev.has_grim !== undefined) mainItem.hasGrim = !!dev.has_grim
                    if (dev.has_screenshot_tool !== undefined) mainItem.hasScreenshotTool = !!dev.has_screenshot_tool
                    if (dev.installed_screenshot_tools !== undefined) mainItem.installedScreenshotTools = dev.installed_screenshot_tools
                }
            } catch (e) {
                // Ignore parse errors from background notifications
            }

        }

        function exec(cmd) {
            connectSource(cmd)
        }
    }

    function getScriptPath(scriptName) {
        var path = ""
        if (typeof plasmoid !== "undefined" && typeof plasmoid.file === "function") {
            path = plasmoid.file("scripts", scriptName)
        } else if (typeof Plasmoid !== "undefined" && typeof Plasmoid.file === "function") {
            path = Plasmoid.file("scripts", scriptName)
        }
        if (!path || path === "") {
            path = Qt.resolvedUrl("../scripts/" + scriptName).toString().replace(/^file:\/\//, "")
        }
        return path
    }

    function refreshAll() {
        executable.exec("bash '" + getScriptPath("network.sh") + "' status")
        executable.exec("bash '" + getScriptPath("audio.sh") + "' status")
        executable.exec("bash '" + getScriptPath("brightness.sh") + "' status")
        executable.exec("bash '" + getScriptPath("bluetooth.sh") + "' status")
        executable.exec("bash '" + getScriptPath("power.sh") + "' battery")
        executable.exec("bash '" + getScriptPath("devices.sh") + "' status")
        executable.exec("bash '" + getScriptPath("devices.sh") + "' kdeconnect_list")
        syncDndState()
    }

    onExpandedChanged: {
        if (fullRepresentationItem && typeof fullRepresentationItem.resetToFreshMainView === "function") {
            fullRepresentationItem.resetToFreshMainView()
        } else if (fullRepresentationItem) {
            if (fullRepresentationItem.powerOverlay) fullRepresentationItem.powerOverlay.visible = false
            if (fullRepresentationItem.activeView !== undefined) fullRepresentationItem.activeView = "main"
        }
        if (mainItem.expanded) {
            refreshAll()
            executable.exec("bash '" + getScriptPath("network.sh") + "' list_wifi")
            executable.exec("bash '" + getScriptPath("bluetooth.sh") + "' devices")
            executable.exec("bash '" + getScriptPath("devices.sh") + "' kdeconnect_list")
        }
        pollTimer.restart()
    }

    Component.onCompleted: {
        refreshAll()
        startLocalSendReceive()
        pollTimer.start()
    }

    Timer {
        id: pollTimer
        // Responsive 2s sync when tray is open, gentle 5s background sync when closed
        interval: mainItem.expanded ? 2000 : 5000
        repeat: true
        running: true
        onTriggered: {
            refreshAll()
            if (mainItem.expanded && fullRepresentationItem && fullRepresentationItem.activeView) {
                var av = fullRepresentationItem.activeView
                if (av === "network") {
                    executable.exec("bash '" + getScriptPath("network.sh") + "' list_wifi")
                } else if (av === "bluetooth") {
                    executable.exec("bash '" + getScriptPath("bluetooth.sh") + "' devices")
                } else if (av === "kdeconnect") {
                    executable.exec("bash '" + getScriptPath("devices.sh") + "' kdeconnect_list")
                } else if (av === "localsend") {
                    executable.exec("bash '" + getScriptPath("devices.sh") + "' localsend_status")
                } else if (av === "hotspot") {
                    executable.exec("bash '" + getScriptPath("network.sh") + "' hotspot_status")
                }
            }
        }
    }


    // Actions & Methods connected directly to system scripts
    function toggleWifi(enabled) {
        mainItem.wifiEnabled = enabled
        executable.exec("bash '" + getScriptPath("network.sh") + "' toggle " + (enabled ? "on" : "off"))
    }

    function connectWifi(ssid) {
        executable.exec("bash '" + getScriptPath("network.sh") + "' connect '" + ssid + "'")
    }

    function disconnectWifi(ssid) {
        executable.exec("bash '" + getScriptPath("network.sh") + "' disconnect '" + (ssid || "") + "'")
    }

    function refreshWifi() {
        executable.exec("bash '" + getScriptPath("network.sh") + "' list_wifi rescan")
    }

    function toggleBluetooth(enabled) {
        mainItem.btEnabled = enabled
        executable.exec("bash '" + getScriptPath("bluetooth.sh") + "' toggle " + (enabled ? "on" : "off"))
    }

    function refreshBluetoothDevices() {
        executable.exec("bash '" + getScriptPath("bluetooth.sh") + "' devices")
    }

    function scanBluetooth() {
        mainItem.btScanning = true
        executable.exec("bash '" + getScriptPath("bluetooth.sh") + "' scan")
    }

    function toggleBtDevice(mac, currentlyConnected) {
        if (currentlyConnected) {
            executable.exec("bash '" + getScriptPath("bluetooth.sh") + "' disconnect '" + mac + "'")
        } else {
            executable.exec("bash '" + getScriptPath("bluetooth.sh") + "' connect '" + mac + "'")
        }
        btRefreshTimer.start()
    }

    Timer {
        id: btRefreshTimer
        interval: 1500
        repeat: false
        onTriggered: refreshBluetoothDevices()
    }

    function pairBtDevice(mac) {
        if (mac) {
            mainItem.btPairingMac = mac
            executable.exec("bash '" + getScriptPath("bluetooth.sh") + "' pair '" + mac + "'")
            btRefreshTimer.start()
        } else {
            openBluetoothSettings()
        }
    }

    function unpairBtDevice(mac) {
        if (mac) {
            executable.exec("bash '" + getScriptPath("bluetooth.sh") + "' unpair '" + mac + "'")
            btRefreshTimer.start()
        }
    }

    function openBluetoothSettings() {
        executable.exec("bash '" + getScriptPath("bluetooth.sh") + "' open_settings")
        closePopup()
    }

    function setVolume(val) {
        mainItem.volume = val
        if (val > 0) {
            mainItem.isMuted = false
        } else {
            mainItem.isMuted = true
        }
        executable.exec("bash '" + getScriptPath("audio.sh") + "' set_volume " + val)
    }

    function toggleMute() {
        mainItem.isMuted = !mainItem.isMuted
        executable.exec("bash '" + getScriptPath("audio.sh") + "' toggle_mute")
    }

    function fetchAudioMixer() {
        executable.exec("bash '" + getScriptPath("audio.sh") + "' mixer")
    }

    function setSinkInputVolume(idx, val) {
        for (var i = 0; i < mainItem.audioSinkInputs.length; i++) {
            if (mainItem.audioSinkInputs[i].index === idx) {
                mainItem.audioSinkInputs[i].volume = val
                if (val > 0) mainItem.audioSinkInputs[i].muted = false
                break
            }
        }
        executable.exec("bash '" + getScriptPath("audio.sh") + "' set_sink_input_volume " + idx + " " + val)
    }

    function toggleSinkInputMute(idx) {
        executable.exec("bash '" + getScriptPath("audio.sh") + "' toggle_sink_input_mute " + idx)
    }

    function setSinkVolume(idx, val) {
        for (var i = 0; i < mainItem.audioSinks.length; i++) {
            if (mainItem.audioSinks[i].index === idx) {
                mainItem.audioSinks[i].volume = val
                if (val > 0) mainItem.audioSinks[i].muted = false
                break
            }
        }
        executable.exec("bash '" + getScriptPath("audio.sh") + "' set_sink_volume " + idx + " " + val)
    }

    function toggleSinkMute(idx) {
        executable.exec("bash '" + getScriptPath("audio.sh") + "' toggle_sink_mute " + idx)
    }

    function setDefaultSink(target) {
        executable.exec("bash '" + getScriptPath("audio.sh") + "' set_default_sink '" + target + "'")
    }

    function setSourceVolume(idx, val) {
        for (var i = 0; i < mainItem.audioSources.length; i++) {
            if (mainItem.audioSources[i].index === idx) {
                mainItem.audioSources[i].volume = val
                if (val > 0) mainItem.audioSources[i].muted = false
                break
            }
        }
        executable.exec("bash '" + getScriptPath("audio.sh") + "' set_source_volume " + idx + " " + val)
    }

    function toggleSourceMute(idx) {
        executable.exec("bash '" + getScriptPath("audio.sh") + "' toggle_source_mute " + idx)
    }

    function openSoundSettings() {
        executable.exec("bash '" + getScriptPath("audio.sh") + "' open_settings")
        closePopup()
    }

    function setBrightness(val) {
        mainItem.brightness = val
        executable.exec("bash '" + getScriptPath("brightness.sh") + "' set " + val)
    }

    function fetchDisplayDetails() {
        executable.exec("bash '" + getScriptPath("brightness.sh") + "' status")
    }

    function setAbmLevel(level) {
        mainItem.displayAbmLevel = level
        setWidgetConfig("displayAbmLevel", level)
        executable.exec("bash '" + getScriptPath("brightness.sh") + "' set_abm " + level)
    }

    function setColorProfileSource(source) {
        mainItem.displayColorProfile = source
        setWidgetConfig("displayColorProfile", source)
        executable.exec("bash '" + getScriptPath("brightness.sh") + "' set_color_profile " + source)
    }

    function setSrgbIntensity(intensity) {
        mainItem.displaySrgbIntensity = intensity
        setWidgetConfig("displaySrgbIntensity", intensity)
        executable.exec("bash '" + getScriptPath("brightness.sh") + "' set_srgb_intensity " + intensity)
    }

    function openDisplaySettings() {
        executable.exec("bash '" + getScriptPath("brightness.sh") + "' open_display_settings")
        closePopup()
    }

    function toggleDarkMode(isDark) {
        mainItem.manualThemeOverride = true
        mainItem.manualDark = isDark
        executable.exec("bash '" + getScriptPath("power.sh") + "' darkmode " + (isDark ? "dark" : "light"))
    }

    function toggleNightLight(active) {
        var arg = (active !== undefined) ? (active ? "on" : "off") : "toggle"
        if (active !== undefined) {
            mainItem.nightLightEnabled = active
        }
        executable.exec("bash '" + getScriptPath("power.sh") + "' nightlight " + arg)
    }

    function toggleAirplaneMode(active) {
        mainItem.airplaneMode = active
        executable.exec("bash '" + getScriptPath("devices.sh") + "' toggle_airplane")
        refreshAll()
    }

    function syncDndState() {
        try {
            var until = notifSettings.notificationsInhibitedUntil
            if (!until || isNaN(until.getTime()) || until.getTime() <= Date.now()) {
                mainItem.dndEnabled = false
                mainItem.dndUntilText = ""
                mainItem.dndMode = "off"
                return
            }
            mainItem.dndEnabled = true
            var diffMs = until.getTime() - Date.now()
            var diffHours = diffMs / (1000 * 60 * 60)

            if (diffHours > 24 * 30) {
                mainItem.dndMode = "until_off"
                mainItem.dndUntilText = "Until turned off"
            } else {
                var h = until.getHours()
                var m = until.getMinutes()
                var timeStr = (h < 10 ? "0" + h : h) + ":" + (m < 10 ? "0" + m : m)
                mainItem.dndUntilText = "Until " + timeStr
                if (Math.abs(diffHours - 1) < 0.15) {
                    mainItem.dndMode = "1h"
                } else if (Math.abs(diffHours - 4) < 0.15) {
                    mainItem.dndMode = "4h"
                }
            }
        } catch (e) {
            console.warn("Could not sync DND state:", e)
        }
    }

    function setDndMode(mode) {
        try {
            var targetDate = new Date()

            if (mode === "off") {
                notifSettings.notificationsInhibitedUntil = new Date(0)
                notifSettings.save()
                syncDndState()
                return
            }

            if (mode === "1h") {
                targetDate.setHours(targetDate.getHours() + 1)
                mainItem.dndMode = "1h"
                mainItem.lastDndMode = "1h"
            } else if (mode === "4h") {
                targetDate.setHours(targetDate.getHours() + 4)
                mainItem.dndMode = "4h"
                mainItem.lastDndMode = "4h"
            } else if (mode === "evening") {
                if (targetDate.getHours() >= 18) {
                    targetDate.setDate(targetDate.getDate() + 1)
                    targetDate.setHours(7, 0, 0, 0)
                } else {
                    targetDate.setHours(18, 0, 0, 0)
                }
                mainItem.dndMode = "evening"
                mainItem.lastDndMode = "evening"
            } else if (mode === "tomorrow") {
                targetDate.setDate(targetDate.getDate() + 1)
                targetDate.setHours(7, 0, 0, 0)
                mainItem.dndMode = "tomorrow"
                mainItem.lastDndMode = "tomorrow"
            } else if (mode === "monday") {
                var daysUntilMonday = ((1 + 7 - targetDate.getDay()) % 7) || 7
                targetDate.setDate(targetDate.getDate() + daysUntilMonday)
                targetDate.setHours(7, 0, 0, 0)
                mainItem.dndMode = "monday"
                mainItem.lastDndMode = "monday"
            } else {
                // Until manually turned off (1 year in future)
                targetDate.setFullYear(targetDate.getFullYear() + 1)
                mainItem.dndMode = "until_off"
                mainItem.lastDndMode = "until_off"
            }

            notifSettings.notificationsInhibitedUntil = targetDate
            notifSettings.save()
            syncDndState()
        } catch (e) {
            console.warn("Could not set DND mode:", e)
        }
    }

    function toggleDnd(active) {
        if (active === undefined) {
            active = !mainItem.dndEnabled
        }
        if (active) {
            setDndMode(mainItem.lastDndMode || "until_off")
        } else {
            setDndMode("off")
        }
    }

    function toggleHotspot(active) {
        var arg = (active !== undefined) ? (active ? "on" : "off") : "toggle"
        if (active !== undefined) {
            mainItem.hotspotEnabled = active
        } else {
            mainItem.hotspotEnabled = !mainItem.hotspotEnabled
        }
        executable.exec("bash '" + getScriptPath("network.sh") + "' toggle_hotspot " + arg)
    }

    function refreshHotspot() {
        executable.exec("bash '" + getScriptPath("network.sh") + "' hotspot_status")
    }

    function configureHotspot(ssid, password) {
        if (!ssid || !password) return
        mainItem.hotspotSsid = ssid
        mainItem.hotspotPassword = password
        executable.exec("bash '" + getScriptPath("network.sh") + "' set_hotspot_credentials '" + ssid.replace(/'/g, "'\\''") + "' '" + password.replace(/'/g, "'\\''") + "'")
    }

    function openHotspotSettings() {
        executable.exec("bash '" + getScriptPath("network.sh") + "' open_hotspot_settings")
    }

    function setPowerProfile(profile) {
        mainItem.powerProfile = profile
        if (profile && profile !== "balanced") {
            mainItem.lastSelectedPowerProfile = profile
        }
        executable.exec("bash '" + getScriptPath("power.sh") + "' set_profile '" + profile + "'")
    }

    function togglePowerProfile() {
        if (mainItem.powerProfile === "balanced") {
            setPowerProfile(mainItem.lastSelectedPowerProfile || "power-saver")
        } else {
            setPowerProfile("balanced")
        }
    }

    function togglePowerSaver(active) {
        if (active) {
            setPowerProfile("power-saver")
            if (mainItem.brightness > 50) {
                setBrightness(40)
            }
        } else {
            setPowerProfile("balanced")
        }
    }

    function setWidgetConfig(key, value) {
        if (typeof plasmoid !== "undefined" && plasmoid.configuration) {
            plasmoid.configuration[key] = value
        } else if (typeof Plasmoid !== "undefined" && Plasmoid.configuration) {
            Plasmoid.configuration[key] = value
        }
        mainItem[key] = value
    }

    function openUserManagement() {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' open_user_management")
        if (mainItem.hideOnWindowDeactivate) {
            mainItem.expanded = false
        }
    }

    function openWidgetSettings() {
        var act = null
        try {
            if (typeof Plasmoid !== "undefined" && typeof Plasmoid.internalAction === "function") {
                act = Plasmoid.internalAction("configure")
            } else if (typeof plasmoid !== "undefined" && typeof plasmoid.internalAction === "function") {
                act = plasmoid.internalAction("configure")
            }
        } catch (e) {
            console.warn("Could not retrieve internal configure action:", e)
        }

        if (act && typeof act.trigger === "function") {
            act.trigger()
            closePopupTimer.start()
            return true
        }
        return false
    }

    Timer {
        id: closePopupTimer
        interval: 100
        repeat: false
        onTriggered: {
            mainItem.expanded = false
        }
    }

    function closePopup() {
        closePopupTimer.start()
    }

    function openSettings() {
        return openSystemSettings()
    }

    function openSystemSettings() {
        executable.exec("bash '" + getScriptPath("power.sh") + "' settings")
        closePopupTimer.start()
    }

    function lockScreen() {
        executable.exec("bash '" + getScriptPath("power.sh") + "' lock")
    }

    function logoutSession() {
        executable.exec("bash '" + getScriptPath("power.sh") + "' logout")
    }

    function suspendSystem() {
        executable.exec("bash '" + getScriptPath("power.sh") + "' suspend")
    }

    function rebootSystem() {
        executable.exec("bash '" + getScriptPath("power.sh") + "' reboot")
    }

    function shutdownSystem() {
        executable.exec("bash '" + getScriptPath("power.sh") + "' shutdown")
    }

    function triggerScreenshot() {
        closePopup()
        var tool = mainItem.screenshotTool || "auto"
        executable.exec("bash '" + getScriptPath("devices.sh") + "' screenshot '" + tool + "'")
    }

    function toggleMediaPlay() {
        mainItem.mediaPlaying = !mainItem.mediaPlaying
    }

    function mediaPrevious() {
        mainItem.mediaProgress = 0.0
    }

    function mediaNext() {
        mainItem.mediaProgress = 0.0
    }

    function seekMedia(ratio) {
        mainItem.mediaProgress = ratio
    }

    function toggleMic() {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' toggle_mic")
    }

    function refreshMic() {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' mic_apps")
    }

    function stopMicApp(pid) {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' stop_mic_app " + pid)
    }

    function toggleLocation() {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' toggle_location")
    }

    function refreshLocation() {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' location_apps")
    }

    function stopLocationApp(pid) {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' stop_location_app " + pid)
    }

    function toggleCamera() {
        mainItem.cameraBlocked = !mainItem.cameraBlocked
        executable.exec("bash '" + getScriptPath("devices.sh") + "' toggle_camera")
    }

    function refreshCamera() {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' camera_apps")
    }

    function stopCameraApp(pid) {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' stop_camera_app " + pid)
    }

    function openKdeConnect() {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' kdeconnect_open")
    }

    function openLocalSend() {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' open_localsend")
        closePopup()
    }

    function sendLocalSendToPeer(peerIp, peerPort, peerName, filePath) {
        var ip = peerIp || (mainItem.localsendSelectedTarget ? mainItem.localsendSelectedTarget.ip : "")
        var port = peerPort || (mainItem.localsendSelectedTarget ? mainItem.localsendSelectedTarget.port : 53317)
        var name = peerName || (mainItem.localsendSelectedTarget ? mainItem.localsendSelectedTarget.name : "Device")
        var file = filePath || ""
        if (!file && mainItem.localsendStagedFiles && mainItem.localsendStagedFiles.length > 0) {
            file = mainItem.localsendStagedFiles.map(function(f) { return f.path }).join("\n")
        }
        mainItem.localsendIsSending = true
        executable.exec("bash '" + getScriptPath("devices.sh") + "' localsend_send_to_peer '" + ip + "' '" + port + "' '" + name + "' '" + file + "'")
        clearLocalSendStagedFiles()
        closePopup()
    }

    function sendDirectToPeer(peerIp, peerPort, peerName) {
        var ip = peerIp || ""
        var port = peerPort || 53317
        var name = peerName || "Device"
        mainItem.localsendIsSending = true
        executable.exec("bash '" + getScriptPath("devices.sh") + "' localsend_send_to_peer '" + ip + "' '" + port + "' '" + name + "'")
        closePopup()
    }

    function sendLocalSendDirect() {
        if (mainItem.localsendSelectedTarget && mainItem.localsendSelectedTarget.ip) {
            var t = mainItem.localsendSelectedTarget
            sendDirectToPeer(t.ip, t.port || 53317, t.name || t.alias || t.ip)
            return true
        }
        if (mainItem.localsendDevices && mainItem.localsendDevices.length === 1) {
            var d = mainItem.localsendDevices[0]
            if (d && d.ip) {
                sendDirectToPeer(d.ip, d.port || 53317, d.name || d.alias || d.ip)
                return true
            }
        }
        return false
    }

    function browseLocalSendFiles() {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' localsend_browse_file")
    }

    function clearLocalSendStagedFiles() {
        mainItem.localsendStagedFiles = []
        mainItem.localsendStagedSummary = ""
        mainItem.localsendSelectedTarget = null
    }

    function sendLocalSendFile(filePath) {
        var arg = filePath ? (" '" + filePath + "'") : ""
        executable.exec("bash '" + getScriptPath("devices.sh") + "' localsend_send_file" + arg)
        closePopup()
    }

    function refreshLocalSend() {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' localsend_status")
    }

    function startLocalSendReceive() {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' localsend_start_receive")
    }

    function stopLocalSendReceive() {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' localsend_stop_receive")
    }

    function toggleLocalSendReceive() {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' localsend_toggle_receive")
    }

    function openSendFile() {
        openLocalSend()
    }

    function refreshSendFile() {
        refreshLocalSend()
    }

    function sendfileShare(devMac) {
        sendLocalSendFile(devMac)
    }

    function openSendFileSettings() {
        openLocalSend()
    }

    function checkConnectivityTools() {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' check_connectivity_tools")
    }

    function refreshKdeConnect() {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' kdeconnect_refresh")
    }

    function ringKdeConnect(devId) {
        var id = devId || mainItem.kdeConnectId
        if (id) {
            executable.exec("bash '" + getScriptPath("devices.sh") + "' kdeconnect_ring '" + id + "'")
        } else {
            openKdeConnect()
        }
    }

    function pingKdeConnect(devId) {
        var id = devId || mainItem.kdeConnectId
        if (id) {
            executable.exec("bash '" + getScriptPath("devices.sh") + "' kdeconnect_ping '" + id + "'")
        }
    }

    function shareKdeConnect(devId, devName) {
        var id = devId || mainItem.kdeConnectId
        var name = devName || ""
        if (!name && mainItem.kdeConnectDevices && mainItem.kdeConnectDevices.length > 0) {
            var matched = mainItem.kdeConnectDevices.find(function(d) { return d.id === id })
            if (matched && matched.name) name = matched.name
        }
        if (!name) name = mainItem.kdeConnectName || "Device"
        if (id) {
            executable.exec("bash '" + getScriptPath("devices.sh") + "' kdeconnect_share '" + id + "' '" + name + "'")
            closePopup()
        }
    }

    function sendKdeConnectFileDirect() {
        var target = null
        if (mainItem.kdeConnectDevices && mainItem.kdeConnectDevices.length > 0) {
            target = mainItem.kdeConnectDevices.find(function(d) { return d.paired && d.reachable })
        }
        if (target && target.id) {
            shareKdeConnect(target.id, target.name || "Device")
            return true
        }
        if (mainItem.kdeConnectConnected && mainItem.kdeConnectId) {
            shareKdeConnect(mainItem.kdeConnectId, mainItem.kdeConnectName || "Device")
            return true
        }
        return false
    }

    function smsKdeConnect() {
        executable.exec("bash '" + getScriptPath("devices.sh") + "' kdeconnect_sms")
    }

    function browseKdeConnect(devId) {
        var id = devId || mainItem.kdeConnectId
        if (id) {
            executable.exec("bash '" + getScriptPath("devices.sh") + "' kdeconnect_browse '" + id + "'")
        }
    }

    function pairKdeConnect(devId) {
        if (devId) {
            executable.exec("bash '" + getScriptPath("devices.sh") + "' kdeconnect_pair '" + devId + "'")
            kdeRefreshTimer.start()
        }
    }

    function unpairKdeConnect(devId) {
        if (devId) {
            executable.exec("bash '" + getScriptPath("devices.sh") + "' kdeconnect_unpair '" + devId + "'")
            kdeRefreshTimer.start()
        }
    }

    Timer {
        id: kdeRefreshTimer
        interval: 1500
        repeat: false
        onTriggered: refreshKdeConnect()
    }

    function toggleBatteryPercent() {
        if (typeof plasmoid !== "undefined" && plasmoid.configuration) {
            plasmoid.configuration.showBatteryPercent = !mainItem.showBatteryPercent
        } else {
            mainItem.showBatteryPercent = !mainItem.showBatteryPercent
        }
    }

    function toggleVolumePercent() {
        if (typeof plasmoid !== "undefined" && plasmoid.configuration) {
            plasmoid.configuration.showVolumePercent = !mainItem.showVolumePercent
        } else {
            mainItem.showVolumePercent = !mainItem.showVolumePercent
        }
    }

    function getTileShapesMap() {
        var map = {}
        var fallbackShape = (mainItem.toggleShape && mainItem.toggleShape !== "pill") ? "circle" : "pill"
        try {
            if (mainItem.tileShapes && mainItem.tileShapes.length > 0) {
                var parsed = JSON.parse(mainItem.tileShapes)
                if (parsed && typeof parsed === "object") {
                    for (var k in parsed) {
                        if (Object.prototype.hasOwnProperty.call(parsed, k)) {
                            map[k] = (parsed[k] === "circle") ? "circle" : "pill"
                        }
                    }
                }
            }
        } catch (e) {}
        if (Object.keys(map).length === 0 && fallbackShape === "circle") {
            map["_default"] = "circle"
        }
        return map
    }

    function getTileShape(key) {
        var map = getTileShapesMap()
        if (map[key] !== undefined) return map[key]
        if (map["_default"] === "circle") return "circle"
        return "pill"
    }

    function saveTilesLayout(orderArray, shapesMap) {
        var cleanOrder = Array.isArray(orderArray) ? orderArray.join(",") : String(orderArray || "")
        var cleanShapesObj = {}
        if (shapesMap && typeof shapesMap === "object") {
            for (var k in shapesMap) {
                if (k !== "_default" && Object.prototype.hasOwnProperty.call(shapesMap, k)) {
                    cleanShapesObj[k] = (shapesMap[k] === "circle") ? "circle" : "pill"
                }
            }
        }
        var cleanShapesJson = JSON.stringify(cleanShapesObj)
        if (cleanOrder.length > 0) {
            mainItem.tilesOrder = cleanOrder
            if (typeof plasmoid !== "undefined" && plasmoid.configuration) {
                plasmoid.configuration.tilesOrder = cleanOrder
            }
        }
        mainItem.tileShapes = cleanShapesJson
        if (typeof plasmoid !== "undefined" && plasmoid.configuration) {
            plasmoid.configuration.tileShapes = cleanShapesJson
            plasmoid.configuration.toggleShape = "pill"
        }
    }
}
