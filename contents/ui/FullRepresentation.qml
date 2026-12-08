import QtQuick
import QtQuick.Window
import QtQuick.Layouts
import QtQuick.Controls
import QtQuick.Effects
import org.kde.plasma.plasmoid
import org.kde.plasma.core as PlasmaCore
import org.kde.kirigami as Kirigami
import "./components"
import "./views"

/**
 * FullRepresentation.qml - GNOME Quick Settings Control Center for KDE Plasma (Plasma 6)
 * Features:
 *   - Glassmorphic card with rounded outer corners (radius: 24px)
 *   - Top bar: Live clock, Battery capsule, Settings, Lock, Power menu
 *   - Sliders: Audio Volume & Display Brightness
 *   - 2-Column Curved Pill Toggles with configurable visibility
 *   - Real toggles for Location, Camera, Microphone, and KDE Connect
 *   - Wi-Fi signal strength dynamic icon
 *   - MPRIS Media Player widget
 *   - Sub-views for Wi-Fi and Bluetooth
 */
Rectangle {
    id: root

    // Reference to mainItem holding state
    property var backend: mainItem

    property bool isDarkTheme: backend ? backend.isDarkTheme : true
    readonly property color accentColor: (backend && backend.effectiveAccentColor !== undefined) ? backend.effectiveAccentColor : ((Kirigami.Theme.highlightColor !== undefined && Kirigami.Theme.highlightColor.a > 0) ? Kirigami.Theme.highlightColor : "#3584e4")
    readonly property color accentTextColor: (backend && backend.effectiveAccentTextColor !== undefined) ? backend.effectiveAccentTextColor : ((Kirigami.Theme.highlightedTextColor !== undefined && Kirigami.Theme.highlightedTextColor.a > 0) ? Kirigami.Theme.highlightedTextColor : "#ffffff")
    property string activeView: "main" // "main" | "network" | "bluetooth" | "camera" | "kdeconnect" | "localsend" | "power" | "dnd" | "settings" | "volume" | "brightness"
    property bool volumeExpanded: false
    property bool isEditMode: false
    property bool isDraggingTile: false
    property string draggingKey: ""
    property real dragStartTileX: 0
    property real dragStartTileY: 0
    property real dragStartPointerX: 0
    property real dragStartPointerY: 0
    property int dropTargetIndex: -1
    property bool dropPreviewVisible: false
    property real dropPreviewX: 0
    property real dropPreviewY: 0
    property real dropPreviewW: 0
    property real dropPreviewH: 0
    property string dropPreviewShape: "pill"
    property var cachedPlacements: []
    property int edgeFlipDir: 0

    // =========================================================================
    // RESOLUTION & DPI RESPONSIVE SCALING ENGINE
    // Automatically adapts panel dimensions and layout across any resolution
    // (720p, 1080p, 2K/QHD, 4K/UHD, and Ultrawide displays)
    // =========================================================================
    readonly property real screenWidth: (Screen.width > 0) ? Screen.width : 1920
    readonly property real screenHeight: (Screen.height > 0) ? Screen.height : 1080
    readonly property real baseGridUnit: (Kirigami.Units && Kirigami.Units.gridUnit > 0) ? Kirigami.Units.gridUnit : 18

    // Multi-factor responsive resolution scale:
    // Normalizes geometry against standard 1080p reference, while honoring
    // 16:9 aspect-ratio clamping for ultrawide displays and Kirigami gridUnit scaling.
    // Boosted baseline factor (1.15) provides spacious, modern GNOME/macOS-grade
    // proportions out of the box on standard 1080p laptop/desktop screens.
    readonly property real resolutionScale: {
        var hScale = screenHeight / 1080.0
        // Use 16:9 equivalent width to prevent horizontal distortion on ultrawide monitors
        var wEquiv = Math.min(screenWidth, screenHeight * (16.0 / 9.0))
        var wScale = wEquiv / 1920.0
        var geomScale = (hScale * 0.65) + (wScale * 0.35)
        var unitScale = baseGridUnit / 18.0
        var effective = Math.max(unitScale, geomScale) * 1.15
        // Clamp scale factor between 0.88 (compact 720p displays) and 1.85 (4K UHD)
        return Math.max(0.88, Math.min(1.85, effective))
    }

    // Responsive panel width:
    // Base 400px scaled by resolution, bounded strictly to screen proportions
    readonly property int responsiveWidth: {
        var targetW = Math.round(400 * resolutionScale)
        var maxAllowedW = Math.round(screenWidth * (screenWidth < 700 ? 0.92 : 0.42))
        var minAllowedW = Math.min(Math.round(screenWidth * 0.88), 360)
        return Math.max(minAllowedW, Math.min(maxAllowedW, targetW))
    }

    // Max safe vertical height to guarantee popup never clips outside display
    readonly property real maxScreenSafeHeight: {
        return Math.max(280, screenHeight - 64)
    }

    // Responsive padding and spacing metrics
    readonly property int contentMargin: Math.round(15 * resolutionScale)
    readonly property int tileSpacing: Math.round(10 * resolutionScale)
    readonly property int panelCornerRadius: Math.round(24 * resolutionScale)

    onResponsiveWidthChanged: {
        updateTogglePages()
        syncWindowGeometry()
        restartBackgroundFixTimers()
    }

    Connections {
        target: backend ? backend : null
        function onEffectiveBlurEnabledChanged() {
            root.applyWindowMaskAndBlur()
        }
        function onEffectiveBackgroundOpacityChanged() {
            root.applyWindowMaskAndBlur()
        }
        function onEffectiveCardColorChanged() {
            root.applyWindowMaskAndBlur()
        }
    }

    Plasmoid.backgroundHints: PlasmaCore.Types.NoBackground
    Plasmoid.userBackgroundHints: PlasmaCore.Types.NoBackground

    property var _winHelperInstance: null
    property bool _winHelperAttempted: false

    function applyWindowMaskAndBlur() {
        var helper = root._winHelperInstance
        if (!helper && !root._winHelperAttempted) {
            root._winHelperAttempted = true
            var pluginUrl = Qt.resolvedUrl("./plugin").toString()
            try {
                root._winHelperInstance = Qt.createQmlObject(
                    'import "' + pluginUrl + '"; WindowHelper {}',
                    root,
                    "winHelperDynamic"
                )
                helper = root._winHelperInstance
            } catch (e1) {
                try {
                    root._winHelperInstance = Qt.createQmlObject(
                        'import GnomeQuickSettingsPlugin 1.0; WindowHelper {}',
                        root,
                        "winHelperDynamic"
                    )
                    helper = root._winHelperInstance
                } catch (e2) {
                    helper = null
                }
            }
        }

        if (helper) {
            var shouldBlur = backend ? backend.effectiveBlurEnabled : true
            try {
                helper.applyMask(root, root.panelCornerRadius, shouldBlur)
            } catch (e) {}
        }
    }

    function getCardBgSvgPath() {
        var p = ""
        if (backend && typeof backend.getScriptPath === "function") {
            var sPath = backend.getScriptPath("audio.sh")
            if (sPath) {
                p = sPath.replace(/\/scripts\/[^\/]+$/, "/assets/card_background.svg")
            }
        }
        if (!p || p === "") {
            p = Qt.resolvedUrl("../assets/card_background.svg").toString().replace(/^file:\/\//, "")
        }
        return p
    }

    // Safe tracking for hooked items to prevent modifying C++ QObject dynamic properties
    property var _hookedItemsRegistry: []

    function isHooked(obj, key) {
        if (!obj) return true
        for (var i = 0; i < root._hookedItemsRegistry.length; ++i) {
            var item = root._hookedItemsRegistry[i]
            if (item.obj === obj && item.key === key) return true
        }
        return false
    }

    function recordHook(obj, key) {
        if (!obj) return
        root._hookedItemsRegistry.push({ obj: obj, key: key })
    }

    // Configure Plasma dialog background with exact 24px curved mask and sync popup window geometry
    function makeItemFullyTransparent(item) {
        if (!item) return
        try {
            item.visible = false
            item.opacity = 0
            if (item.imagePath !== undefined) item.imagePath = ""
            if (item.prefix !== undefined) item.prefix = ""
            if (item.elementId !== undefined) item.elementId = ""
            if (!isHooked(item, "transparency")) {
                recordHook(item, "transparency")
                if (item.visibleChanged) {
                    item.visibleChanged.connect(function() {
                        if (item.visible) item.visible = false
                    })
                }
                if (item.opacityChanged) {
                    item.opacityChanged.connect(function() {
                        if (item.opacity !== 0) item.opacity = 0
                    })
                }
                if (item.imagePathChanged) {
                    item.imagePathChanged.connect(function() {
                        if (item.imagePath !== "") item.imagePath = ""
                    })
                }
                if (item.prefixChanged) {
                    item.prefixChanged.connect(function() {
                        if (item.prefix !== "") item.prefix = ""
                    })
                }
            }
            if (item.children) {
                for (var i = 0; i < item.children.length; ++i) {
                    makeItemFullyTransparent(item.children[i])
                }
            }
        } catch (e) {
        }
    }

    // Completely eliminate native Plasma dialog background, borders, and shadows
    function removePlasmaBackground() {
        var win = null
        try {
            if (Window.window) win = Window.window
        } catch (e) {}
        if (!win && root.Window && root.Window.window) {
            win = root.Window.window
        }

        var topItem = null
        var p = root.parent
        while (p) {
            topItem = p
            if (!win && p.Window && p.Window.window) {
                win = p.Window.window
            }
            try {
                if (p !== root && p.parent && p.parent.children) {
                    for (var k = 0; k < p.parent.children.length; ++k) {
                        var sib = p.parent.children[k]
                        if (sib !== p && sib !== root) {
                            makeItemFullyTransparent(sib)
                        }
                    }
                }
            } catch (e) {}
            p = p.parent
        }

        try {
            if (topItem && !isHooked(topItem, "children")) {
                recordHook(topItem, "children")
                if (topItem.childrenChanged) {
                    topItem.childrenChanged.connect(function() {
                        if (root && typeof root.removePlasmaBackground === "function") {
                            root.removePlasmaBackground()
                            root.restartBackgroundFixTimers()
                        }
                    })
                }
            }
        } catch (e) {}

        if (win) {
            try {
                win.borders = 0
                if (win.backgroundHints !== undefined && win.backgroundHints !== 0) {
                    win.backgroundHints = 0
                }
                if (win.color !== undefined) {
                    win.color = "transparent"
                }
            } catch (e) {}

            try {
                if (win.contentItem && !isHooked(win.contentItem, "children")) {
                    recordHook(win.contentItem, "children")
                    if (win.contentItem.childrenChanged) {
                        win.contentItem.childrenChanged.connect(function() {
                            if (root && typeof root.removePlasmaBackground === "function") {
                                root.removePlasmaBackground()
                                root.restartBackgroundFixTimers()
                            }
                        })
                    }
                }
                if (win.contentItem && win.contentItem.children) {
                    for (var m = win.contentItem.children.length - 1; m >= 0; --m) {
                        var wChild = win.contentItem.children[m]
                        if (wChild !== root.parent && wChild !== root && wChild !== topItem) {
                            var wcName = wChild.toString()
                            if (wcName.indexOf("Overlay") === -1) {
                                makeItemFullyTransparent(wChild)
                            }
                        }
                    }
                }
            } catch (err) {}

            try {
                if (!isHooked(win, "winSignals")) {
                    recordHook(win, "winSignals")
                    if (win.bordersChanged) {
                        win.bordersChanged.connect(function() {
                            if (win.borders !== 0) win.borders = 0
                        })
                    }
                    if (win.backgroundHintsChanged) {
                        win.backgroundHintsChanged.connect(function() {
                            if (win.backgroundHints !== 0) win.backgroundHints = 0
                        })
                    }
                    if (win.colorChanged) {
                        win.colorChanged.connect(function() {
                            if (win.color.toString() !== "#00000000") win.color = "transparent"
                        })
                    }
                    if (win.widthChanged) {
                        win.widthChanged.connect(function() {
                            if (root && typeof root.removePlasmaBackground === "function") {
                                root.removePlasmaBackground()
                                root.applyWindowMaskAndBlur()
                            }
                        })
                    }
                    if (win.heightChanged) {
                        win.heightChanged.connect(function() {
                            if (root && typeof root.removePlasmaBackground === "function") {
                                root.removePlasmaBackground()
                                root.applyWindowMaskAndBlur()
                            }
                        })
                    }
                }
            } catch (e) {}
        }

        // Make DialogBackground and all underlying FrameSvgItems 100% transparent
        try {
            if (topItem && topItem.children) {
                for (var i = topItem.children.length - 1; i >= 0; --i) {
                    var child = topItem.children[i]
                    if (child !== root.parent && child !== root) {
                        var cName = child.toString()
                        if (cName.indexOf("Overlay") === -1) {
                            makeItemFullyTransparent(child)
                        }
                    }
                }
            }
        } catch (e) {}

        // Align appletParent at (0, 0) and remove extra dimensions with persistent hooks
        if (root.parent) {
            try {
                root.parent.x = 0
                root.parent.y = 0
                root.parent.extraHeight = 0
                root.parent.extraWidth = 0
                if (!isHooked(root.parent, "dims")) {
                    recordHook(root.parent, "dims")
                    if (root.parent.extraHeightChanged) {
                        root.parent.extraHeightChanged.connect(function() {
                            if (root.parent.extraHeight !== 0) root.parent.extraHeight = 0
                        })
                    }
                    if (root.parent.extraWidthChanged) {
                        root.parent.extraWidthChanged.connect(function() {
                            if (root.parent.extraWidth !== 0) root.parent.extraWidth = 0
                        })
                    }
                    if (root.parent.xChanged) {
                        root.parent.xChanged.connect(function() {
                            if (root.parent.x !== 0) root.parent.x = 0
                        })
                    }
                    if (root.parent.yChanged) {
                        root.parent.yChanged.connect(function() {
                            if (root.parent.y !== 0) root.parent.y = 0
                        })
                    }
                }
            } catch (e) {}

            try {
                if (root.parent.children) {
                    for (var j = 0; j < root.parent.children.length; ++j) {
                        var pChild = root.parent.children[j]
                        if (pChild !== root) {
                            makeItemFullyTransparent(pChild)
                        }
                    }
                }
                if (!isHooked(root.parent, "children")) {
                    recordHook(root.parent, "children")
                    if (root.parent.childrenChanged) {
                        root.parent.childrenChanged.connect(function() {
                            if (root && typeof root.removePlasmaBackground === "function") {
                                root.removePlasmaBackground()
                                root.restartBackgroundFixTimers()
                            }
                        })
                    }
                }
            } catch (e) {}
        }

        root.applyWindowMaskAndBlur()
    }

    function syncWindowGeometry() {
        var win = null
        try {
            if (Window.window) win = Window.window
        } catch (e) {}
        if (!win && root.Window && root.Window.window) {
            win = root.Window.window
        }
        if (win) {
            try {
                win.width = root.responsiveWidth
                win.height = root.currentContentHeight
            } catch (e) {
                console.warn("Could not sync popup window geometry:", e)
            }
        }
        removePlasmaBackground()
        applyWindowMaskAndBlur()
    }

    function restartBackgroundFixTimers() {
        bgFixTimer.restart()
        bgMidFixTimer.restart()
        bgAnimFixTimer.restart()
        bgFinalFixTimer.restart()
        bgThemeFixTimer1.restart()
        bgThemeFixTimer2.restart()
    }

    function resetToFreshMainView() {
        if (powerOverlay) {
            powerOverlay.visible = false
        }
        if (typeof localsendActionOverlay !== "undefined" && localsendActionOverlay) {
            localsendActionOverlay.visible = false
        }
        if (typeof kdeconnectActionOverlay !== "undefined" && kdeconnectActionOverlay) {
            kdeconnectActionOverlay.visible = false
        }
        if (typeof togglesSwipeView !== "undefined" && togglesSwipeView) {
            togglesSwipeView.currentIndex = 0
        }
        root.isEditMode = false
        root.isDraggingTile = false
        root.draggingKey = ""
        root.dropTargetIndex = -1
        root.dropPreviewVisible = false
        root.volumeExpanded = false
        root.activeView = "main"
    }

    Component.onCompleted: {
        resetToFreshMainView()
        updateTogglePages()
        syncWindowGeometry()
        removePlasmaBackground()
        restartBackgroundFixTimers()
    }
    onWindowChanged: {
        syncWindowGeometry()
        removePlasmaBackground()
        restartBackgroundFixTimers()
    }
    onParentChanged: {
        syncWindowGeometry()
        removePlasmaBackground()
        restartBackgroundFixTimers()
    }
    onActiveViewChanged: {
        if (activeView !== "main") {
            root.isEditMode = false
        }
        if (powerOverlay) powerOverlay.visible = false
        if (typeof localsendActionOverlay !== "undefined" && localsendActionOverlay) localsendActionOverlay.visible = false
        if (typeof kdeconnectActionOverlay !== "undefined" && kdeconnectActionOverlay) kdeconnectActionOverlay.visible = false
        syncWindowGeometry()
        removePlasmaBackground()
        restartBackgroundFixTimers()
    }
    onIsDarkThemeChanged: {
        syncWindowGeometry()
        removePlasmaBackground()
        restartBackgroundFixTimers()
    }
    onVisibleChanged: {
        resetToFreshMainView()
        if (visible) {
            if (backend && typeof backend.updatePanelDetection === "function") {
                backend.updatePanelDetection()
            }
            applyWindowMaskAndBlur()
            syncWindowGeometry()
            removePlasmaBackground()
            restartBackgroundFixTimers()
        }
    }

    Connections {
        target: backend
        ignoreUnknownSignals: true
        function onExpandedChanged() {
            resetToFreshMainView()
            if (backend && backend.expanded) {
                root.removePlasmaBackground()
                root.syncWindowGeometry()
                root.restartBackgroundFixTimers()
            }
        }
    }

    Connections {
        target: Kirigami.Theme
        function onColorsChanged() {
            root.syncWindowGeometry()
            root.removePlasmaBackground()
            root.restartBackgroundFixTimers()
        }
    }

    Timer {
        id: bgFixTimer
        interval: 30
        repeat: false
        onTriggered: {
            root.syncWindowGeometry()
            root.removePlasmaBackground()
            root.applyWindowMaskAndBlur()
        }
    }

    Timer {
        id: bgMidFixTimer
        interval: 100
        repeat: false
        onTriggered: {
            root.syncWindowGeometry()
            root.removePlasmaBackground()
            root.applyWindowMaskAndBlur()
        }
    }

    Timer {
        id: bgAnimFixTimer
        interval: 250
        repeat: false
        onTriggered: {
            root.syncWindowGeometry()
            root.removePlasmaBackground()
            root.applyWindowMaskAndBlur()
        }
    }

    Timer {
        id: bgFinalFixTimer
        interval: 500
        repeat: false
        onTriggered: {
            root.syncWindowGeometry()
            root.removePlasmaBackground()
            root.applyWindowMaskAndBlur()
        }
    }

    Timer {
        id: bgThemeFixTimer1
        interval: 850
        repeat: false
        onTriggered: {
            root.syncWindowGeometry()
            root.removePlasmaBackground()
            root.applyWindowMaskAndBlur()
        }
    }

    Timer {
        id: bgThemeFixTimer2
        interval: 1500
        repeat: false
        onTriggered: {
            root.syncWindowGeometry()
            root.removePlasmaBackground()
            root.applyWindowMaskAndBlur()
        }
    }

    // Dynamic Height Calculation & Per-Toggle Mixed Full/Half Grid Layout
    readonly property int maxRowsPerPage: (backend && backend.toggleRowsPerPage) ? Math.max(3, Math.min(8, backend.toggleRowsPerPage)) : 4
    readonly property string toggleShape: (backend && backend.toggleShape) ? backend.toggleShape : "pill"
    readonly property string tileShapesJson: (backend && backend.tileShapes) ? backend.tileShapes : "{}"

    function getTileShape(k) {
        if (backend && typeof backend.getTileShape === "function") {
            return backend.getTileShape(k)
        }
        return (root.toggleShape && root.toggleShape !== "pill") ? "circle" : "pill"
    }

    function getTileSpan(k) {
        return (getTileShape(k) === "circle") ? 1 : 2
    }

    readonly property int capsuleTileHeight: (backend && backend.tileIconSize) ? Math.max(56, backend.tileIconSize + 36) : Math.round(56 * root.resolutionScale)
    readonly property real effectiveColumnSpacing: root.tileSpacing

    readonly property int halfUnitWidth: {
        var availWidth = (typeof togglesSwipeView !== "undefined" && togglesSwipeView && togglesSwipeView.width > 0)
            ? togglesSwipeView.width
            : (root.responsiveWidth - (root.contentMargin * 2))
        var totalGaps = root.tileSpacing * 3
        return Math.max(44, Math.floor((availWidth - totalGaps - 0.5) / 4))
    }

    readonly property int fullUnitWidth: root.halfUnitWidth * 2 + root.tileSpacing

    function tileWidthForKey(k) {
        return (getTileSpan(k) === 1) ? root.halfUnitWidth : root.fullUnitWidth
    }

    function tileHeight() {
        return capsuleTileHeight
    }

    // Compute exact mixed-size 4-unit-per-row placements across pages
    function computePackedLayout(keys, shapesOverride) {
        var maxRows = root.maxRowsPerPage
        var halfW = root.halfUnitWidth
        var fullW = root.fullUnitWidth
        var gap = root.tileSpacing
        var tileH = root.capsuleTileHeight

        var page = 0
        var row = 0
        var col = 0
        var placements = []
        var pageRows = [0]

        for (var i = 0; i < keys.length; ++i) {
            var k = keys[i]
            var shape = (shapesOverride && shapesOverride[k]) ? shapesOverride[k] : root.getTileShape(k)
            var span = (shape === "circle") ? 1 : 2

            if (col + span > 4) {
                row++
                col = 0
                if (row >= maxRows) {
                    page++
                    row = 0
                    col = 0
                }
            }

            while (pageRows.length <= page) pageRows.push(0)
            if (row + 1 > pageRows[page]) pageRows[page] = row + 1

            var w = (span === 1) ? halfW : fullW
            placements.push({
                key: k,
                activeIndex: i,
                page: page,
                row: row,
                col: col,
                span: span,
                shape: shape,
                x: col * (halfW + gap),
                y: row * (tileH + gap),
                width: w,
                height: tileH
            })

            col += span
            if (col >= 4) {
                row++
                col = 0
                if (row >= maxRows && i < keys.length - 1) {
                    page++
                    row = 0
                    col = 0
                }
            }
        }

        var totalPages = Math.max(1, Math.min(4, pageRows.length))
        var rowsOnFirst = (keys.length === 0) ? 0 : Math.max(1, pageRows[0])
        return {
            placements: placements,
            pageCount: totalPages,
            pageRows: pageRows,
            visibleRows: (totalPages > 1) ? maxRows : rowsOnFirst
        }
    }

    // Reactive layout summary (depends on activeTileKeys, shapes, maxRowsPerPage, responsiveWidth)
    readonly property var layoutMetrics: {
        // Explicit reactive references
        var _keys = root.activeTileKeys
        var _shapes = root.tileShapesJson
        var _legacy = root.toggleShape
        var _rows = root.maxRowsPerPage
        var _w = root.responsiveWidth
        return root.computePackedLayout(_keys, null)
    }

    readonly property int togglePageCount: layoutMetrics ? layoutMetrics.pageCount : 1
    readonly property int visibleRowsOnPage: layoutMetrics ? layoutMetrics.visibleRows : 0

    onMaxRowsPerPageChanged: updateTogglePages()
    onTogglePageCountChanged: updateTogglePages()
    onToggleShapeChanged: updateTogglePages()
    onTileShapesJsonChanged: updateTogglePages()
    onLayoutMetricsChanged: updateTogglePages()

    readonly property real mainCalculatedHeight: {
        var tileH = root.tileHeight()
        var togglesH = visibleRowsOnPage > 0 ? (visibleRowsOnPage * tileH + Math.max(0, visibleRowsOnPage - 1) * root.tileSpacing) : 0
        var dotsH = (togglePageCount > 1) ? Math.round(18 * root.resolutionScale) : 0
        var hasMedia = (backend && backend.mediaTitle && backend.mediaTitle !== "")
        var mediaH = hasMedia ? (root.contentMargin + Math.round(74 * root.resolutionScale)) : 0
        var topBarH = Math.round(38 * root.resolutionScale)
        var slidersH = Math.round(58 * root.resolutionScale)
        var exactH = topBarH + root.contentMargin + slidersH + (visibleRowsOnPage > 0 ? (root.contentMargin + togglesH) : 0) + dotsH + mediaH + (root.contentMargin * 2)
        if (mainCol && mainCol.implicitHeight > 0) {
            return Math.max(180, Math.min(Math.max(exactH, mainCol.implicitHeight + (root.contentMargin * 2)), root.maxScreenSafeHeight))
        }
        return Math.max(180, Math.min(exactH, root.maxScreenSafeHeight))
    }

    readonly property real currentContentHeight: {
        var rawH = 0
        if (root.activeView === "main") {
            rawH = mainCalculatedHeight
        } else if (root.activeView === "power" || root.activeView === "hotspot") {
            rawH = Math.round(360 * root.resolutionScale)
        } else if (root.activeView === "dnd") {
            rawH = (backend && backend.dndEnabled) ? Math.round(440 * root.resolutionScale) : Math.round(360 * root.resolutionScale)
        } else if (root.activeView === "camera" || root.activeView === "microphone" || root.activeView === "location") {
            rawH = Math.round(400 * root.resolutionScale)
        } else if (root.activeView === "settings") {
            rawH = Math.round(540 * root.resolutionScale)
        } else if (root.activeView === "volume") {
            rawH = Math.round(520 * root.resolutionScale)
        } else if (root.activeView === "brightness") {
            rawH = (backend && backend.displayColorProfile !== "None" && backend.displayColorProfile !== "sRGB")
                ? Math.round(330 * root.resolutionScale)
                : Math.round(270 * root.resolutionScale)
        } else {
            rawH = Math.round(500 * root.resolutionScale) // network, bluetooth, kdeconnect, localsend
        }
        return Math.max(200, Math.min(rawH, root.maxScreenSafeHeight))
    }

    onCurrentContentHeightChanged: {
        syncWindowGeometry()
        removePlasmaBackground()
        applyWindowMaskAndBlur()
        restartBackgroundFixTimers()
    }

    function isTileEnabled(k) {
        if (!backend) return true
        switch (k) {
        case "wifi": return backend.tileShowWifi
        case "bluetooth": return backend.tileShowBluetooth
        case "location": return backend.tileShowLocation
        case "mic": return backend.tileShowMic
        case "camera": return backend.tileShowCamera
        case "kdeconnect": return (backend ? backend.tileShowKdeConnect : true) && Boolean(backend && backend.hasKdeConnect)
        case "localsend": return (backend ? backend.tileShowSendLocal : true) && Boolean(backend && backend.localsendInstalled)
        case "dark": return backend.tileShowDarkTheme
        case "night": return backend.tileShowNightLight
        case "airplane": return backend.tileShowAirplane
        case "dnd": return backend.tileShowDnd
        case "hotspot": return backend.tileShowHotspot
        case "power": return backend.tileShowPowerSaver
        default: return true
        }
    }

    readonly property var orderedTileKeys: {
        var str = (backend && backend.tilesOrder && backend.tilesOrder.length > 0) ? backend.tilesOrder : "wifi,bluetooth,location,mic,camera,kdeconnect,localsend,dark,night,airplane,dnd,hotspot,power"
        var parts = str.split(",")
        var res = []
        var valid = allToggleKeys
        for (var i = 0; i < parts.length; ++i) {
            var k = parts[i].trim()
            if (valid.indexOf(k) !== -1 && res.indexOf(k) === -1) {
                res.push(k)
            }
        }
        for (var j = 0; j < valid.length; ++j) {
            if (res.indexOf(valid[j]) === -1) {
                res.push(valid[j])
            }
        }
        return res
    }

    // Track active toggles in customized order to calculate rows & pages
    readonly property var activeTileKeys: {
        var list = []
        var order = orderedTileKeys
        for (var i = 0; i < order.length; ++i) {
            var k = order[i]
            if (isTileEnabled(k)) {
                list.push(k)
            }
        }
        return list
    }

    onActiveTileKeysChanged: {
        updateTogglePages()
    }

    // Auto-arrange all toggles AFTER fixedIdx based on their sizes (Full=2, Half=1)
    function autoArrangeAfterIndex(activeKeysList, fixedIdx, shapesOverride) {
        if (!activeKeysList || activeKeysList.length <= 1) return activeKeysList ? activeKeysList.slice() : []
        var p = Math.max(0, Math.min(activeKeysList.length - 1, fixedIdx))

        function spanOf(k) {
            if (shapesOverride && shapesOverride[k]) {
                return (shapesOverride[k] === "circle") ? 1 : 2
            }
            return root.getTileSpan(k)
        }

        // 1. Place prefix 0..p as-is and compute remaining slots in the row ending at p
        var col = 0
        for (var i = 0; i <= p; ++i) {
            var s = spanOf(activeKeysList[i])
            if (col + s > 4) {
                col = 0
            }
            col += s
            if (col >= 4) {
                col = 0
            }
        }
        var rem = (col === 0) ? 4 : (4 - col)

        // 2. Pack tail toggles (p+1..end) greedily by size into remaining row slots
        var result = activeKeysList.slice(0, p + 1)
        var remaining = activeKeysList.slice(p + 1)

        while (remaining.length > 0) {
            var chosenIdx = -1
            for (var j = 0; j < remaining.length; ++j) {
                if (spanOf(remaining[j]) <= rem) {
                    chosenIdx = j
                    break
                }
            }
            if (chosenIdx === -1) {
                rem = 4
                chosenIdx = 0
            }
            var picked = remaining.splice(chosenIdx, 1)[0]
            result.push(picked)
            rem -= spanOf(picked)
            if (rem <= 0) {
                rem = 4
            }
        }
        return result
    }

    function mergeWithDisabledKeys(arrangedActiveKeys) {
        var currentFull = root.orderedTileKeys.slice()
        var finalOrder = arrangedActiveKeys.slice()
        for (var i = 0; i < currentFull.length; ++i) {
            var k = currentFull[i]
            if (finalOrder.indexOf(k) === -1) {
                finalOrder.push(k)
            }
        }
        return finalOrder
    }

    function buildExplicitShapesMap(activeList) {
        var existing = backend ? backend.getTileShapesMap() : {}
        var clean = {}
        for (var i = 0; i < activeList.length; ++i) {
            clean[activeList[i]] = root.getTileShape(activeList[i])
        }
        for (var ek in existing) {
            if (ek !== "_default" && Object.prototype.hasOwnProperty.call(existing, ek) && clean[ek] === undefined) {
                clean[ek] = existing[ek]
            }
        }
        return clean
    }

    function handleTileShapeToggle(key) {
        if (!backend || !key) return
        var active = root.activeTileKeys.slice()
        var newShapes = root.buildExplicitShapesMap(active)
        newShapes[key] = (newShapes[key] === "circle") ? "pill" : "circle"

        var idx = active.indexOf(key)
        var arranged = root.autoArrangeAfterIndex(active, idx >= 0 ? idx : 0, newShapes)
        var fullOrder = root.mergeWithDisabledKeys(arranged)
        backend.saveTilesLayout(fullOrder, newShapes)
    }

    function getPageFlow(pageIdx) {
        if (pageIdx === 0 && typeof page1Flow !== "undefined") return page1Flow
        if (pageIdx === 1 && typeof page2Flow !== "undefined") return page2Flow
        if (pageIdx === 2 && typeof page3Flow !== "undefined") return page3Flow
        if (pageIdx >= 3 && typeof page4Flow !== "undefined") return page4Flow
        return typeof page1Flow !== "undefined" ? page1Flow : null
    }

    Timer {
        id: edgeFlipTimer
        interval: 450
        repeat: false
        onTriggered: {
            if (!root.isDraggingTile || root.edgeFlipDir === 0 || typeof togglesSwipeView === "undefined" || !togglesSwipeView) return
            var nextPage = togglesSwipeView.currentIndex + root.edgeFlipDir
            if (nextPage >= 0 && nextPage < root.togglePageCount) {
                var t = root.getToggleByKey(root.draggingKey)
                var oldFlow = t ? t.parent : null
                togglesSwipeView.currentIndex = nextPage
                var newFlow = root.getPageFlow(nextPage)
                if (t && newFlow && oldFlow !== newFlow) {
                    var scenePt = oldFlow ? oldFlow.mapToItem(null, t.x, t.y) : Qt.point(0, 0)
                    t.parent = newFlow
                    var localTilePt = newFlow.mapFromItem(null, scenePt.x, scenePt.y)
                    t.x = localTilePt.x
                    t.y = localTilePt.y
                    t.z = 500
                    root.dragStartTileX = t.x
                    root.dragStartTileY = t.y
                    // Adjust pointer baseline relative to current cursor via delta
                    root.dragStartPointerX = t.x + (root.dragStartPointerX - (oldFlow ? 0 : 0))
                    // Actually use last known scene coords cleanly:
                    if (root._lastDragSceneX >= 0) {
                        var lp = newFlow.mapFromItem(null, root._lastDragSceneX, root._lastDragSceneY)
                        root.dragStartPointerX = lp.x
                        root.dragStartPointerY = lp.y
                        root.updateDropPreviewForTile(t, root._lastDragSceneX, root._lastDragSceneY)
                    }
                }
            }
            root.edgeFlipDir = 0
        }
    }

    property real _lastDragSceneX: -1
    property real _lastDragSceneY: -1

    function checkEdgePageFlip(sceneX) {
        if (!root.isDraggingTile || root.togglePageCount <= 1 || typeof togglesContainer === "undefined" || !togglesContainer) return
        var pt = togglesContainer.mapFromItem(null, sceneX, 0)
        var dir = 0
        if (pt.x < 18 && togglesSwipeView.currentIndex > 0) dir = -1
        else if (pt.x > togglesContainer.width - 18 && togglesSwipeView.currentIndex < root.togglePageCount - 1) dir = 1

        if (dir !== 0) {
            if (root.edgeFlipDir !== dir) {
                root.edgeFlipDir = dir
                edgeFlipTimer.restart()
            }
        } else {
            root.edgeFlipDir = 0
            edgeFlipTimer.stop()
        }
    }

    function updateDropPreviewForTile(t, sceneX, sceneY) {
        if (!t || !t.parent || typeof togglesSwipeView === "undefined" || !togglesSwipeView) return
        var curPage = togglesSwipeView.currentIndex
        var curFlow = root.getPageFlow(curPage)
        if (!curFlow) return

        var cx = t.x + t.width / 2
        var cy = t.y + t.height / 2

        var pagePlacements = []
        var placements = root.cachedPlacements || []
        for (var i = 0; i < placements.length; ++i) {
            if (placements[i].page === curPage) {
                pagePlacements.push(placements[i])
            }
        }

        var chosenActiveIdx = -1
        if (pagePlacements.length > 0) {
            // 1. Direct bounding hit check
            for (var h = 0; h < pagePlacements.length; ++h) {
                var hp = pagePlacements[h]
                if (cx >= hp.x && cx <= hp.x + hp.width && cy >= hp.y && cy <= hp.y + hp.height) {
                    chosenActiveIdx = hp.activeIndex
                    break
                }
            }
            // 2. Closest center fallback
            if (chosenActiveIdx === -1) {
                var bestDist = 1e9
                for (var d = 0; d < pagePlacements.length; ++d) {
                    var dp = pagePlacements[d]
                    var ddx = cx - (dp.x + dp.width / 2)
                    var ddy = cy - (dp.y + dp.height / 2)
                    var dist = ddx * ddx + ddy * ddy
                    if (dist < bestDist) {
                        bestDist = dist
                        chosenActiveIdx = dp.activeIndex
                    }
                }
            }
        } else {
            // Empty or spilled page -> end of active list
            chosenActiveIdx = Math.max(0, root.activeTileKeys.length - 1)
        }

        if (chosenActiveIdx < 0) return

        var active = root.activeTileKeys.slice()
        var curIdx = active.indexOf(root.draggingKey)
        if (curIdx === -1) return

        active.splice(curIdx, 1)
        var insIdx = Math.max(0, Math.min(active.length, chosenActiveIdx))
        active.splice(insIdx, 0, root.draggingKey)

        var arranged = root.autoArrangeAfterIndex(active, insIdx, null)
        var previewLayout = root.computePackedLayout(arranged, null)

        root.dropTargetIndex = insIdx
        for (var p = 0; p < previewLayout.placements.length; ++p) {
            var pl = previewLayout.placements[p]
            if (pl.key === root.draggingKey) {
                var previewFlow = root.getPageFlow(pl.page)
                if (typeof dropPreviewRect !== "undefined" && dropPreviewRect && previewFlow) {
                    dropPreviewRect.parent = previewFlow
                    root.dropPreviewX = pl.x
                    root.dropPreviewY = pl.y
                    root.dropPreviewW = pl.width
                    root.dropPreviewH = pl.height
                    root.dropPreviewShape = pl.shape
                    root.dropPreviewVisible = (pl.page === curPage)
                }
                break
            }
        }
    }

    function handleTileDragStarted(key, sceneX, sceneY) {
        var t = getToggleByKey(key)
        if (!t || !t.parent) return
        root.isDraggingTile = true
        root.draggingKey = key
        root._lastDragSceneX = sceneX
        root._lastDragSceneY = sceneY
        t.z = 500
        root.dragStartTileX = t.x
        root.dragStartTileY = t.y
        var localPt = t.parent.mapFromItem(null, sceneX, sceneY)
        root.dragStartPointerX = localPt.x
        root.dragStartPointerY = localPt.y
        root.updateDropPreviewForTile(t, sceneX, sceneY)
    }

    function handleTileDragMoved(key, sceneX, sceneY) {
        var t = getToggleByKey(key)
        if (!t || !t.parent || root.draggingKey !== key) return
        root._lastDragSceneX = sceneX
        root._lastDragSceneY = sceneY
        var localPt = t.parent.mapFromItem(null, sceneX, sceneY)
        var newX = root.dragStartTileX + (localPt.x - root.dragStartPointerX)
        var newY = root.dragStartTileY + (localPt.y - root.dragStartPointerY)
        t.x = Math.max(-16, Math.min(t.parent.width - t.width + 16, newX))
        t.y = Math.max(-16, Math.min(t.parent.height - t.height + 16, newY))
        root.updateDropPreviewForTile(t, sceneX, sceneY)
        root.checkEdgePageFlip(sceneX)
    }

    function handleTileDragEnded(key, sceneX, sceneY) {
        edgeFlipTimer.stop()
        root.edgeFlipDir = 0
        root._lastDragSceneX = -1
        root._lastDragSceneY = -1
        var t = getToggleByKey(key)
        if (t) t.z = 1
        root.isDraggingTile = false
        var targetIdx = root.dropTargetIndex
        root.dropTargetIndex = -1
        root.dropPreviewVisible = false
        root.draggingKey = ""

        if (sceneX >= 0 && targetIdx >= 0 && backend) {
            var active = root.activeTileKeys.slice()
            var curIdx = active.indexOf(key)
            if (curIdx !== -1 && curIdx !== targetIdx) {
                active.splice(curIdx, 1)
                var insIdx = Math.max(0, Math.min(active.length, targetIdx))
                active.splice(insIdx, 0, key)
                var arranged = root.autoArrangeAfterIndex(active, insIdx, null)
                var fullOrder = root.mergeWithDisabledKeys(arranged)
                var cleanShapes = root.buildExplicitShapesMap(arranged)
                backend.saveTilesLayout(fullOrder, cleanShapes)
                return
            }
        }
        root.updateTogglePages()
    }

    function getToggleByKey(k) {
        switch (k) {
        case "wifi": return toggleWifi
        case "bluetooth": return toggleBt
        case "location": return toggleLocation
        case "mic": return toggleMic
        case "camera": return toggleCamera
        case "kdeconnect": return toggleKde
        case "localsend": return toggleLocalSend
        case "dark": return toggleDark
        case "night": return toggleNight
        case "airplane": return toggleAir
        case "dnd": return toggleDnd
        case "hotspot": return toggleHotspot
        case "power": return togglePower
        default: return null
        }
    }

    readonly property var allToggleKeys: ["wifi", "bluetooth", "location", "mic", "camera", "kdeconnect", "localsend", "dark", "night", "airplane", "dnd", "hotspot", "power"]

    function syncSwipePages() {
        if (typeof togglesSwipeView === "undefined" || !togglesSwipeView || typeof page2Item === "undefined" || typeof page3Item === "undefined" || typeof page4Item === "undefined" || typeof hiddenPagesContainer === "undefined") return
        var count = root.togglePageCount // 1..4

        // Page 2
        var hasPage2 = (togglesSwipeView.count >= 2 && togglesSwipeView.itemAt(1) === page2Item)
        if (count >= 2) {
            if (!hasPage2) togglesSwipeView.addItem(page2Item)
        } else if (hasPage2) {
            var p2 = togglesSwipeView.takeItem(1)
            if (p2) p2.parent = hiddenPagesContainer
        }

        // Page 3
        var hasPage3 = (togglesSwipeView.count >= 3 && togglesSwipeView.itemAt(2) === page3Item)
        if (count >= 3) {
            if (!hasPage3) togglesSwipeView.addItem(page3Item)
        } else if (hasPage3) {
            var p3 = togglesSwipeView.takeItem(2)
            if (p3) p3.parent = hiddenPagesContainer
        }

        // Page 4
        var hasPage4 = (togglesSwipeView.count >= 4 && togglesSwipeView.itemAt(3) === page4Item)
        if (count >= 4) {
            if (!hasPage4) togglesSwipeView.addItem(page4Item)
        } else if (hasPage4) {
            var p4 = togglesSwipeView.takeItem(3)
            if (p4) p4.parent = hiddenPagesContainer
        }
    }

    function updateTogglePages() {
        if (typeof page1Flow === "undefined" || !page1Flow || typeof hiddenTogglesContainer === "undefined" || !hiddenTogglesContainer) {
            return
        }
        var layout = root.computePackedLayout(root.activeTileKeys, null)
        root.cachedPlacements = layout.placements
        syncSwipePages()

        var placedMap = {}
        for (var i = 0; i < layout.placements.length; ++i) {
            var p = layout.placements[i]
            placedMap[p.key] = p
        }

        // Hide inactive toggles into hiddenTogglesContainer
        for (var a = 0; a < allToggleKeys.length; ++a) {
            var key = allToggleKeys[a]
            var item = getToggleByKey(key)
            if (item && !placedMap[key]) {
                item.visible = false
                if (item.parent !== hiddenTogglesContainer) {
                    item.parent = hiddenTogglesContainer
                }
            }
        }

        // Position active toggles into target pages (only reparent if page changed so animations stay smooth)
        for (var b = 0; b < layout.placements.length; ++b) {
            var pl = layout.placements[b]
            var t = getToggleByKey(pl.key)
            if (t) {
                var targetParent = getPageFlow(pl.page)
                if (targetParent && t.parent !== targetParent) {
                    t.parent = targetParent
                }
                t.visible = true
                if (!(root.isDraggingTile && root.draggingKey === pl.key)) {
                    t.x = pl.x
                    t.y = pl.y
                    t.width = pl.width
                    t.height = pl.height
                    t.z = 1
                }
            }
        }

        if (typeof togglesSwipeView !== "undefined" && togglesSwipeView && togglesSwipeView.currentIndex >= root.togglePageCount) {
            togglesSwipeView.currentIndex = Math.max(0, root.togglePageCount - 1)
        }
    }

    Layout.preferredWidth: root.responsiveWidth
    Layout.preferredHeight: root.currentContentHeight
    Layout.minimumWidth: root.responsiveWidth
    Layout.maximumWidth: root.responsiveWidth
    Layout.minimumHeight: root.currentContentHeight
    Layout.maximumHeight: root.currentContentHeight

    implicitWidth: root.responsiveWidth
    implicitHeight: root.currentContentHeight
    width: root.responsiveWidth
    height: root.currentContentHeight
    radius: root.panelCornerRadius

    antialiasing: true
    smooth: true

    // Dynamic GNOME glassmorphic surface following attached panel
    color: backend ? backend.effectiveCardColor : (isDarkTheme ? "#1e1e24" : "#f0f2f5")
    border.color: isDarkTheme
                  ? Qt.rgba(255, 255, 255, (backend && backend.effectiveBackgroundOpacity < 0.95) ? 0.14 : 0.08)
                  : Qt.rgba(0, 0, 0, (backend && backend.effectiveBackgroundOpacity < 0.95) ? 0.12 : 0.08)
    border.width: 1

    clip: true



    // Main Quick Settings View
    Item {
        id: mainViewContainer
        anchors.fill: parent
        visible: root.activeView === "main"

        ScrollView {
            id: mainScroll
            anchors.fill: parent
            anchors.margins: root.contentMargin
            clip: true
            contentWidth: availableWidth
            ScrollBar.horizontal.policy: ScrollBar.AlwaysOff
            ScrollBar.vertical.policy: ScrollBar.AsNeeded

            ColumnLayout {
                id: mainCol
                width: mainScroll.availableWidth
                spacing: root.contentMargin

                // 1. Top Bar: User Profile (Avatar + Name & Role) + Battery + Action Icons
                RowLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(8 * root.resolutionScale)

                    // User Profile Card (Circular Profile Pic + Name & Role, clicks to open User Management)
                    Rectangle {
                        id: userProfileCard
                        implicitHeight: Math.round(36 * root.resolutionScale)
                        implicitWidth: userProfileRow.implicitWidth + Math.round(8 * root.resolutionScale)
                        Layout.maximumWidth: Math.round(165 * root.resolutionScale)
                        radius: implicitHeight / 2
                        color: userProfileMouse.containsMouse ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)) : "transparent"

                        Behavior on color {
                            ColorAnimation { duration: 150 }
                        }

                        RowLayout {
                            id: userProfileRow
                            anchors.verticalCenter: parent.verticalCenter
                            anchors.left: parent.left
                            anchors.leftMargin: 2
                            anchors.right: parent.right
                            anchors.rightMargin: Math.round(6 * root.resolutionScale)
                            spacing: Math.round(8 * root.resolutionScale)

                            // Circular Profile Pic
                            Rectangle {
                                id: userProfileAvatar
                                width: Math.round(32 * root.resolutionScale)
                                height: Math.round(32 * root.resolutionScale)
                                radius: width / 2
                                color: root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05)
                                border.width: 1.5
                                border.color: userProfileMouse.containsMouse ? (root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.4) : Qt.rgba(0, 0, 0, 0.28)) : (root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.18) : Qt.rgba(0, 0, 0, 0.12))

                                Behavior on border.color {
                                    ColorAnimation { duration: 150 }
                                }

                                Item {
                                    id: avatarContainer
                                    anchors.fill: parent
                                    anchors.margins: 2

                                    // Fallback user icon circle when no avatar image or loading
                                    Rectangle {
                                        anchors.fill: parent
                                        radius: width / 2
                                        color: root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)
                                        visible: !avatarEffect.visible

                                        Kirigami.Icon {
                                            anchors.centerIn: parent
                                            width: Math.max(14, Math.round(16 * root.resolutionScale))
                                            height: Math.max(14, Math.round(16 * root.resolutionScale))
                                            source: "user-identity"
                                            isMask: true
                                            color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                                        }
                                    }

                                    // Hidden source image
                                    Image {
                                        id: avatarImg
                                        anchors.fill: parent
                                        source: (backend && backend.userAvatarPath && backend.userAvatarPath !== "") ? ("file://" + backend.userAvatarPath) : undefined
                                        fillMode: Image.PreserveAspectCrop
                                        visible: false
                                        cache: false
                                    }

                                    // Circular mask
                                    Rectangle {
                                        id: maskCircle
                                        anchors.fill: parent
                                        radius: width / 2
                                        color: "black"
                                        visible: false
                                        layer.enabled: true
                                    }

                                    // Masked circular avatar
                                    MultiEffect {
                                        id: avatarEffect
                                        anchors.fill: parent
                                        source: (avatarImg.status === Image.Ready && avatarImg.source != "") ? avatarImg : null
                                        maskEnabled: (avatarImg.status === Image.Ready && avatarImg.source != "")
                                        maskSource: (avatarImg.status === Image.Ready && avatarImg.source != "") ? maskCircle : null
                                        visible: avatarImg.status === Image.Ready && avatarImg.source != ""
                                    }
                                }
                            }

                            // User Name & Role text
                            ColumnLayout {
                                Layout.fillWidth: true
                                Layout.alignment: Qt.AlignVCenter
                                spacing: 1

                                Text {
                                    Layout.fillWidth: true
                                    text: (backend && backend.userRealName && backend.userRealName !== "") ? backend.userRealName : (backend ? backend.userName : "User")
                                    font.pixelSize: Math.max(11, Math.round(12 * root.resolutionScale))
                                    font.weight: Font.DemiBold
                                    color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                                    elide: Text.ElideRight
                                }

                                Text {
                                    Layout.fillWidth: true
                                    text: (backend && backend.userRole && backend.userRole !== "") ? backend.userRole : "Administrator"
                                    font.pixelSize: Math.max(9, Math.round(10 * root.resolutionScale))
                                    color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.55) : Qt.rgba(0, 0, 0, 0.55)
                                    elide: Text.ElideRight
                                }
                            }
                        }

                        MouseArea {
                            id: userProfileMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (backend && backend.openUserManagement) {
                                    backend.openUserManagement()
                                }
                            }
                        }

                        ToolTip.visible: userProfileMouse.containsMouse
                        ToolTip.delay: 400
                        ToolTip.text: (backend && backend.userRealName && backend.userRealName !== "") ? (backend.userRealName + " (" + (backend.userRole || "Administrator") + ") — " + i18n("Manage User Account")) : i18n("Manage User Account")
                    }

                    Item {
                        Layout.fillWidth: true
                    }

                    // Battery Capsule (Click to toggle battery percentage on panel)
                    Rectangle {
                        implicitWidth: batRow.implicitWidth + Math.round(14 * root.resolutionScale)
                        implicitHeight: Math.round(28 * root.resolutionScale)
                        radius: implicitHeight / 2
                        color: batMouse.containsMouse ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.18) : Qt.rgba(0, 0, 0, 0.12)) : (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.07))

                        RowLayout {
                            id: batRow
                            anchors.centerIn: parent
                            spacing: 4

                            Kirigami.Icon {
                                implicitWidth: Math.max(14, Math.round(16 * root.resolutionScale))
                                implicitHeight: Math.max(14, Math.round(16 * root.resolutionScale))
                                source: backend ? backend.batteryIconName : "battery-080"
                                fallback: (backend && backend.batteryCharging) ? Qt.resolvedUrl("../icons/battery-charging-symbolic.svg") : Qt.resolvedUrl("../icons/battery-symbolic.svg")
                                isMask: true
                                color: (backend && backend.batteryLevel <= 20 && !backend.batteryCharging) ? "#e74c3c" : (root.isDarkTheme ? "#ffffff" : "#1a1a1a")
                                Layout.alignment: Qt.AlignVCenter
                            }
                            Text {
                                text: (backend ? backend.batteryLevel : 85) + "%"
                                font.pixelSize: Math.max(10, Math.round(11 * root.resolutionScale))
                                font.weight: Font.Medium
                                color: (backend && backend.batteryLevel <= 20 && !backend.batteryCharging) ? "#e74c3c" : (root.isDarkTheme ? "#ffffff" : "#1a1a1a")
                            }
                        }

                        MouseArea {
                            id: batMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (backend && backend.toggleBatteryPercent) {
                                    backend.toggleBatteryPercent()
                                }
                            }
                        }
                    }

                    // Edit Quick Settings Layout Button (next to Battery)
                    Rectangle {
                        id: editLayoutBtnRect
                        width: Math.round(32 * root.resolutionScale)
                        height: Math.round(32 * root.resolutionScale)
                        radius: width / 2
                        color: root.isEditMode
                               ? root.accentColor
                               : (editLayoutMouse.containsMouse ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0, 0, 0, 0.1)) : "transparent")

                        Behavior on color { ColorAnimation { duration: 150 } }

                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: Math.max(14, Math.round(16 * root.resolutionScale))
                            height: Math.max(14, Math.round(16 * root.resolutionScale))
                            source: root.isEditMode ? "emblem-ok-symbolic" : "document-edit-symbolic"
                            fallback: root.isEditMode ? Qt.resolvedUrl("../icons/emblem-ok-symbolic.svg") : "configure-symbolic"
                            isMask: true
                            color: root.isEditMode
                                   ? root.accentTextColor
                                   : (root.isDarkTheme ? "#ffffff" : "#1a1a1a")
                        }

                        MouseArea {
                            id: editLayoutMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                root.isEditMode = !root.isEditMode
                            }
                        }

                        ToolTip.visible: editLayoutMouse.containsMouse
                        ToolTip.delay: 400
                        ToolTip.text: root.isEditMode ? i18n("Done editing toggles") : i18n("Edit toggle position & size")
                    }

                    // Settings Launcher Button (Opens System Settings)
                    Rectangle {
                        width: Math.round(32 * root.resolutionScale)
                        height: Math.round(32 * root.resolutionScale)
                        radius: width / 2
                        color: settingsMouse.containsMouse ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0, 0, 0, 0.1)) : "transparent"

                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: Math.max(14, Math.round(16 * root.resolutionScale))
                            height: Math.max(14, Math.round(16 * root.resolutionScale))
                            source: "settings-configure-symbolic"
                            isMask: true
                            color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                        }
                        MouseArea {
                            id: settingsMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                if (backend && backend.openSystemSettings) {
                                    backend.openSystemSettings()
                                }
                            }
                        }

                        ToolTip.visible: settingsMouse.containsMouse
                        ToolTip.delay: 400
                        ToolTip.text: i18n("Open System Settings")
                    }

                    // Screenshot Button (triggers configured screenshot tool with universal OS support)
                    Rectangle {
                        id: screenshotBtnRect
                        width: Math.round(32 * root.resolutionScale)
                        height: Math.round(32 * root.resolutionScale)
                        radius: width / 2
                        readonly property bool hasTools: Boolean(backend && (backend.hasScreenshotTool || backend.hasSpectacle || backend.hasFlameshot || backend.hasGnomeScreenshot || backend.hasKsnip || backend.hasXfceScreenshooter || backend.hasScrot || backend.hasGrim || (backend.screenshotTool && backend.screenshotTool !== "auto")))
                        opacity: hasTools ? 1.0 : 0.4
                        color: (hasTools && screenshotMouse.containsMouse) ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0, 0, 0, 0.1)) : "transparent"

                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: Math.max(14, Math.round(16 * root.resolutionScale))
                            height: Math.max(14, Math.round(16 * root.resolutionScale))
                            source: Qt.resolvedUrl("../assets/screenshot-symbolic.svg")
                            fallback: "camera-photo-symbolic"
                            isMask: true
                            color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                        }
                        MouseArea {
                            id: screenshotMouse
                            anchors.fill: parent
                            enabled: screenshotBtnRect.hasTools
                            hoverEnabled: true
                            cursorShape: screenshotBtnRect.hasTools ? Qt.PointingHandCursor : Qt.ArrowCursor
                            onClicked: {
                                if (backend && backend.triggerScreenshot) {
                                    backend.triggerScreenshot()
                                }
                            }
                        }

                        ToolTip.visible: screenshotMouse.containsMouse
                        ToolTip.delay: 400
                        ToolTip.text: {
                            if (!screenshotBtnRect.hasTools) return i18n("No screenshot tool found (install Spectacle, Flameshot, GNOME Screenshot, or Ksnip)")
                            var toolName = ""
                            if (backend) {
                                if (backend.screenshotTool && backend.screenshotTool !== "auto" && backend.installedScreenshotTools) {
                                    for (var i = 0; i < backend.installedScreenshotTools.length; ++i) {
                                        var item = backend.installedScreenshotTools[i]
                                        if (item && item.value === backend.screenshotTool) {
                                            toolName = item.text
                                            break
                                        }
                                    }
                                }
                                if (!toolName) {
                                    if (backend.screenshotTool === "flameshot") toolName = "Flameshot"
                                    else if (backend.screenshotTool === "spectacle") toolName = "Spectacle"
                                    else if (backend.screenshotTool === "gnome-screenshot" || backend.screenshotTool === "gnome") toolName = "GNOME Screenshot"
                                    else if (backend.screenshotTool === "ksnip") toolName = "Ksnip"
                                    else if (backend.screenshotTool === "xfce4-screenshooter" || backend.screenshotTool === "xfce") toolName = "XFCE Screenshooter"
                                    else if (backend.screenshotTool === "scrot") toolName = "Scrot"
                                    else if (backend.hasSpectacle) toolName = "Spectacle"
                                    else if (backend.hasFlameshot) toolName = "Flameshot"
                                    else if (backend.hasGnomeScreenshot) toolName = "GNOME Screenshot"
                                    else if (backend.hasKsnip) toolName = "Ksnip"
                                    else if (backend.hasXfceScreenshooter) toolName = "XFCE Screenshooter"
                                    else toolName = "Screenshot"
                                }
                            }
                            return i18n("Take Screenshot (%1)", toolName || "Screenshot")
                        }
                    }

                    // Power / Shutdown Button
                    Rectangle {
                        id: powerBtnRect
                        width: Math.round(32 * root.resolutionScale)
                        height: Math.round(32 * root.resolutionScale)
                        radius: width / 2
                        color: powerMouse.containsMouse ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.15) : Qt.rgba(0, 0, 0, 0.1)) : "transparent"

                        Kirigami.Icon {
                            anchors.centerIn: parent
                            width: Math.max(14, Math.round(16 * root.resolutionScale))
                            height: Math.max(14, Math.round(16 * root.resolutionScale))
                            source: "system-shutdown-symbolic"
                            isMask: true
                            color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                        }
                        MouseArea {
                            id: powerMouse
                            anchors.fill: parent
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                powerOverlay.visible = !powerOverlay.visible
                            }
                        }
                    }
                }

                // 2. Sliders Section: Volume & Brightness
                ColumnLayout {
                    Layout.fillWidth: true
                    spacing: Math.round(8 * root.resolutionScale)

                    // Audio Volume Row: Slider + Expand Button
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(6 * root.resolutionScale)

                        CurvedSlider {
                            Layout.fillWidth: true
                            implicitHeight: Math.max(24, Math.round(26 * root.resolutionScale))
                            value: backend ? backend.volume : 65
                            isMuted: backend ? backend.isMuted : false
                            iconName: (backend && backend.volumeIconName) ? backend.volumeIconName : "audio-volume-high"
                            isDarkTheme: root.isDarkTheme
                            accentColor: root.accentColor
                            accentTextColor: root.accentTextColor
                            onValueChangedByUser: function(newValue) { if (backend) backend.setVolume(newValue) }
                            onIconClicked: if (backend) backend.toggleMute()
                        }

                        // Volume Details Sub-View Button next to Volume bar (opens VolumeView without pushing toggles down)
                        Rectangle {
                            id: volExpandBtn
                            implicitWidth: Math.max(24, Math.round(26 * root.resolutionScale))
                            implicitHeight: Math.max(24, Math.round(26 * root.resolutionScale))
                            radius: implicitHeight / 2
                            color: volExpandMouse.containsMouse
                                ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.10))
                                : (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05))

                            Behavior on color { ColorAnimation { duration: 150 } }

                            Kirigami.Icon {
                                anchors.centerIn: parent
                                width: Math.round(14 * root.resolutionScale)
                                height: Math.round(14 * root.resolutionScale)
                                source: "go-next-symbolic"
                                fallback: "go-down-symbolic"
                                isMask: true
                                color: root.isDarkTheme ? "#e0e0e0" : "#222222"
                            }

                            MouseArea {
                                id: volExpandMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (backend && typeof backend.fetchAudioMixer === "function") {
                                        backend.fetchAudioMixer()
                                    }
                                    root.activeView = "volume"
                                }
                            }
                        }
                    }

                    // Display Brightness Row: Slider + Expand Button
                    RowLayout {
                        Layout.fillWidth: true
                        spacing: Math.round(6 * root.resolutionScale)

                        CurvedSlider {
                            Layout.fillWidth: true
                            implicitHeight: Math.max(24, Math.round(26 * root.resolutionScale))
                            value: backend ? backend.brightness : 75
                            isMuted: false
                            iconName: "brightness-high-symbolic"
                            isDarkTheme: root.isDarkTheme
                            accentColor: root.accentColor
                            accentTextColor: root.accentTextColor
                            onValueChangedByUser: function(newValue) { if (backend) backend.setBrightness(newValue) }
                            onIconClicked: if (backend) backend.setBrightness(10)
                        }

                        // Brightness Details Sub-View Button next to Brightness bar (opens BrightnessView without pushing toggles down)
                        Rectangle {
                            id: brightExpandBtn
                            implicitWidth: Math.max(24, Math.round(26 * root.resolutionScale))
                            implicitHeight: Math.max(24, Math.round(26 * root.resolutionScale))
                            radius: implicitHeight / 2
                            color: brightExpandMouse.containsMouse
                                ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.16) : Qt.rgba(0, 0, 0, 0.10))
                                : (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.08) : Qt.rgba(0, 0, 0, 0.05))

                            Behavior on color { ColorAnimation { duration: 150 } }

                            Kirigami.Icon {
                                anchors.centerIn: parent
                                width: Math.round(14 * root.resolutionScale)
                                height: Math.round(14 * root.resolutionScale)
                                source: "go-next-symbolic"
                                fallback: "go-down-symbolic"
                                isMask: true
                                color: root.isDarkTheme ? "#e0e0e0" : "#222222"
                            }

                            MouseArea {
                                id: brightExpandMouse
                                anchors.fill: parent
                                hoverEnabled: true
                                cursorShape: Qt.PointingHandCursor
                                onClicked: {
                                    if (backend && typeof backend.fetchDisplayDetails === "function") {
                                        backend.fetchDisplayDetails()
                                    }
                                    root.activeView = "brightness"
                                }
                            }
                        }
                    }
                }

                // 3. Paged Curved Pill Toggles (restricted to at most 4 rows = 8 toggles per page)
                Item {
                    id: togglesContainer
                    Layout.fillWidth: true
                    implicitHeight: togglesSwipeView.implicitHeight + (pageDotsRow.visible ? (pageDotsRow.implicitHeight + root.tileSpacing) : 0)

                    SwipeView {
                        id: togglesSwipeView
                        anchors.top: parent.top
                        anchors.left: parent.left
                        anchors.right: parent.right
                        implicitHeight: root.visibleRowsOnPage > 0 ? (root.visibleRowsOnPage * root.tileHeight() + Math.max(0, root.visibleRowsOnPage - 1) * root.tileSpacing) : 0
                        height: implicitHeight
                        clip: true
                        currentIndex: 0
                        interactive: !root.isDraggingTile && root.togglePageCount > 1
                        onWidthChanged: root.updateTogglePages()

                        Item {
                            id: page1Item
                            width: togglesSwipeView.width
                            height: togglesSwipeView.height
                            Item {
                                id: page1Flow
                                anchors.fill: parent
                            }
                        }
                    }

                    // Offscreen holding area for pages 2..4 before dynamic addition to SwipeView
                    Item {
                        id: hiddenPagesContainer
                        visible: false
                        width: 0
                        height: 0

                        Item {
                            id: page2Item
                            width: togglesSwipeView.width
                            height: togglesSwipeView.height
                            Item {
                                id: page2Flow
                                anchors.fill: parent
                            }
                        }

                        Item {
                            id: page3Item
                            width: togglesSwipeView.width
                            height: togglesSwipeView.height
                            Item {
                                id: page3Flow
                                anchors.fill: parent
                            }
                        }

                        Item {
                            id: page4Item
                            width: togglesSwipeView.width
                            height: togglesSwipeView.height
                            Item {
                                id: page4Flow
                                anchors.fill: parent
                            }
                        }

                        // Highlighted target drop slot preview during drag in Edit Mode
                        Rectangle {
                            id: dropPreviewRect
                            z: 0
                            visible: root.isDraggingTile && root.dropPreviewVisible
                            x: root.dropPreviewX
                            y: root.dropPreviewY
                            width: root.dropPreviewW
                            height: root.dropPreviewH
                            radius: height / 2
                            color: Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.16)
                            border.color: root.accentColor
                            border.width: 2

                            Behavior on x { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            Behavior on y { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                            Behavior on width { NumberAnimation { duration: 120; easing.type: Easing.OutCubic } }
                        }
                    }

                    WheelHandler {
                        target: togglesSwipeView
                        enabled: !root.isDraggingTile
                        acceptedDevices: PointerDevice.Mouse | PointerDevice.TouchPad
                        onWheel: function(event) {
                            if (event.angleDelta.y < 0 && togglesSwipeView.currentIndex < root.togglePageCount - 1) {
                                togglesSwipeView.currentIndex++
                            } else if (event.angleDelta.y > 0 && togglesSwipeView.currentIndex > 0) {
                                togglesSwipeView.currentIndex--
                            }
                        }
                    }

                    // Dots indicator at the bottom (shows if more than 1 page)
                    RowLayout {
                        id: pageDotsRow
                        anchors.top: togglesSwipeView.bottom
                        anchors.topMargin: root.tileSpacing
                        anchors.horizontalCenter: parent.horizontalCenter
                        visible: root.togglePageCount > 1
                        spacing: Math.round(8 * root.resolutionScale)

                        Repeater {
                            model: root.togglePageCount
                            delegate: Rectangle {
                                id: dotRect
                                readonly property bool isCurrent: togglesSwipeView.currentIndex === index
                                implicitWidth: isCurrent ? 20 : 6
                                implicitHeight: 6
                                radius: 3
                                color: isCurrent
                                       ? root.accentColor
                                       : (root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.35) : Qt.rgba(0, 0, 0, 0.25))

                                Behavior on implicitWidth {
                                    NumberAnimation { duration: 200; easing.type: Easing.OutCubic }
                                }
                                Behavior on color {
                                    ColorAnimation { duration: 200 }
                                }

                                MouseArea {
                                    anchors.fill: parent
                                    anchors.margins: -4
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: togglesSwipeView.currentIndex = index
                                }
                            }
                        }
                    }
                }

                // Invisible container for storing instantiated toggles before pagination parenting
                Item {
                    id: hiddenTogglesContainer
                    visible: false
                    width: 0
                    height: 0

                    // 1. Wi-Fi
                    PillToggle {
                        id: toggleWifi
                        tileKey: "wifi"
                        toggleShape: { var _ = root.tileShapesJson; return root.getTileShape("wifi") }
                        editMode: root.isEditMode
                        animatePosition: root.isEditMode
                        visible: backend ? backend.tileShowWifi : true
                        title: "Wi-Fi"
                        subtitle: (backend && backend.wifiConnected) ? (backend.wifiSsid || "Connected") : ((backend && backend.wifiEnabled) ? "Disconnected" : "Off")
                        iconName: (backend && backend.wifiIconName) ? backend.wifiIconName : "network-wireless-symbolic"
                        iconFallback: Qt.resolvedUrl("../icons/network-wireless-symbolic.svg")
                        checked: backend ? (backend.wifiConnected || backend.wifiEnabled) : false
                        hasMenu: true
                        isDarkTheme: root.isDarkTheme
                        activeColor: root.accentColor
                        activeTextColor: root.accentTextColor
                        onToggled: function(newState) { if (backend) backend.toggleWifi(newState) }
                        onMenuClicked: {
                            if (backend) backend.refreshWifi()
                            root.activeView = "network"
                        }
                        onShapeToggleRequested: function(k) { root.handleTileShapeToggle(k) }
                        onTileDragStarted: function(k, px, py) { root.handleTileDragStarted(k, px, py) }
                        onTileDragMoved: function(k, px, py) { root.handleTileDragMoved(k, px, py) }
                        onTileDragEnded: function(k, px, py) { root.handleTileDragEnded(k, px, py) }
                    }

                    // 2. Bluetooth
                    PillToggle {
                        id: toggleBt
                        tileKey: "bluetooth"
                        toggleShape: { var _ = root.tileShapesJson; return root.getTileShape("bluetooth") }
                        editMode: root.isEditMode
                        animatePosition: root.isEditMode
                        visible: backend ? backend.tileShowBluetooth : true
                        title: "Bluetooth"
                        subtitle: (backend && backend.btConnected) ? ((backend.btDeviceName || "Connected") + (backend.btBattery > 0 ? " • " + backend.btBattery + "%" : "")) : ((backend && backend.btEnabled) ? "On" : "Off")
                        iconName: (backend && backend.btIconName) ? backend.btIconName : "network-bluetooth-symbolic"
                        iconFallback: Qt.resolvedUrl("../icons/network-bluetooth-symbolic.svg")
                        checked: backend ? backend.btEnabled : false
                        hasMenu: true
                        isDarkTheme: root.isDarkTheme
                        activeColor: root.accentColor
                        activeTextColor: root.accentTextColor
                        onToggled: function(newState) { if (backend) backend.toggleBluetooth(newState) }
                        onMenuClicked: {
                            if (backend) backend.refreshBluetoothDevices()
                            root.activeView = "bluetooth"
                        }
                        onShapeToggleRequested: function(k) { root.handleTileShapeToggle(k) }
                        onTileDragStarted: function(k, px, py) { root.handleTileDragStarted(k, px, py) }
                        onTileDragMoved: function(k, px, py) { root.handleTileDragMoved(k, px, py) }
                        onTileDragEnded: function(k, px, py) { root.handleTileDragEnded(k, px, py) }
                    }

                    // 3. Location Services
                    PillToggle {
                        id: toggleLocation
                        tileKey: "location"
                        toggleShape: { var _ = root.tileShapesJson; return root.getTileShape("location") }
                        editMode: root.isEditMode
                        animatePosition: root.isEditMode
                        visible: backend ? backend.tileShowLocation : true
                        title: "Location"
                        subtitle: {
                            if (!backend || !backend.locationEnabled) return "Off"
                            if (backend.locationApps && backend.locationApps.length > 0) {
                                return backend.locationApps.length === 1 ? (backend.locationApps[0].name || "In Use") : (backend.locationApps.length + " Active")
                            }
                            return "Enabled"
                        }
                        iconName: "find-location-symbolic"
                        iconFallback: Qt.resolvedUrl("../icons/location-services-active-symbolic.svg")
                        checked: backend ? backend.locationEnabled : false
                        hasMenu: true
                        isDarkTheme: root.isDarkTheme
                        activeColor: root.accentColor
                        activeTextColor: root.accentTextColor
                        onToggled: function() { if (backend) backend.toggleLocation() }
                        onMenuClicked: {
                            if (backend) backend.refreshLocation()
                            root.activeView = "location"
                        }
                        onShapeToggleRequested: function(k) { root.handleTileShapeToggle(k) }
                        onTileDragStarted: function(k, px, py) { root.handleTileDragStarted(k, px, py) }
                        onTileDragMoved: function(k, px, py) { root.handleTileDragMoved(k, px, py) }
                        onTileDragEnded: function(k, px, py) { root.handleTileDragEnded(k, px, py) }
                    }

                    // 4. Microphone Mute / Privacy
                    PillToggle {
                        id: toggleMic
                        tileKey: "mic"
                        toggleShape: { var _ = root.tileShapesJson; return root.getTileShape("mic") }
                        editMode: root.isEditMode
                        animatePosition: root.isEditMode
                        visible: backend ? backend.tileShowMic : true
                        title: "Microphone"
                        subtitle: {
                            if (backend && backend.micMuted) return "Muted"
                            if (backend && backend.micApps && backend.micApps.length > 0) {
                                return backend.micApps.length === 1 ? (backend.micApps[0].name || "In Use") : (backend.micApps.length + " Active")
                            }
                            return "Active"
                        }
                        iconName: (backend && backend.micMuted) ? "microphone-sensitivity-muted-symbolic" : "audio-input-microphone-symbolic"
                        iconFallback: (backend && backend.micMuted) ? Qt.resolvedUrl("../icons/microphone-sensitivity-muted-symbolic.svg") : Qt.resolvedUrl("../icons/audio-input-microphone-symbolic.svg")
                        checked: backend ? !backend.micMuted : true
                        hasMenu: true
                        isDarkTheme: root.isDarkTheme
                        activeColor: root.accentColor
                        activeTextColor: root.accentTextColor
                        onToggled: function() { if (backend) backend.toggleMic() }
                        onMenuClicked: {
                            if (backend) backend.refreshMic()
                            root.activeView = "microphone"
                        }
                        onShapeToggleRequested: function(k) { root.handleTileShapeToggle(k) }
                        onTileDragStarted: function(k, px, py) { root.handleTileDragStarted(k, px, py) }
                        onTileDragMoved: function(k, px, py) { root.handleTileDragMoved(k, px, py) }
                        onTileDragEnded: function(k, px, py) { root.handleTileDragEnded(k, px, py) }
                    }

                    // 5. Camera Privacy
                    PillToggle {
                        id: toggleCamera
                        tileKey: "camera"
                        toggleShape: { var _ = root.tileShapesJson; return root.getTileShape("camera") }
                        editMode: root.isEditMode
                        animatePosition: root.isEditMode
                        visible: backend ? backend.tileShowCamera : true
                        title: "Camera"
                        subtitle: {
                            if (backend && backend.cameraBlocked) return "Blocked"
                            if (backend && backend.cameraApps && backend.cameraApps.length > 0) {
                                return backend.cameraApps.length === 1 ? (backend.cameraApps[0].name || "In Use") : (backend.cameraApps.length + " Active")
                            }
                            return "Available"
                        }
                        iconName: (backend && backend.cameraBlocked) ? "camera-off-symbolic" : "camera-web-symbolic"
                        iconFallback: (backend && backend.cameraBlocked) ? Qt.resolvedUrl("../icons/camera-off-symbolic.svg") : Qt.resolvedUrl("../icons/camera-web-symbolic.svg")
                        checked: backend ? !backend.cameraBlocked : true
                        hasMenu: true
                        isDarkTheme: root.isDarkTheme
                        activeColor: root.accentColor
                        activeTextColor: root.accentTextColor
                        onToggled: function() { if (backend) backend.toggleCamera() }
                        onMenuClicked: {
                            if (backend) backend.refreshCamera()
                            root.activeView = "camera"
                        }
                        onShapeToggleRequested: function(k) { root.handleTileShapeToggle(k) }
                        onTileDragStarted: function(k, px, py) { root.handleTileDragStarted(k, px, py) }
                        onTileDragMoved: function(k, px, py) { root.handleTileDragMoved(k, px, py) }
                        onTileDragEnded: function(k, px, py) { root.handleTileDragEnded(k, px, py) }
                    }

                    // 6. KDE Connect
                    PillToggle {
                        id: toggleKde
                        tileKey: "kdeconnect"
                        toggleShape: { var _ = root.tileShapesJson; return root.getTileShape("kdeconnect") }
                        editMode: root.isEditMode
                        animatePosition: root.isEditMode
                        visible: (backend ? backend.tileShowKdeConnect : true) && Boolean(backend && backend.hasKdeConnect)
                        title: i18n("KDE Connect")
                        subtitle: (backend && backend.kdeConnectConnected) ? (backend.kdeConnectName || i18n("Connected")) : ((backend && backend.kdeConnectDevices && backend.kdeConnectDevices.length > 0) ? (backend.kdeConnectDevices.length + " Device(s)") : i18n("Disconnected"))
                        iconName: "kdeconnect-tray-symbolic"
                        iconFallback: Qt.resolvedUrl("../icons/phone-symbolic.svg")
                        checked: backend ? backend.kdeConnectConnected : false
                        hasMenu: true
                        isDarkTheme: root.isDarkTheme
                        activeColor: root.accentColor
                        activeTextColor: root.accentTextColor
                        onToggled: function() {
                            if (backend) {
                                if (!backend.sendKdeConnectFileDirect()) {
                                    backend.refreshKdeConnect()
                                    root.activeView = "kdeconnect"
                                }
                            }
                        }
                        onMenuClicked: {
                            if (backend) backend.refreshKdeConnect()
                            root.activeView = "kdeconnect"
                        }
                        onShapeToggleRequested: function(k) { root.handleTileShapeToggle(k) }
                        onTileDragStarted: function(k, px, py) { root.handleTileDragStarted(k, px, py) }
                        onTileDragMoved: function(k, px, py) { root.handleTileDragMoved(k, px, py) }
                        onTileDragEnded: function(k, px, py) { root.handleTileDragEnded(k, px, py) }
                    }

                    // 6b. Send Local (LocalSend)
                    PillToggle {
                        id: toggleLocalSend
                        tileKey: "localsend"
                        toggleShape: { var _ = root.tileShapesJson; return root.getTileShape("localsend") }
                        editMode: root.isEditMode
                        animatePosition: root.isEditMode
                        visible: (backend ? backend.tileShowSendLocal : true) && Boolean(backend && backend.localsendInstalled)
                        title: i18n("Send Local")
                        subtitle: {
                            if (backend && backend.localsendIsSending) {
                                return i18n("Sending…")
                            }
                            if (backend && backend.localsendRunning) {
                                if (backend.localsendDevices && backend.localsendDevices.length > 0) {
                                    return backend.localsendDevices.length + " " + i18n("Device(s)")
                                }
                                return i18n("Receiving")
                            }
                            return i18n("Receiving")
                        }
                        iconName: "org.localsend.localsend_app"
                        iconFallback: Qt.resolvedUrl("../icons/document-send-symbolic.svg")
                        checked: Boolean(backend && backend.localsendRunning)
                        hasMenu: true
                        isDarkTheme: root.isDarkTheme
                        activeColor: root.accentColor
                        activeTextColor: root.accentTextColor
                        onToggled: function() {
                            if (backend) {
                                if (!backend.sendLocalSendDirect()) {
                                    backend.refreshLocalSend()
                                    root.activeView = "localsend"
                                }
                            }
                        }
                        onMenuClicked: {
                            if (backend) backend.refreshLocalSend()
                            root.activeView = "localsend"
                        }
                        onShapeToggleRequested: function(k) { root.handleTileShapeToggle(k) }
                        onTileDragStarted: function(k, px, py) { root.handleTileDragStarted(k, px, py) }
                        onTileDragMoved: function(k, px, py) { root.handleTileDragMoved(k, px, py) }
                        onTileDragEnded: function(k, px, py) { root.handleTileDragEnded(k, px, py) }
                    }

                    // 7. Dark Style / Light Theme
                    PillToggle {
                        id: toggleDark
                        tileKey: "dark"
                        toggleShape: { var _ = root.tileShapesJson; return root.getTileShape("dark") }
                        editMode: root.isEditMode
                        animatePosition: root.isEditMode
                        visible: backend ? backend.tileShowDarkTheme : true
                        title: "Dark Style"
                        subtitle: root.isDarkTheme ? "Dark Mode" : "Light Mode"
                        iconName: "contrast-symbolic"
                        iconFallback: Qt.resolvedUrl("../icons/contrast-symbolic.svg")
                        checked: root.isDarkTheme
                        hasMenu: false
                        isDarkTheme: root.isDarkTheme
                        activeColor: root.accentColor
                        activeTextColor: root.accentTextColor
                        onToggled: function(newState) { if (backend) backend.toggleDarkMode(newState) }
                        onShapeToggleRequested: function(k) { root.handleTileShapeToggle(k) }
                        onTileDragStarted: function(k, px, py) { root.handleTileDragStarted(k, px, py) }
                        onTileDragMoved: function(k, px, py) { root.handleTileDragMoved(k, px, py) }
                        onTileDragEnded: function(k, px, py) { root.handleTileDragEnded(k, px, py) }
                    }

                    // 8. Night Light (Color Temp)
                    PillToggle {
                        id: toggleNight
                        tileKey: "night"
                        toggleShape: { var _ = root.tileShapesJson; return root.getTileShape("night") }
                        editMode: root.isEditMode
                        animatePosition: root.isEditMode
                        visible: backend ? backend.tileShowNightLight : true
                        title: "Night Light"
                        subtitle: (backend && backend.nightLightEnabled) ? ((backend.nightLightTemp || 4500) + " K") : i18n("Off")
                        iconName: "redshift-status-on-symbolic"
                        iconFallback: Qt.resolvedUrl("../icons/night-light-symbolic.svg")
                        checked: Boolean(backend && backend.nightLightEnabled)
                        hasMenu: false
                        isDarkTheme: root.isDarkTheme
                        activeColor: root.accentColor
                        activeTextColor: root.accentTextColor
                        onToggled: function(newState) { if (backend) backend.toggleNightLight(newState) }
                        onShapeToggleRequested: function(k) { root.handleTileShapeToggle(k) }
                        onTileDragStarted: function(k, px, py) { root.handleTileDragStarted(k, px, py) }
                        onTileDragMoved: function(k, px, py) { root.handleTileDragMoved(k, px, py) }
                        onTileDragEnded: function(k, px, py) { root.handleTileDragEnded(k, px, py) }
                    }

                    // 9. Airplane Mode
                    PillToggle {
                        id: toggleAir
                        tileKey: "airplane"
                        toggleShape: { var _ = root.tileShapesJson; return root.getTileShape("airplane") }
                        editMode: root.isEditMode
                        animatePosition: root.isEditMode
                        visible: backend ? backend.tileShowAirplane : true
                        title: "Airplane Mode"
                        subtitle: (backend && backend.airplaneMode) ? "Enabled" : "Off"
                        iconName: "network-flightmode-on-symbolic"
                        iconFallback: Qt.resolvedUrl("../icons/airplane-mode-symbolic.svg")
                        checked: backend ? backend.airplaneMode : false
                        hasMenu: false
                        isDarkTheme: root.isDarkTheme
                        activeColor: root.accentColor
                        activeTextColor: root.accentTextColor
                        onToggled: function(newState) { if (backend) backend.toggleAirplaneMode(newState) }
                        onShapeToggleRequested: function(k) { root.handleTileShapeToggle(k) }
                        onTileDragStarted: function(k, px, py) { root.handleTileDragStarted(k, px, py) }
                        onTileDragMoved: function(k, px, py) { root.handleTileDragMoved(k, px, py) }
                        onTileDragEnded: function(k, px, py) { root.handleTileDragEnded(k, px, py) }
                    }

                    // 10. Do Not Disturb (DND)
                    PillToggle {
                        id: toggleDnd
                        tileKey: "dnd"
                        toggleShape: { var _ = root.tileShapesJson; return root.getTileShape("dnd") }
                        editMode: root.isEditMode
                        animatePosition: root.isEditMode
                        visible: backend ? backend.tileShowDnd : true
                        title: "Do Not Disturb"
                        subtitle: {
                            if (!backend || !backend.dndEnabled) return "Off"
                            return backend.dndUntilText || "On"
                        }
                        iconName: (backend && backend.dndEnabled) ? "notifications-disabled-symbolic" : "notifications-symbolic"
                        iconFallback: Qt.resolvedUrl("../icons/notifications-symbolic.svg")
                        checked: backend ? backend.dndEnabled : false
                        hasMenu: true
                        isDarkTheme: root.isDarkTheme
                        activeColor: root.accentColor
                        activeTextColor: root.accentTextColor
                        onToggled: function(newState) { if (backend) backend.toggleDnd(newState) }
                        onMenuClicked: {
                            root.activeView = "dnd"
                        }
                        onShapeToggleRequested: function(k) { root.handleTileShapeToggle(k) }
                        onTileDragStarted: function(k, px, py) { root.handleTileDragStarted(k, px, py) }
                        onTileDragMoved: function(k, px, py) { root.handleTileDragMoved(k, px, py) }
                        onTileDragEnded: function(k, px, py) { root.handleTileDragEnded(k, px, py) }
                    }

                    // 11. Hotspot
                    PillToggle {
                        id: toggleHotspot
                        tileKey: "hotspot"
                        toggleShape: { var _ = root.tileShapesJson; return root.getTileShape("hotspot") }
                        editMode: root.isEditMode
                        animatePosition: root.isEditMode
                        visible: backend ? backend.tileShowHotspot : true
                        title: "Hotspot"
                        subtitle: (backend && backend.hotspotEnabled) ? (backend.hotspotSsid || "Active") : "Off"
                        iconName: "network-wireless-hotspot-symbolic"
                        iconFallback: Qt.resolvedUrl("../icons/network-wireless-hotspot-symbolic.svg")
                        checked: backend ? backend.hotspotEnabled : false
                        hasMenu: true
                        isDarkTheme: root.isDarkTheme
                        activeColor: root.accentColor
                        activeTextColor: root.accentTextColor
                        onToggled: function() { if (backend) backend.toggleHotspot(!backend.hotspotEnabled) }
                        onMenuClicked: {
                            if (backend) backend.refreshHotspot()
                            root.activeView = "hotspot"
                        }
                        onShapeToggleRequested: function(k) { root.handleTileShapeToggle(k) }
                        onTileDragStarted: function(k, px, py) { root.handleTileDragStarted(k, px, py) }
                        onTileDragMoved: function(k, px, py) { root.handleTileDragMoved(k, px, py) }
                        onTileDragEnded: function(k, px, py) { root.handleTileDragEnded(k, px, py) }
                    }

                    // 12. Power Mode (Performance, Balanced, Optimise)
                    PillToggle {
                        id: togglePower
                        tileKey: "power"
                        toggleShape: { var _ = root.tileShapesJson; return root.getTileShape("power") }
                        editMode: root.isEditMode
                        animatePosition: root.isEditMode
                        visible: backend ? backend.tileShowPowerSaver : true
                        title: "Power"
                        subtitle: {
                            var p = backend ? backend.powerProfile : "balanced"
                            if (p === "performance") return "Performance"
                            if (p === "power-saver") return "Optimise"
                            return "Balanced"
                        }
                        iconName: (backend && backend.powerProfileIconName) ? backend.powerProfileIconName : "battery-profile-balanced-symbolic"
                        iconFallback: Qt.resolvedUrl("../icons/power-profile-balanced-symbolic.svg")
                        checked: backend ? (backend.powerProfile !== "balanced") : false
                        hasMenu: true
                        isDarkTheme: root.isDarkTheme
                        activeColor: root.accentColor
                        activeTextColor: root.accentTextColor
                        onToggled: function() {
                            if (backend) backend.togglePowerProfile()
                        }
                        onMenuClicked: {
                            root.activeView = "power"
                        }
                        onShapeToggleRequested: function(k) { root.handleTileShapeToggle(k) }
                        onTileDragStarted: function(k, px, py) { root.handleTileDragStarted(k, px, py) }
                        onTileDragMoved: function(k, px, py) { root.handleTileDragMoved(k, px, py) }
                        onTileDragEnded: function(k, px, py) { root.handleTileDragEnded(k, px, py) }
                    }
                }

                // 4. MPRIS Media Player Card (Visible only when media is playing)
                MediaCard {
                    Layout.fillWidth: true
                    visible: backend ? (backend.mediaTitle !== "") : false
                    trackTitle: backend ? backend.mediaTitle : ""
                    artist: backend ? backend.mediaArtist : ""
                    albumArt: backend ? backend.mediaAlbumArt : ""
                    isPlaying: backend ? backend.mediaPlaying : false
                    progress: backend ? backend.mediaProgress : 0.0
                    isDarkTheme: root.isDarkTheme
                    onPlayPauseClicked: if (backend) backend.toggleMediaPlay()
                    onPreviousClicked: if (backend) backend.mediaPrevious()
                    onNextClicked: if (backend) backend.mediaNext()
                    onSeek: function(ratio) { if (backend) backend.seekMedia(ratio) }
                }
            }
        }
    }

    // Power Actions Overlay (Suspend / Restart / Shutdown / Log Out)
    // Floats over the widget as a rounded panel anchored to top-right corner
    Rectangle {
        id: powerOverlay
        visible: false
        z: 99
        width: Math.round(180 * root.resolutionScale)
        height: powerOverlayCol.implicitHeight + Math.round(16 * root.resolutionScale)
        radius: Math.round(14 * root.resolutionScale)
        anchors.top: parent.top
        anchors.right: parent.right
        anchors.topMargin: Math.round(52 * root.resolutionScale)      // below the top bar
        anchors.rightMargin: root.contentMargin

        color: root.isDarkTheme
               ? (backend && backend.effectiveBackgroundOpacity < 0.95 ? Qt.rgba(42/255, 42/255, 50/255, 0.92) : "#2a2a32")
               : (backend && backend.effectiveBackgroundOpacity < 0.95 ? Qt.rgba(1, 1, 1, 0.92) : "#ffffff")
        border.color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.15) : Qt.rgba(0, 0, 0, 0.12)
        border.width: 1

        layer.enabled: true

        // Consume clicks so they don't fall through to the dismiss area
        MouseArea {
            anchors.fill: parent
            onClicked: { /* consume */ }
        }

        ColumnLayout {
            id: powerOverlayCol
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Math.round(8 * root.resolutionScale)
            spacing: 2

            component PowerMenuItem: Rectangle {
                id: pmItem
                property string iconSrc: ""
                property string label: ""
                signal actionTriggered()

                Layout.fillWidth: true
                height: Math.round(38 * root.resolutionScale)
                radius: Math.round(8 * root.resolutionScale)
                color: pmMouse.containsMouse
                       ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.07))
                       : "transparent"

                Behavior on color { ColorAnimation { duration: 100 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(10 * root.resolutionScale)
                    anchors.rightMargin: Math.round(10 * root.resolutionScale)
                    spacing: Math.round(10 * root.resolutionScale)

                    Kirigami.Icon {
                        implicitWidth: Math.max(14, Math.round(16 * root.resolutionScale))
                        implicitHeight: Math.max(14, Math.round(16 * root.resolutionScale))
                        source: pmItem.iconSrc
                        isMask: true
                        color: root.isDarkTheme ? "#e0e0e0" : "#1a1a1a"
                        Layout.alignment: Qt.AlignVCenter
                    }
                    Text {
                        text: pmItem.label
                        font.pixelSize: Math.max(11, Math.round(13 * root.resolutionScale))
                        color: root.isDarkTheme ? "#e0e0e0" : "#1a1a1a"
                        Layout.fillWidth: true
                        Layout.alignment: Qt.AlignVCenter
                    }
                }

                MouseArea {
                    id: pmMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        powerOverlay.visible = false
                        pmItem.actionTriggered()
                    }
                }
            }

            Item { height: 4; Layout.fillWidth: true }

            PowerMenuItem {
                iconSrc: "system-lock-screen-symbolic"
                label: "Lock"
                onActionTriggered: if (backend) backend.lockScreen()
            }

            PowerMenuItem {
                iconSrc: "system-suspend-symbolic"
                label: "Suspend"
                onActionTriggered: if (backend) backend.suspendSystem()
            }

            PowerMenuItem {
                iconSrc: "system-reboot-symbolic"
                label: "Restart…"
                onActionTriggered: if (backend) backend.rebootSystem()
            }

            PowerMenuItem {
                iconSrc: "system-shutdown-symbolic"
                label: "Power Off…"
                onActionTriggered: if (backend) backend.shutdownSystem()
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.08) : Qt.rgba(0, 0, 0, 0.08)
                Layout.leftMargin: 8
                Layout.rightMargin: 8
            }

            PowerMenuItem {
                iconSrc: "system-log-out-symbolic"
                label: "Log Out…"
                onActionTriggered: if (backend) backend.logoutSession()
            }

            Item { height: 4; Layout.fillWidth: true }
        }
    }

    // LocalSend / Send Local Quick Action Menu Overlay
    Rectangle {
        id: localsendActionOverlay
        z: 99
        visible: false
        property real targetX: 0
        property real targetY: 0
        x: targetX
        y: targetY
        width: Math.max(Math.round(240 * root.resolutionScale), Math.min(Math.round(280 * root.resolutionScale), root.width - (root.contentMargin * 2)))
        height: localsendActionCol.implicitHeight + Math.round(16 * root.resolutionScale)
        radius: Math.round(14 * root.resolutionScale)

        color: root.isDarkTheme
               ? (backend && backend.effectiveBackgroundOpacity < 0.95 ? Qt.rgba(42/255, 42/255, 50/255, 0.95) : "#2a2a32")
               : (backend && backend.effectiveBackgroundOpacity < 0.95 ? Qt.rgba(1, 1, 1, 0.95) : "#ffffff")
        border.color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.15) : Qt.rgba(0, 0, 0, 0.12)
        border.width: 1

        layer.enabled: true

        MouseArea {
            anchors.fill: parent
            onClicked: { /* consume to prevent dismiss */ }
        }

        ColumnLayout {
            id: localsendActionCol
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Math.round(8 * root.resolutionScale)
            spacing: Math.round(3 * root.resolutionScale)

            // Header: Title & status dot
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Math.round(6 * root.resolutionScale)
                Layout.rightMargin: Math.round(6 * root.resolutionScale)
                Layout.topMargin: Math.round(2 * root.resolutionScale)
                spacing: 6

                Text {
                    text: i18n("Send Local")
                    font.pixelSize: Math.max(11, Math.round(12 * root.resolutionScale))
                    font.weight: Font.Bold
                    color: root.accentColor
                    Layout.fillWidth: true
                }

                Rectangle {
                    width: 7
                    height: 7
                    radius: 3.5
                    color: (backend && backend.localsendIsSending) ? "#e67e22" : ((backend && backend.localsendRunning) ? "#2ecc71" : "#9aa0a6")
                }

                Text {
                    text: (backend && backend.localsendIsSending) ? i18n("Sending…") : i18n("Receiving")
                    font.pixelSize: Math.max(10, Math.round(11 * root.resolutionScale))
                    color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.08) : Qt.rgba(0, 0, 0, 0.08)
                Layout.leftMargin: 4
                Layout.rightMargin: 4
            }

            // Section: Devices that can receive data
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Math.round(6 * root.resolutionScale)
                Layout.rightMargin: Math.round(6 * root.resolutionScale)
                spacing: 4

                Text {
                    text: i18n("Devices to Receive Data")
                    font.pixelSize: Math.max(10, Math.round(11 * root.resolutionScale))
                    font.weight: Font.DemiBold
                    color: root.accentColor
                    Layout.fillWidth: true
                }

                Text {
                    visible: Boolean(backend && backend.localsendDevices && backend.localsendDevices.length > 0)
                    text: backend.localsendDevices.length + " " + i18n("online")
                    font.pixelSize: Math.max(9, Math.round(10 * root.resolutionScale))
                    color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                }
            }

            // List of Online Devices with direct Send button
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                visible: Boolean(backend && backend.localsendDevices && backend.localsendDevices.length > 0)

                Repeater {
                    model: (backend && backend.localsendDevices) ? backend.localsendDevices : []

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Math.round(42 * root.resolutionScale)
                        radius: Math.round(8 * root.resolutionScale)
                        color: devRowMouse.containsMouse ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)) : (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.03))
                        border.color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.06) : Qt.rgba(0, 0, 0, 0.06)
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(8 * root.resolutionScale)
                            anchors.rightMargin: Math.round(6 * root.resolutionScale)
                            spacing: Math.round(8 * root.resolutionScale)

                            Kirigami.Icon {
                                implicitWidth: Math.max(16, Math.round(18 * root.resolutionScale))
                                implicitHeight: implicitWidth
                                source: {
                                    var t = (modelData.type || modelData.deviceType || "").toLowerCase()
                                    if (t === "tablet") return "tablet-symbolic"
                                    if (t === "laptop" || t === "desktop" || t === "computer") return "computer-symbolic"
                                    return "phone-symbolic"
                                }
                                fallback: Qt.resolvedUrl("../icons/phone-symbolic.svg")
                                isMask: true
                                color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    text: modelData.name || modelData.alias || modelData.ip
                                    font.pixelSize: Math.max(11, Math.round(12 * root.resolutionScale))
                                    font.weight: Font.DemiBold
                                    color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: modelData.ip + (modelData.deviceModel ? (" • " + modelData.deviceModel) : "")
                                    font.pixelSize: Math.max(9, Math.round(10 * root.resolutionScale))
                                    color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            // Send Button for this device
                            Rectangle {
                                implicitWidth: Math.round(72 * root.resolutionScale)
                                implicitHeight: Math.round(24 * root.resolutionScale)
                                radius: height / 2
                                color: sendBtnMouse.containsMouse ? Qt.darker(root.accentColor, 1.15) : root.accentColor

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 3

                                    Kirigami.Icon {
                                        implicitWidth: 10
                                        implicitHeight: 10
                                        source: "document-send-symbolic"
                                        fallback: Qt.resolvedUrl("../icons/document-send-symbolic.svg")
                                        isMask: true
                                        color: root.accentTextColor
                                    }

                                    Text {
                                        text: i18n("Send File")
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        color: root.accentTextColor
                                    }
                                }

                                MouseArea {
                                    id: sendBtnMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        localsendActionOverlay.visible = false
                                        if (backend) backend.sendDirectToPeer(modelData.ip || "", modelData.port || 53317, modelData.name || "")
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: devRowMouse
                            anchors.fill: parent
                            anchors.rightMargin: Math.round(62 * root.resolutionScale)
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                localsendActionOverlay.visible = false
                                if (backend) backend.sendDirectToPeer(modelData.ip || "", modelData.port || 53317, modelData.name || "")
                            }
                        }
                    }
                }
            }

            // Empty State: Scanning for devices
            Rectangle {
                visible: (!backend || !backend.localsendDevices || backend.localsendDevices.length === 0)
                Layout.fillWidth: true
                implicitHeight: Math.round(44 * root.resolutionScale)
                radius: Math.round(8 * root.resolutionScale)
                color: root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.03)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(8 * root.resolutionScale)
                    anchors.rightMargin: Math.round(8 * root.resolutionScale)
                    spacing: 8

                    Kirigami.Icon {
                        implicitWidth: 14
                        implicitHeight: 14
                        source: "view-refresh-symbolic"
                        isMask: true
                        color: root.accentColor
                    }

                    Text {
                        text: i18n("Scanning for nearby devices…")
                        font.pixelSize: Math.max(10, Math.round(11 * root.resolutionScale))
                        color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    Text {
                        text: i18n("Enter IP…")
                        font.pixelSize: Math.max(10, Math.round(11 * root.resolutionScale))
                        font.weight: Font.Bold
                        color: root.accentColor

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                localsendActionOverlay.visible = false
                                root.activeView = "localsend"
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.08) : Qt.rgba(0, 0, 0, 0.08)
                Layout.leftMargin: 4
                Layout.rightMargin: 4
            }

            // Receive Mode Status Row (Always on when idle)
            Rectangle {
                id: receiveOptItem
                Layout.fillWidth: true
                implicitHeight: Math.round(38 * root.resolutionScale)
                radius: Math.round(8 * root.resolutionScale)
                color: "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(8 * root.resolutionScale)
                    anchors.rightMargin: Math.round(8 * root.resolutionScale)
                    spacing: Math.round(8 * root.resolutionScale)

                    Rectangle {
                        implicitWidth: Math.round(24 * root.resolutionScale)
                        implicitHeight: Math.round(24 * root.resolutionScale)
                        radius: width / 2
                        color: (backend && backend.localsendRunning)
                               ? Qt.rgba(root.accentColor.r, root.accentColor.g, root.accentColor.b, 0.25)
                               : (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.06))

                        Kirigami.Icon {
                            anchors.centerIn: parent
                            implicitWidth: Math.max(12, Math.round(13 * root.resolutionScale))
                            implicitHeight: implicitWidth
                            source: "document-save-symbolic"
                            fallback: Qt.resolvedUrl("../icons/document-save-symbolic.svg")
                            isMask: true
                            color: (backend && backend.localsendRunning) ? root.accentColor : (root.isDarkTheme ? "#e0e0e0" : "#1a1a1a")
                        }
                    }

                    ColumnLayout {
                        Layout.fillWidth: true
                        spacing: 0

                        Text {
                            text: i18n("Receive Mode")
                            font.pixelSize: Math.max(11, Math.round(12 * root.resolutionScale))
                            font.weight: Font.DemiBold
                            color: root.isDarkTheme ? "#e0e0e0" : "#1a1a1a"
                            Layout.fillWidth: true
                        }

                        Text {
                            text: i18n("Always active when not sending")
                            font.pixelSize: Math.max(9, Math.round(10 * root.resolutionScale))
                            color: (backend && backend.localsendRunning) ? "#2ecc71" : (root.isDarkTheme ? "#9aa0a6" : "#606770")
                            Layout.fillWidth: true
                        }
                    }

                    // Status Indicator
                    Rectangle {
                        implicitWidth: Math.round(48 * root.resolutionScale)
                        implicitHeight: Math.round(20 * root.resolutionScale)
                        radius: height / 2
                        color: (backend && backend.localsendRunning) ? Qt.rgba(46/255, 204/255, 113/255, 0.2) : (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.1) : Qt.rgba(0, 0, 0, 0.08))

                        Text {
                            anchors.centerIn: parent
                            text: (backend && backend.localsendRunning) ? i18n("Active") : i18n("Idle")
                            font.pixelSize: Math.max(9, Math.round(10 * root.resolutionScale))
                            font.weight: Font.Bold
                            color: (backend && backend.localsendRunning) ? "#2ecc71" : (root.isDarkTheme ? "#9aa0a6" : "#606770")
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.08) : Qt.rgba(0, 0, 0, 0.08)
                Layout.leftMargin: 4
                Layout.rightMargin: 4
            }

            // Option 3: Details & Devices (Opens subview)
            Rectangle {
                id: moreOptItem
                Layout.fillWidth: true
                implicitHeight: Math.round(34 * root.resolutionScale)
                radius: Math.round(8 * root.resolutionScale)
                color: moreOptMouse.containsMouse
                       ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.07))
                       : "transparent"

                Behavior on color { ColorAnimation { duration: 100 } }

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(8 * root.resolutionScale)
                    anchors.rightMargin: Math.round(8 * root.resolutionScale)
                    spacing: Math.round(8 * root.resolutionScale)

                    Kirigami.Icon {
                        implicitWidth: Math.max(13, Math.round(14 * root.resolutionScale))
                        implicitHeight: implicitWidth
                        source: "view-list-details-symbolic"
                        isMask: true
                        color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                    }

                    Text {
                        text: i18n("Devices & Details…")
                        font.pixelSize: Math.max(11, Math.round(12 * root.resolutionScale))
                        color: root.isDarkTheme ? "#e0e0e0" : "#1a1a1a"
                        Layout.fillWidth: true
                    }

                    Kirigami.Icon {
                        implicitWidth: 12
                        implicitHeight: 12
                        source: "go-next-symbolic"
                        isMask: true
                        color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                    }
                }

                MouseArea {
                    id: moreOptMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        localsendActionOverlay.visible = false
                        if (backend) backend.refreshLocalSend()
                        root.activeView = "localsend"
                    }
                }
            }
        }
    }

    // KDE Connect Quick Action Menu Overlay
    Rectangle {
        id: kdeconnectActionOverlay
        z: 99
        visible: false
        property real targetX: 0
        property real targetY: 0
        x: targetX
        y: targetY
        width: Math.max(Math.round(240 * root.resolutionScale), Math.min(Math.round(280 * root.resolutionScale), root.width - (root.contentMargin * 2)))
        height: kdeconnectActionCol.implicitHeight + Math.round(16 * root.resolutionScale)
        radius: Math.round(14 * root.resolutionScale)

        color: root.isDarkTheme
               ? (backend && backend.effectiveBackgroundOpacity < 0.95 ? Qt.rgba(42/255, 42/255, 50/255, 0.95) : "#2a2a32")
               : (backend && backend.effectiveBackgroundOpacity < 0.95 ? Qt.rgba(1, 1, 1, 0.95) : "#ffffff")
        border.color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.15) : Qt.rgba(0, 0, 0, 0.12)
        border.width: 1

        layer.enabled: true

        MouseArea {
            anchors.fill: parent
            onClicked: { /* consume to prevent dismiss */ }
        }

        ColumnLayout {
            id: kdeconnectActionCol
            anchors.top: parent.top
            anchors.left: parent.left
            anchors.right: parent.right
            anchors.margins: Math.round(8 * root.resolutionScale)
            spacing: Math.round(3 * root.resolutionScale)

            // Header: Title & status dot
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Math.round(6 * root.resolutionScale)
                Layout.rightMargin: Math.round(6 * root.resolutionScale)
                Layout.topMargin: Math.round(2 * root.resolutionScale)
                spacing: 6

                Text {
                    text: i18n("KDE Connect")
                    font.pixelSize: Math.max(11, Math.round(12 * root.resolutionScale))
                    font.weight: Font.Bold
                    color: root.accentColor
                    Layout.fillWidth: true
                }

                Rectangle {
                    width: 7
                    height: 7
                    radius: 3.5
                    color: (backend && backend.kdeConnectConnected) ? "#2ecc71" : "#9aa0a6"
                }

                Text {
                    text: (backend && backend.kdeConnectConnected) ? i18n("Connected") : i18n("Disconnected")
                    font.pixelSize: Math.max(10, Math.round(11 * root.resolutionScale))
                    color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.08) : Qt.rgba(0, 0, 0, 0.08)
                Layout.leftMargin: 4
                Layout.rightMargin: 4
            }

            // Section: Discovered Devices to receive data
            RowLayout {
                Layout.fillWidth: true
                Layout.leftMargin: Math.round(6 * root.resolutionScale)
                Layout.rightMargin: Math.round(6 * root.resolutionScale)
                spacing: 4

                Text {
                    text: i18n("Devices to Receive Data")
                    font.pixelSize: Math.max(10, Math.round(11 * root.resolutionScale))
                    font.weight: Font.DemiBold
                    color: root.accentColor
                    Layout.fillWidth: true
                }

                Text {
                    visible: Boolean(backend && backend.kdeConnectDevices && backend.kdeConnectDevices.length > 0)
                    text: backend.kdeConnectDevices.length + " " + i18n("device(s)")
                    font.pixelSize: Math.max(9, Math.round(10 * root.resolutionScale))
                    color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                }
            }

            // Discovered devices list
            ColumnLayout {
                Layout.fillWidth: true
                spacing: 4
                visible: Boolean(backend && backend.kdeConnectDevices && backend.kdeConnectDevices.length > 0)

                Repeater {
                    model: (backend && backend.kdeConnectDevices) ? backend.kdeConnectDevices : []

                    Rectangle {
                        Layout.fillWidth: true
                        implicitHeight: Math.round(42 * root.resolutionScale)
                        radius: Math.round(8 * root.resolutionScale)
                        color: kdeDevMouse.containsMouse ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.08)) : (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.03))
                        border.color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.06) : Qt.rgba(0, 0, 0, 0.06)
                        border.width: 1

                        RowLayout {
                            anchors.fill: parent
                            anchors.leftMargin: Math.round(8 * root.resolutionScale)
                            anchors.rightMargin: Math.round(6 * root.resolutionScale)
                            spacing: Math.round(8 * root.resolutionScale)

                            Kirigami.Icon {
                                implicitWidth: Math.max(16, Math.round(18 * root.resolutionScale))
                                implicitHeight: implicitWidth
                                source: {
                                    var t = (modelData.type || "").toLowerCase()
                                    if (t === "tablet") return "tablet-symbolic"
                                    if (t === "laptop" || t === "desktop" || t === "computer") return "computer-symbolic"
                                    return "phone-symbolic"
                                }
                                fallback: Qt.resolvedUrl("../icons/phone-symbolic.svg")
                                isMask: true
                                color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                            }

                            ColumnLayout {
                                Layout.fillWidth: true
                                spacing: 1

                                Text {
                                    text: modelData.name || i18n("Device")
                                    font.pixelSize: Math.max(11, Math.round(12 * root.resolutionScale))
                                    font.weight: Font.DemiBold
                                    color: root.isDarkTheme ? "#ffffff" : "#1a1a1a"
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }

                                Text {
                                    text: (modelData.battery !== undefined && modelData.battery > 0)
                                          ? (modelData.battery + "% " + i18n("Battery") + (modelData.charging ? (" • " + i18n("Charging")) : ""))
                                          : (modelData.reachable ? i18n("Reachable") : i18n("Available"))
                                    font.pixelSize: Math.max(9, Math.round(10 * root.resolutionScale))
                                    color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                                    elide: Text.ElideRight
                                    Layout.fillWidth: true
                                }
                            }

                            // Send File Button
                            Rectangle {
                                implicitWidth: Math.round(72 * root.resolutionScale)
                                implicitHeight: Math.round(24 * root.resolutionScale)
                                radius: height / 2
                                color: kdeSendMouse.containsMouse ? Qt.darker(root.accentColor, 1.15) : root.accentColor

                                RowLayout {
                                    anchors.centerIn: parent
                                    spacing: 3

                                    Kirigami.Icon {
                                        implicitWidth: 10
                                        implicitHeight: 10
                                        source: "document-send-symbolic"
                                        fallback: Qt.resolvedUrl("../icons/document-send-symbolic.svg")
                                        isMask: true
                                        color: root.accentTextColor
                                    }

                                    Text {
                                        text: i18n("Send File")
                                        font.pixelSize: 10
                                        font.weight: Font.Bold
                                        color: root.accentTextColor
                                    }
                                }

                                MouseArea {
                                    id: kdeSendMouse
                                    anchors.fill: parent
                                    hoverEnabled: true
                                    cursorShape: Qt.PointingHandCursor
                                    onClicked: {
                                        kdeconnectActionOverlay.visible = false
                                        if (backend) backend.shareKdeConnect(modelData.id || "", modelData.name || "")
                                    }
                                }
                            }
                        }

                        MouseArea {
                            id: kdeDevMouse
                            anchors.fill: parent
                            anchors.rightMargin: Math.round(76 * root.resolutionScale)
                            hoverEnabled: true
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                kdeconnectActionOverlay.visible = false
                                if (backend) backend.shareKdeConnect(modelData.id || "", modelData.name || "")
                            }
                        }
                    }
                }
            }

            // Empty state if no devices discovered
            Rectangle {
                visible: (!backend || !backend.kdeConnectDevices || backend.kdeConnectDevices.length === 0)
                Layout.fillWidth: true
                implicitHeight: Math.round(44 * root.resolutionScale)
                radius: Math.round(8 * root.resolutionScale)
                color: root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.05) : Qt.rgba(0, 0, 0, 0.03)

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(8 * root.resolutionScale)
                    anchors.rightMargin: Math.round(8 * root.resolutionScale)
                    spacing: 8

                    Kirigami.Icon {
                        implicitWidth: 14
                        implicitHeight: 14
                        source: "kdeconnect-tray-symbolic"
                        fallback: Qt.resolvedUrl("../icons/phone-symbolic.svg")
                        isMask: true
                        color: root.accentColor
                    }

                    Text {
                        text: i18n("No connected devices online")
                        font.pixelSize: Math.max(10, Math.round(11 * root.resolutionScale))
                        color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                        Layout.fillWidth: true
                        elide: Text.ElideRight
                    }

                    Text {
                        text: i18n("Pair…")
                        font.pixelSize: Math.max(10, Math.round(11 * root.resolutionScale))
                        font.weight: Font.Bold
                        color: root.accentColor

                        MouseArea {
                            anchors.fill: parent
                            cursorShape: Qt.PointingHandCursor
                            onClicked: {
                                kdeconnectActionOverlay.visible = false
                                if (backend) backend.openKdeConnect()
                            }
                        }
                    }
                }
            }

            Rectangle {
                Layout.fillWidth: true
                height: 1
                color: root.isDarkTheme ? Qt.rgba(255, 255, 255, 0.08) : Qt.rgba(0, 0, 0, 0.08)
                Layout.leftMargin: 4
                Layout.rightMargin: 4
            }

            // Option: Devices & Details… (Opens full subview)
            Rectangle {
                Layout.fillWidth: true
                implicitHeight: Math.round(34 * root.resolutionScale)
                radius: Math.round(8 * root.resolutionScale)
                color: kdeMoreMouse.containsMouse
                       ? (root.isDarkTheme ? Qt.rgba(1, 1, 1, 0.12) : Qt.rgba(0, 0, 0, 0.07))
                       : "transparent"

                RowLayout {
                    anchors.fill: parent
                    anchors.leftMargin: Math.round(8 * root.resolutionScale)
                    anchors.rightMargin: Math.round(8 * root.resolutionScale)
                    spacing: Math.round(8 * root.resolutionScale)

                    Kirigami.Icon {
                        implicitWidth: Math.max(13, Math.round(14 * root.resolutionScale))
                        implicitHeight: implicitWidth
                        source: "view-list-details-symbolic"
                        isMask: true
                        color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                    }

                    Text {
                        text: i18n("Devices & Details…")
                        font.pixelSize: Math.max(11, Math.round(12 * root.resolutionScale))
                        color: root.isDarkTheme ? "#e0e0e0" : "#1a1a1a"
                        Layout.fillWidth: true
                    }

                    Kirigami.Icon {
                        implicitWidth: 12
                        implicitHeight: 12
                        source: "go-next-symbolic"
                        isMask: true
                        color: root.isDarkTheme ? "#9aa0a6" : "#606770"
                    }
                }

                MouseArea {
                    id: kdeMoreMouse
                    anchors.fill: parent
                    hoverEnabled: true
                    cursorShape: Qt.PointingHandCursor
                    onClicked: {
                        kdeconnectActionOverlay.visible = false
                        if (backend) backend.refreshKdeConnect()
                        root.activeView = "kdeconnect"
                    }
                }
            }
        }
    }

    function toggleLocalSendActionMenu() {
        if (localsendActionOverlay.visible) {
            localsendActionOverlay.visible = false
            return
        }
        powerOverlay.visible = false
        if (typeof kdeconnectActionOverlay !== "undefined" && kdeconnectActionOverlay) kdeconnectActionOverlay.visible = false
        if (typeof toggleLocalSend !== "undefined" && toggleLocalSend) {
            var pt = toggleLocalSend.mapToItem(root, 0, 0)
            var menuW = localsendActionOverlay.width
            var menuH = localsendActionOverlay.height

            var posX = Math.max(root.contentMargin, Math.min(root.width - menuW - root.contentMargin, pt.x))
            var posY = pt.y + toggleLocalSend.height + Math.round(6 * root.resolutionScale)
            if (posY + menuH > root.height - root.contentMargin) {
                posY = pt.y - menuH - Math.round(6 * root.resolutionScale)
            }
            localsendActionOverlay.targetX = posX
            localsendActionOverlay.targetY = Math.max(root.contentMargin, posY)
            localsendActionOverlay.visible = true
        }
    }

    function toggleKdeActionMenu() {
        if (kdeconnectActionOverlay.visible) {
            kdeconnectActionOverlay.visible = false
            return
        }
        powerOverlay.visible = false
        if (typeof localsendActionOverlay !== "undefined" && localsendActionOverlay) localsendActionOverlay.visible = false
        if (typeof toggleKde !== "undefined" && toggleKde) {
            var pt = toggleKde.mapToItem(root, 0, 0)
            var menuW = kdeconnectActionOverlay.width
            var menuH = kdeconnectActionOverlay.height

            var posX = Math.max(root.contentMargin, Math.min(root.width - menuW - root.contentMargin, pt.x))
            var posY = pt.y + toggleKde.height + Math.round(6 * root.resolutionScale)
            if (posY + menuH > root.height - root.contentMargin) {
                posY = pt.y - menuH - Math.round(6 * root.resolutionScale)
            }
            kdeconnectActionOverlay.targetX = posX
            kdeconnectActionOverlay.targetY = Math.max(root.contentMargin, posY)
            kdeconnectActionOverlay.visible = true
        }
    }

    // Transparent dismiss area — clicking anywhere outside either overlay hides them
    MouseArea {
        id: overlayDismiss
        anchors.fill: parent
        z: 98
        visible: powerOverlay.visible || localsendActionOverlay.visible || (typeof kdeconnectActionOverlay !== "undefined" && kdeconnectActionOverlay.visible)
        onClicked: {
            powerOverlay.visible = false
            localsendActionOverlay.visible = false
            if (typeof kdeconnectActionOverlay !== "undefined" && kdeconnectActionOverlay) kdeconnectActionOverlay.visible = false
        }
    }

    // Wi-Fi Sub-View Container
    NetworkView {
        anchors.fill: parent
        visible: root.activeView === "network"
        isDarkTheme: root.isDarkTheme
        accentColor: root.accentColor
        accentTextColor: root.accentTextColor
        palette.highlight: root.accentColor
        palette.highlightedText: root.accentTextColor
        wifiEnabled: backend ? backend.wifiEnabled : true
        hotspotEnabled: backend ? backend.hotspotEnabled : false
        activeSsid: backend ? backend.wifiSsid : ""
        networksModel: (backend && backend.wifiNetworks) ? backend.wifiNetworks : []
        onBackClicked: root.activeView = "main"
        onToggleWifi: if (backend) backend.toggleWifi(enabled)
        onConnectToSsid: function(ssid) { if (backend) backend.connectWifi(ssid) }
        onDisconnectClicked: function(ssid) { if (backend) backend.disconnectWifi(ssid) }
        onRefreshClicked: if (backend) backend.refreshWifi()
    }

    // Bluetooth Sub-View Container
    BluetoothView {
        anchors.fill: parent
        visible: root.activeView === "bluetooth"
        isDarkTheme: root.isDarkTheme
        accentColor: root.accentColor
        accentTextColor: root.accentTextColor
        palette.highlight: root.accentColor
        palette.highlightedText: root.accentTextColor
        btEnabled: backend ? backend.btEnabled : true
        isScanning: backend ? backend.btScanning : false
        devicesModel: (backend && backend.btDevices) ? backend.btDevices : []
        onBackClicked: root.activeView = "main"
        onToggleBt: if (backend) backend.toggleBluetooth(enabled)
        onToggleConnectDevice: if (backend) backend.toggleBtDevice(mac, currentlyConnected)
        onPairClicked: function(mac) { if (backend) backend.pairBtDevice(mac) }
        onUnpairClicked: function(mac) { if (backend) backend.unpairBtDevice(mac) }
        onOpenSettingsClicked: if (backend) backend.openBluetoothSettings()
        onScanClicked: if (backend) backend.scanBluetooth()
    }

    // KDE Connect Sub-View Container
    KdeConnectView {
        anchors.fill: parent
        visible: root.activeView === "kdeconnect"
        isDarkTheme: root.isDarkTheme
        accentColor: root.accentColor
        accentTextColor: root.accentTextColor
        palette.highlight: root.accentColor
        palette.highlightedText: root.accentTextColor
        backend: root.backend
        devicesModel: (backend && backend.kdeConnectDevices) ? backend.kdeConnectDevices : []
        onBackClicked: root.activeView = "main"
        onRefreshClicked: if (backend) backend.refreshKdeConnect()
        onRingClicked: function(devId) { if (backend) backend.ringKdeConnect(devId) }
        onPingClicked: function(devId) { if (backend) backend.pingKdeConnect(devId) }
        onShareClicked: function(devId, devName) { if (backend) backend.shareKdeConnect(devId, devName) }
        onSmsClicked: function() { if (backend) backend.smsKdeConnect() }
        onBrowseClicked: function(devId) { if (backend) backend.browseKdeConnect(devId) }
        onPairClicked: function(devId) { if (backend) backend.pairKdeConnect(devId) }
        onUnpairClicked: function(devId) { if (backend) backend.unpairKdeConnect(devId) }
        onOpenSettingsClicked: if (backend) backend.openKdeConnect()
    }

    // Send Local (LocalSend) Sub-View Container
    LocalSendView {
        anchors.fill: parent
        visible: root.activeView === "localsend"
        isDarkTheme: root.isDarkTheme
        accentColor: root.accentColor
        accentTextColor: root.accentTextColor
        palette.highlight: root.accentColor
        palette.highlightedText: root.accentTextColor
        backend: root.backend
        devicesModel: (backend && backend.localsendDevices) ? backend.localsendDevices : []
        onBackClicked: {
            if (backend) backend.clearLocalSendStagedFiles()
            root.activeView = "main"
        }
        onRefreshClicked: if (backend) backend.refreshLocalSend()
        onOpenLocalSendClicked: if (backend) backend.openLocalSend()
        onBrowseFilesClicked: if (backend) backend.browseLocalSendFiles()
        onClearStagedFilesClicked: if (backend) backend.clearLocalSendStagedFiles()
        onToggleReceiveClicked: if (backend) backend.toggleLocalSendReceive()
        onSendToPeerClicked: function(peerIp, peerPort, peerName, filePath) {
            if (backend) backend.sendLocalSendToPeer(peerIp, peerPort, peerName, filePath)
        }
    }

    // Power Profile Sub-View Container
    PowerView {
        anchors.fill: parent
        visible: root.activeView === "power"
        isDarkTheme: root.isDarkTheme
        accentColor: root.accentColor
        accentTextColor: root.accentTextColor
        palette.highlight: root.accentColor
        palette.highlightedText: root.accentTextColor
        currentProfile: backend ? backend.powerProfile : "balanced"
        onBackClicked: root.activeView = "main"
        onSelectProfile: function(profile) {
            if (backend) backend.setPowerProfile(profile)
        }
    }

    // Do Not Disturb Sub-View Container
    DndView {
        anchors.fill: parent
        visible: root.activeView === "dnd"
        isDarkTheme: root.isDarkTheme
        accentColor: root.accentColor
        accentTextColor: root.accentTextColor
        palette.highlight: root.accentColor
        palette.highlightedText: root.accentTextColor
        dndEnabled: backend ? backend.dndEnabled : false
        dndMode: backend ? backend.dndMode : "until_off"
        dndUntilText: backend ? backend.dndUntilText : ""
        onBackClicked: root.activeView = "main"
        onToggleDnd: function(active) {
            if (backend) backend.toggleDnd(active)
        }
        onSelectOption: function(mode) {
            if (backend) backend.setDndMode(mode)
        }
    }

    // Camera Sub-View Container
    CameraView {
        anchors.fill: parent
        visible: root.activeView === "camera"
        isDarkTheme: root.isDarkTheme
        accentColor: root.accentColor
        accentTextColor: root.accentTextColor
        palette.highlight: root.accentColor
        palette.highlightedText: root.accentTextColor
        cameraBlocked: backend ? backend.cameraBlocked : false
        cameraApps: (backend && backend.cameraApps) ? backend.cameraApps : []
        onBackClicked: root.activeView = "main"
        onToggleCamera: if (backend) backend.toggleCamera()
        onRefreshClicked: if (backend) backend.refreshCamera()
        onStopApp: function(pid) {
            if (backend) backend.stopCameraApp(pid)
        }
    }

    // Microphone Sub-View Container
    MicrophoneView {
        anchors.fill: parent
        visible: root.activeView === "microphone"
        isDarkTheme: root.isDarkTheme
        accentColor: root.accentColor
        accentTextColor: root.accentTextColor
        palette.highlight: root.accentColor
        palette.highlightedText: root.accentTextColor
        micMuted: backend ? backend.micMuted : false
        micApps: (backend && backend.micApps) ? backend.micApps : []
        onBackClicked: root.activeView = "main"
        onToggleMic: if (backend) backend.toggleMic()
        onRefreshClicked: if (backend) backend.refreshMic()
        onStopApp: function(pid) {
            if (backend) backend.stopMicApp(pid)
        }
    }

    // Location Sub-View Container
    LocationView {
        anchors.fill: parent
        visible: root.activeView === "location"
        isDarkTheme: root.isDarkTheme
        accentColor: root.accentColor
        accentTextColor: root.accentTextColor
        palette.highlight: root.accentColor
        palette.highlightedText: root.accentTextColor
        locationEnabled: backend ? backend.locationEnabled : false
        locationApps: (backend && backend.locationApps) ? backend.locationApps : []
        onBackClicked: root.activeView = "main"
        onToggleLocation: if (backend) backend.toggleLocation()
        onRefreshClicked: if (backend) backend.refreshLocation()
        onStopApp: function(pid) {
            if (backend) backend.stopLocationApp(pid)
        }
    }

    // Hotspot Sub-View Container
    HotspotView {
        anchors.fill: parent
        visible: root.activeView === "hotspot"
        isDarkTheme: root.isDarkTheme
        accentColor: root.accentColor
        accentTextColor: root.accentTextColor
        palette.highlight: root.accentColor
        palette.highlightedText: root.accentTextColor
        hotspotEnabled: backend ? backend.hotspotEnabled : false
        hotspotSsid: (backend && backend.hotspotSsid) ? backend.hotspotSsid : "Hotspot"
        hotspotPassword: (backend && backend.hotspotPassword) ? backend.hotspotPassword : ""
        hotspotClients: (backend && backend.hotspotClients) ? backend.hotspotClients : []
        onBackClicked: root.activeView = "main"
        onToggleHotspot: if (backend) backend.toggleHotspot(!backend.hotspotEnabled)
        onRefreshClicked: if (backend) backend.refreshHotspot()
        onOpenSettingsClicked: if (backend) backend.openHotspotSettings()
    }

    // Widget Settings Sub-View Container
    WidgetSettingsView {
        anchors.fill: parent
        visible: root.activeView === "settings"
        backend: root.backend
        isDarkTheme: root.isDarkTheme
        accentColor: root.accentColor
        palette.highlight: root.accentColor
        palette.highlightedText: root.accentTextColor
        onBackClicked: root.activeView = "main"
        onOpenWindowClicked: if (backend && backend.openWidgetSettings) backend.openWidgetSettings()
    }

    // Volume & Audio Mixer Sub-View Container
    VolumeView {
        anchors.fill: parent
        visible: root.activeView === "volume"
        backend: root.backend
        isDarkTheme: root.isDarkTheme
        accentColor: root.accentColor
        palette.highlight: root.accentColor
        palette.highlightedText: root.accentTextColor
        resolutionScale: root.resolutionScale
        onBackClicked: root.activeView = "main"
    }

    // Display & Brightness Sub-View Container
    BrightnessView {
        anchors.fill: parent
        visible: root.activeView === "brightness"
        backend: root.backend
        isDarkTheme: root.isDarkTheme
        accentColor: root.accentColor
        palette.highlight: root.accentColor
        palette.highlightedText: root.accentTextColor
        resolutionScale: root.resolutionScale
        onBackClicked: root.activeView = "main"
    }
}
