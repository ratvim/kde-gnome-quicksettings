#!/usr/bin/env bash
# ==============================================================================
# Packager for GNOME Quick Settings Applet for KDE Plasma 6
# Produces: org.kde.plasma.gnomequicksettings.plasmoid
# ==============================================================================

set -e

APPLET_ID="org.kde.plasma.gnomequicksettings"
SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUTPUT_FILE="${SCRIPT_DIR}/${APPLET_ID}.plasmoid"

echo "==> Packaging ${APPLET_ID} into ${OUTPUT_FILE}..."

find_qt6_moc() {
    for bin in \
        /usr/lib/qt6/moc \
        /usr/lib64/qt6/moc \
        /usr/libexec/qt6/moc \
        /usr/lib/qt6/libexec/moc \
        /usr/lib/x86_64-linux-gnu/qt6/libexec/moc \
        /usr/lib/aarch64-linux-gnu/qt6/libexec/moc \
        moc-qt6 \
        moc; do
        if [ -x "$bin" ] || command -v "$bin" >/dev/null 2>&1; then
            echo "$bin"
            return 0
        fi
    done
    return 1
}

# Build C++ QML helper plugin if source is present
if [ -f "${SCRIPT_DIR}/plugin/plugin.cpp" ]; then
    echo "==> Building C++ QML plugin..."
    mkdir -p "${SCRIPT_DIR}/contents/ui/plugin"
    MOC_BIN="$(find_qt6_moc)" || { echo "❌ Could not find Qt6 moc binary"; exit 1; }
    "$MOC_BIN" "${SCRIPT_DIR}/plugin/plugin.cpp" -o "${SCRIPT_DIR}/plugin/plugin.moc"

    if command -v pkg-config >/dev/null 2>&1 && pkg-config --exists Qt6Core Qt6Gui Qt6Qml Qt6Quick KF6WindowSystem 2>/dev/null; then
        QT_FLAGS="$(pkg-config --cflags --libs Qt6Core Qt6Gui Qt6Qml Qt6Quick KF6WindowSystem)"
        # shellcheck disable=SC2086
        g++ -shared -fPIC -std=c++17 \
            "${SCRIPT_DIR}/plugin/plugin.cpp" \
            -o "${SCRIPT_DIR}/contents/ui/plugin/libgnomequicksettingsplugin.so" \
            $QT_FLAGS
    else
        g++ -shared -fPIC -std=c++17 \
            -I/usr/include/qt6 -I/usr/include/qt6/QtCore -I/usr/include/qt6/QtGui -I/usr/include/qt6/QtQml -I/usr/include/qt6/QtQuick \
            -I/usr/include/KF6/KWindowSystem -I/usr/include/KF6 \
            "${SCRIPT_DIR}/plugin/plugin.cpp" \
            -o "${SCRIPT_DIR}/contents/ui/plugin/libgnomequicksettingsplugin.so" \
            -lQt6Core -lQt6Gui -lQt6Qml -lQt6Quick -lKF6WindowSystem
    fi
    echo "module GnomeQuickSettingsPlugin" > "${SCRIPT_DIR}/contents/ui/plugin/qmldir"
    echo "plugin gnomequicksettingsplugin" >> "${SCRIPT_DIR}/contents/ui/plugin/qmldir"
fi

# Ensure backend scripts are executable
chmod +x "${SCRIPT_DIR}/contents/scripts/"*.sh 2>/dev/null || true

# Remove old bundle if exists
rm -f "${OUTPUT_FILE}"

cd "${SCRIPT_DIR}"

# Create zip bundle matching KDE Plasma 6 Plasmoid specification
zip -r "${OUTPUT_FILE}" \
    metadata.json \
    contents/ \
    -x "*.git*" "*.DS_Store*" "*__pycache__*" "*.swp" "metadata.desktop"

echo "✅ Package created successfully: ${OUTPUT_FILE} ($(du -h "${OUTPUT_FILE}" | cut -f1))"
