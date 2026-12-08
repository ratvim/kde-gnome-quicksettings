# 🎛️ GNOME Quick Settings for KDE Plasma 6

[![KDE Plasma](https://img.shields.io/badge/KDE%20Plasma-6.0%2B-blue.svg)](https://kde.org/plasma-desktop/)
[![Qt](https://img.shields.io/badge/Qt-6-41CD52.svg)](https://www.qt.io/)
[![Platform](https://img.shields.io/badge/Display%20Server-Wayland%20%7C%20X11-orange.svg)]()
[![Release](https://img.shields.io/badge/Release-v1.3.2-success.svg)]()
[![License](https://img.shields.io/badge/License-GPL--3.0-lightgrey.svg)](LICENSE)
[![Donate](https://img.shields.io/badge/Donate-PayPal-00457C.svg)](https://paypal.me/VimleshRaturi)

A modern, pixel-perfect GNOME 43+ style **Quick Settings Control Center** applet built natively for **KDE Plasma 6**. Featuring glassmorphic 24px curved cards, uniform capsule pill toggles, smooth rounded sliders, expandable sub-drawers, user profile header, resolution & DPI responsive scaling engine, and an optional C++ compositor effect helper with graceful pure-QML fallback.

---

## 🧩 Distribution & Stack Compatibility

- **Minimum Supported Stack**: **KDE Plasma 6.3+** · **Qt 6.8+** · **KDE Frameworks 6.14+** (tested up to **Plasma 6.8** / **Qt 6.12**).

| Distribution | Plasma | Qt 6 | KF6 | Status |
|---|---|---|---|---|
| **Debian 13 (Trixie)** | 6.3+ | 6.8+ | 6.14+ | Supported |
| **Kubuntu 25.04 / 26.04 LTS** | 6.3 / 6.6 | 6.8 / 6.10.2 | 6.14+ / 6.24 | Supported |
| **Fedora 43 / 44 / 45 KDE** | 6.4–6.7.5 | 6.9–6.11.2 | 6.23–6.31 | Supported |
| **openSUSE Leap 16 / Tumbleweed** | 6.4–6.8 | 6.8–6.12 | 6.14+ | Supported |
| **Arch / Manjaro / KDE Neon / Bazzite** | 6.5–6.8 | 6.10–6.12 | 6.22+ | Supported |

- **Zero-crash KDE Store install**: `WindowHelper` loads dynamically with a pure-QML fallback, so `.plasmoid` installs work out of the box across every Qt 6 minor version.
- **Optional local C++ blur-mask build** (for native KWin rounded blur-behind on Qt `< 6.12` via `./install.sh`):
  - **Fedora**: `sudo dnf install gcc-c++ qt6-qtbase-devel qt6-qtdeclarative-devel kf6-kwindowsystem-devel zip pkgconf-pkg-config`
  - **Debian / Kubuntu**: `sudo apt install g++ qt6-base-dev qt6-declarative-dev libkf6windowsystem-dev zip pkg-config`
  - **openSUSE**: `sudo zypper install gcc-c++ qt6-base-devel qt6-declarative-devel kf6-kwindowsystem-devel zip pkg-config`
  - **Arch**: `sudo pacman -S gcc qt6-base qt6-declarative kwindowsystem zip pkgconf`

---

## 🚀 What's New in v1.3.2

- 🌐 **Multi-Distro CLI & Build Tooling**: Added `qdbus-qt6` / multi-path Qt6 `qdbus` discovery across Fedora, Debian/Kubuntu, openSUSE, Arch, and NixOS (`power.sh`, `brightness.sh`, `devices.sh`, `network.sh`), plus cross-distro Qt6 `moc` and `pkg-config` detection in `package.sh` and `install.sh`.

---

## 🚀 Highlights from v1.3.1

- 🛠️ **Cross-Distro Qt Compatibility Fix (Issue #1)**:
  - Fixed `"Type FullRepresentation unavailable"` on Fedora 44/45 (`Qt 6.11.2`) and other distributions running Qt `< 6.12`.
  - The optional `WindowHelper` C++ blur/mask plugin now loads dynamically with a safe pure-QML fallback (`removePlasmaBackground()`), so the KDE Store package works out of the box across Plasma 6 / Qt 6 versions. (Run `./install.sh` from git if you want to compile `libgnomequicksettingsplugin.so` locally for native KWin rounded blur-behind on Qt `< 6.12`.)

---

## 🚀 Highlights from v1.3.0

- ✨ **In-Popup Edit Mode (Drag-and-Drop + Per-Tile Resizing)**:
  - Reorder quick setting toggles directly inside the drawer via drag-and-drop.
  - Toggle individual tiles between **Full Size** (capsule pill) and **Half Size** (compact cylinder) (`tileShapes`).
- 🎨 **Custom Accent Color Schemes**:
  - Pick System Highlight or custom color palettes directly from Widget Settings (`accentColorScheme`).
- 📡 **Hotspot Connected Clients List (`HotspotView.qml`)**:
  - View live connected client devices (name, IP, MAC) and jump straight to KDE Hotspot settings.
- 🔵 **Bluetooth Pair / Connect / Unpair & Symbolic Icons (`BluetoothView.qml`)**:
  - Full Pair, Connect, Disconnect, and Unpair device controls with active scanning and clean symbolic icons.
- 📤 **LocalSend Flatpak & Direct File Staging (`LocalSendView.qml`)**:
  - Flatpak LocalSend detection, staged multi-file summary card, target peer selection, and Night Light KWin synchronization fixes.

---

## 🚀 Previous Release Highlights (v1.2.2)

- 📱 **Dual Independent Toggles for Both KDE Connect & Send Local (LocalSend)**:
  - Both **KDE Connect** (phone sync, battery %, SMS, remote ring, SFTP) and **Send Local** (LocalSend high-speed local network file transfer) now coexist simultaneously as distinct, independent toggles in the Quick Settings grid and panel capsule.
  - **Dedicated Sub-Views**:
    - `activeView = "kdeconnect"` (`KdeConnectView.qml`): Pure KDE Connect view with paired mobile devices, battery levels, phone ringing, and SMS/browse actions.
    - `activeView = "localsend"` (`LocalSendView.qml`): Dedicated LocalSend view with live daemon status (Port 53317), direct "Send Files / Media…" action (KDE `kdialog` multi-file picker), desktop app launcher, and nearby LAN peer discovery.
  - **Independent Visibility Controls**: Users can independently show or hide KDE Connect and Send Local tiles and capsule icons in settings.

---

## 🚀 Previous Release Highlights (v1.2.1)

- ☀️ **Dedicated Display & Brightness Sub-View (`BrightnessView.qml`)**:
  - Added an expand button (`go-next-symbolic`) next to the Brightness slider that opens a full, dedicated sub-view matching the volume and network sub-view pattern.
  - **Strict Nomenclature Alignment with KDE System Display Settings (`kcm_kscreen`)**:
    - **Screen brightness**: Primary curved slider (0%–100%).
    - **Adaptive Backlight Modulation**: Dedicated curved slider (level 0 to 4) directly modulating screen backlight through KWin / KScreen.
    - **Color profile:** Segmented options matching native settings (`None` and `Built-in`).
    - **sRGB color intensity**: Calibration curved slider (0%–100%) that only appears when Color profile is set to `Built-in`, automatically hiding when set to `None`.
  - **Clean & Minimal Bar Design**: Avoids excess UI clutter by displaying only the clean slider bars that exist in KDE global settings.
  - **Display Configuration Shortcut**: One-click action button redirecting to KDE System Display Settings (`kcmshell6 kcm_kscreen`).
  - Standard navigation with `<` back button to return to the main toggles view.

- 🔊 **Volume View Setting Button Cleanup**:
  - Removed duplicate header icon button from the Volume expanded view, leaving a single descriptive setting button at the bottom of the page.

---

## 🚀 Previous Release Highlights (v1.2.0)

- 📱 **Dynamic Connectivity Application Detection (KDE Connect & Send File)**:
  - Backend dynamically detects whether `kdeconnect` and/or Send File tools are installed on the system and presents only available utilities in the configuration settings.
  - Full isolation of Send File state, target devices, and actions from KDE Connect.

---

## 🚀 Previous Release Highlights (v1.1.9)

- 🔊 **Dedicated Volume & Audio Stream Mixer Sub-View (`VolumeView.qml`)**:
  - Replaced inline accordion expansion with a dedicated, full-width sub-view accessed via a clean `>` chevron button next to the volume slider.
  - Keeps the main Quick Settings drawer compact without pushing brightness sliders, toggles, or media players downwards.
  - **Comprehensive Audio Control**: Includes master output volume slider with live mute toggle, per-application playback streams (Firefox, Spotify, Chrome, games, etc.) with independent sliders and mute controls, output device (sink) selection with default switcher, input device (microphone) level controls, and a direct shortcut to KDE Global Sound Settings (`kcm_pulseaudio`).
  - Standard sub-view header with `<` back navigation button to return to the main toggles view.

- 💬 **Capsule Indicator Mouse Hover Status Tooltips (`StatusToolTip.qml`)**:
  - Hovering over indicators in the panel capsule pill now displays a native, floating status popup with real-time hardware status:
    - **Battery**: Percentage, power adapter connection state, charging indicator, and visual fill progress bar.
    - **Volume**: Current percentage, active output sink name, muted status, and volume level progress bar.
    - **Wi-Fi**: Connected SSID name, signal strength percentage, and signal quality bar.
    - **Bluetooth**: Connected device name and battery level.
    - **Privacy (Camera / Microphone / Location)**: Formatted list of application names currently accessing the camera, recording microphone audio, or querying geolocation.
    - **Night Light**: Color temperature status (active vs off).
    - **Do Not Disturb**: Active alert state and "until" time.
    - **Wi-Fi Hotspot**: Hotspot SSID and password.
    - **Power Profile**: Active performance, balanced, or power saver mode.
    - **KDE Connect**: Device name, battery level, and sync state.
  - **Edge-Aware Positioning**: Built as real native top-level windows using `PlasmaCore.Dialog.Tooltip` that automatically appear outside the panel (below top panels, above bottom panels, and to the left/right of vertical side panels).
  - Suppressed default Plasma desktop applet tooltips to prevent popup collisions.

- 🌓 **Full Dynamic Dark & Light Theme Adaptation**:
  - Decoupled tooltip window colors from panel colors, ensuring tooltip icons render in high-contrast dark charcoal (`#1a1a1a`) on light cards during light theme (BreezeLight), eliminating invisible white-on-white icons.
  - Panel status capsule (`CompactRepresentation.qml`) dynamically follows `root.isDarkTheme`: capsule icons, battery text, and borders render in white (`#f6f8fa`) in dark theme and dark charcoal (`#1a1a1a`) in light theme.
  - Dark Style capsule indicator dynamically switches symbols: displays Moon (`weather-clear-night-symbolic`) in dark mode and Sun (`weather-clear-symbolic`) in light mode, remaining visible in both modes when enabled.
  - Fixed battery percentage text and empty fallback arrow color binding so they never invert to black on dark panels.

- 💖 **"Support Me" Configuration Page & In-App Card (`ConfigSupport.qml`)**:
  - Added a dedicated "Support Me" category to the native Plasma Plasmoid configuration dialog with developer bio and donation links.
  - Integrated PayPal donation button (`https://paypal.me/VimleshRaturi`), selectable URL link, and one-click copy-to-clipboard action.
  - Added matching "Support Development" card in `WidgetSettingsView.qml`.

- 🎨 **Adaptive Panel Background, Transparency & KWin Blur Synchronization**:
  - The expanded Quick Settings control center now dynamically tracks and adopts the background color, transparency/opacity, and blur of whichever panel it is attached to.
  - **Full Native Plasma 6 & Custom Colorizer Support**: Automatically detects native Plasma 6 panel modes (`Translucent`, `Adaptive`, `Opaque`) as well as third-party panel colorizers (e.g. `luisbocanegra.panel.colorizer` presets including `Transparent`).
  - **Pixel-Perfect Blur & Background Contrast**: Restricts KWin compositor blur behind window and background contrast strictly inside the 24px curved card mask with zero corner bleed or rectangular halos.
  - **Dynamic Luminance & Contrast Adaptation**: Automatically evaluates background luminance and switches text, icons, and control contrast between dark and light themes to match custom panel backgrounds.

---

## 🚀 Previous Release Highlights (v1.1.2)

- 📐 **Resolution & DPI Responsive Scaling Engine Across All Displays**:
  - Implemented automatic, multi-factor responsive scaling for the expanded Quick Settings control center across any monitor resolution, aspect ratio, or fractional scaling configuration without requiring manual adjustments.
  - Dynamically calculates `resolutionScale` combining normalized viewport resolution (1080p reference, clamped against 16:9 equivalent to eliminate horizontal distortion on ultrawide monitors) with system `Kirigami.Units.gridUnit` DPI metrics, smoothly clamped between `0.85` (low-resolution displays) and `1.50` (4K UHD displays).
  - Automatically bounds popup width (`responsiveWidth`), corner radii, content margins, tile spacing, and slider heights:
    - **720p / 768p / 800p (Steam Deck, compact displays)**: Panel width scales down cleanly (~347px), preventing the widget from overwhelming small displays while keeping all controls readable.
    - **1080p (Standard Full HD)**: Native 390px panel width and standard 176px 2-column tiles.
    - **1440p / 2K / Ultrawide**: Scales smoothly to ~520px width, expanding tiles and typography proportionally.
    - **4K UHD (3840x2160)**: Scales to ~566px width with enlarged touch/click targets and proportional font sizes, eliminating the tiny popup issue on high-DPI displays.
  - **Dynamic Two-Column Tile Grid**:
    - `tileWidth()` evaluates available width in real time (`Math.floor((responsiveWidth - 2 * contentMargin - tileSpacing) / 2)`), ensuring tiles always fill the panel grid with zero gaps or awkward wrapping.
  - **Viewport Clamping & Safe Scrolling**:
    - Panel height is clamped against `maxScreenSafeHeight` (`screenHeight - 64`), paired with `ScrollView` (`ScrollBar.vertical.policy: ScrollBar.AsNeeded`) to guarantee popup contents never clip outside physical desktop boundaries.

- 📡 **Concurrent Wi-Fi Client & Hotspot Coexistence Support**:
  - Removed artificial mutual exclusivity between Wi-Fi Station and Hotspot across backend scripts and UI representations.
  - Added smart multi-interface detection (`get_wifi_devices()`, `get_hotspot_device()`). On multi-adapter systems or setups with virtual AP interfaces, Wi-Fi client and Hotspot operate concurrently without terminating each other.
  - Updated the panel status capsule and expanded Quick Settings tiles to display both Wi-Fi and Hotspot active states and connection details simultaneously.

- 🔄 **Hotspot Configuration & KDE Global Settings Bidirectional Synchronization**:
  - Resolved credential desynchronization between KDE Global Settings (`kcm_mobile_hotspot` / `~/.config/plasma-nm`) and Quick Settings / NetworkManager.
  - Automatically queries and prioritizes authoritative Hotspot credentials (`HotspotName`, `HotspotPassword`) from `~/.config/plasma-nm` whenever status is polled or displayed, keeping NetworkManager's profile immediately aligned.
  - Added an inline credential editor to `HotspotView.qml` allowing users to configure both SSID and Password directly within Quick Settings whether the Hotspot is currently active or inactive.
  - Saving changes via `set_hotspot_credentials` atomically updates `~/.config/plasma-nm`, modifies the NetworkManager `Hotspot` connection, and dynamically reapplies settings if broadcasting is active.

- 💎 **Panel Status Capsule High-Contrast Theme Contrast & Icon Tinting Fix**:
  - Explicitly configured `Kirigami.Theme.colorSet: Kirigami.Theme.Complementary` on the panel status capsule pill.
  - Ensures panel indicators always render in crisp, high-contrast theme foreground (`#fcfcfc` / white) even when the system application color scheme is set to `BreezeLight`.
  - Prevents indicators from resolving to `#1a1a1a` (charcoal black on dark panels).
  - Resolved KDE Breeze dual-color SVG rendering (`camera-off-symbolic`, etc.) where hardcoded `#232629` was bypassing mask tinting, rendering as pitch black.
  - Inactive, muted, or blocked indicators now consistently render in soft light grey (`45%` alpha), remaining clearly visible under all desktop themes.
  - Bundled clean fallback SVGs (`contents/icons/camera-off-symbolic.svg`).

---

## 🚀 Previous Release Highlights (v1.1.1)

- ᛒ **Direct Native Bluetooth Device Pairing**:
  - Streamlined **"Pair New Device"** action invoking KDE Plasma's native Bluetooth pairing interface for reliable two-way mobile device pairing verification.
- 🧹 **Removed LocalSend Integration**:
  - Removed LocalSend tile toggle and panel status capsule indicator to focus Quick Settings strictly on native desktop hardware and privacy controls.
- ⚙️ **Standardized Default 12-Toggle Layout**:
  - Standardized default 2-column grid: Wi-Fi, Bluetooth, Location, Microphone, Camera, KDE Connect, Dark Style, Night Light, Airplane Mode, Do Not Disturb, Hotspot, and Power Profiles.
- 🔊 **Volume Slider Track & Unmute Behavior**:
  - Clicking or dragging anywhere on the volume slider track while muted immediately un-mutes the audio and sets the volume to that percentage instead of snapping back to 0%.
- 📸 **Universal Screenshot Tool Integration**:
  - Quick screenshot capture button in the expanded Quick Settings header supporting Spectacle, GNOME Screenshot, Flameshot, Ksnip, XFCE Screenshooter, Scrot, and Grim/Slurp with detached process execution.
  - Automatically detects and displays only utilities installed on the system in both the widget settings drawer and Plasma configuration dialog.
- 📱 **Configurable Device Sharing & Connectivity (KDE Connect & Send Local)**:
  - Configuration option to choose between **KDE Connect** (full remote phone synchronization) and **Send Local** (LocalSend high-speed local network file transfer).
  - Automatically detects and displays only connectivity applications that are installed on your system in both the widget settings drawer and Plasma configuration dialog.
  - Full isolation between modes: when Send Local is selected, all options and target devices in the toggle and sub-view are dedicated solely to LocalSend, showing local network daemon status, LAN discovery, and direct native file forwarding.

---

## ✨ Features

- **Glassmorphic Curved Card (`radius: 24px`)**:
  - Unified aesthetic inspired by GNOME 43/44/45/46 Quick Settings.
  - Native C++ `WindowHelper` plugin communicates directly with `KWindowEffects` and `QWindow` to eliminate rectangular compositor blur artifacts on both Wayland and X11.
  - Dynamically calculates height and margins to adapt precisely to the number of visible toggles.
- **Resolution & DPI Responsive Scaling Engine**:
  - Smooth scaling from compact 720p/Steam Deck displays (~347px width) up to 4K UHD workstations (~566px width).
  - Dynamic 2-column tile geometry calculation and viewport-safe scrolling.
- **User Profile Header**:
  - Displays user avatar, real name, and system role (`Administrator` / `Standard`).
  - Quick action buttons: System Settings, Lock Screen, and Power / Session menu.
  - Live battery percentage badge with dynamic charging indicator.
- **Dual Curved Sliders (`radius: 22px`)**:
  - **Audio Volume**: Continuous pill track with mute toggle icon and percentage readout (supports PipeWire WirePlumber, PulseAudio, and ALSA).
  - **Display Brightness**: Smooth rounded slider with dynamic brightness icon (via `brightnessctl` or DBus).
- **2-Column Pill Toggles**:
  - 📶 **Wi-Fi**: Status, active SSID name, and expandable network drawer.
  - ᛒ **Bluetooth**: Power toggle, connected device status, and expandable pairing drawer with direct native pairing.
  - 📍 **Location**: Privacy toggle for location services.
  - 📷 **Camera**: Multi-layer privacy kill-switch with expandable `>` sub-drawer displaying active webcam applications, live status indicators, and process termination controls.
  - 🎙️ **Microphone**: Quick mute / un-mute toggle.
  - 📱 **KDE Connect**: Paired phone status with quick ping, ring, SMS, file browse, and photo share actions.
  - 🌙 **Dark Style**: Instant desktop theme switcher between Light and Dark mode.
  - 🌅 **Night Light**: Blue light filter toggle.
  - ✈️ **Airplane Mode**: Wireless radio kill-switch.
  - 🔕 **Do Not Disturb**: Notification suppression with preset duration timers.
  - 📡 **Hotspot**: Concurrent Wi-Fi/Hotspot support with inline SSID & password configuration drawer synchronized bidirectionally with KDE Plasma System Settings.
  - ⚡ **Power Profile**: Performance, Balanced, and Power Saver switcher.
- **Expandable Sub-Drawers**:
  - Detailed sub-menus for Wi-Fi networks, Bluetooth devices, Hotspot configuration, Camera active applications, KDE Connect actions, Power profiles, and Do Not Disturb durations with smooth transitions and consistent typography.
- **Panel Status Capsule**:
  - Compact representation on the KDE panel with `Complementary` shell styling, displaying active Wi-Fi, Hotspot, Bluetooth, Audio Volume, Battery percentage, and privacy indicators with high-contrast theme tinting.

---

## 📋 Prerequisites & Dependencies

To build and run this applet, your system must have the following dependencies installed.

### 1. Build-Time Dependencies
Required to compile the bundled C++ QML helper plugin (`libgnomequicksettingsplugin.so`) and package the plasmoid:

| Dependency | Purpose |
| :--- | :--- |
| **`g++`** (or `clang++`) | C++ compiler with C++17 support |
| **`qt6-base-dev`** / **`qt6-base-devel`** | Qt 6 core development headers & libraries |
| **`qt6-declarative-dev`** / **`qt6-declarative-devel`** | Qt 6 QML / Quick headers and `moc` meta-object compiler |
| **`libkf6windowsystem-dev`** / **`kf6-kwindowsystem-devel`** | KDE Frameworks 6 `KWindowEffects` for compositor control |
| **`kpackagetool6`** (optional, recommended) | Registers and updates the Plasmoid in Plasma 6 |
| **`zip`** | Generates the distributable `.plasmoid` archive |

### 2. Runtime Dependencies
Required by system scripts in `contents/scripts/` to query status and toggle system hardware:

| Tool | Package | Required For |
| :--- | :--- | :--- |
| **`nmcli`** | `network-manager` / `networkmanager` | Wi-Fi scanning, connection, and Hotspot management |
| **`bluetoothctl`** | `bluez` / `bluez-utils` | Bluetooth adapter power and device management |
| **`wpctl`** or **`pactl`** | `wireplumber` or `pulseaudio-utils` | Audio volume and mute control |
| **`brightnessctl`** | `brightnessctl` | Display backlight brightness adjustment |
| **`upower`** | `upower` | Battery status and charging information |
| **`powerprofilesctl`** | `power-profiles-daemon` | Power profile switching (Performance/Balanced/Saver) |
| **`kdeconnect-cli`** | `kdeconnect` | Phone integration (ring, SMS, ping, file browsing) |

---

## 📦 Package Installation by Distribution

Run the single command below for your Linux distribution to install all build and runtime dependencies:

### 🔹 Arch Linux / Manjaro / EndeavourOS
```bash
sudo pacman -S --needed \
    base-devel gcc zip \
    qt6-base qt6-declarative \
    kf6-kwindowsystem kpackage \
    networkmanager bluez-utils brightnessctl \
    wireplumber upower power-profiles-daemon kdeconnect
```

### 🔹 Fedora 40+ / RHEL 10
```bash
sudo dnf install -y \
    gcc-c++ zip \
    qt6-qtbase-devel qt6-qtdeclarative-devel \
    kf6-kwindowsystem-devel kf6-kpackage \
    NetworkManager bluez brightnessctl \
    wireplumber upower power-profiles-daemon kde-connect
```

### 🔹 Ubuntu 24.04 LTS+ / Kubuntu / Debian 13+
```bash
sudo apt update && sudo apt install -y \
    build-essential g++ zip \
    qt6-base-dev qt6-declarative-dev \
    libkf6windowsystem-dev kpackagetool6 \
    network-manager bluez brightnessctl \
    wireplumber upower power-profiles-daemon kdeconnect
```

### 🔹 openSUSE Tumbleweed / Leap 16+
```bash
sudo zypper install -y \
    gcc-c++ zip \
    qt6-base-devel qt6-declarative-devel \
    kf6-kwindowsystem-devel kf6-kpackage-devel \
    NetworkManager bluez-util brightnessctl \
    wireplumber upower power-profiles-daemon kdeconnect-kde
```

---

## 🚀 Installation & Setup

### 1. Clone & Install
Clone the repository (or extract the source directory) and run the automated installer:
```bash
cd kde_gnome_tray
chmod +x install.sh
./install.sh
```

The installer will:
1. Validate all required build tools (`g++`, `moc`, `zip`).
2. Warn if any optional runtime tools (`nmcli`, `bluetoothctl`, `brightnessctl`, audio) are missing.
3. Automatically compile the C++ `libgnomequicksettingsplugin.so` plugin.
4. Package `org.kde.plasma.gnomequicksettings.plasmoid`.
5. Install the plasmoid into `~/.local/share/plasma/plasmoids/org.kde.plasma.gnomequicksettings`.
6. Register the applet with `kpackagetool6`.

### 2. Add to Your KDE Panel
1. Right-click on your KDE panel (or desktop) and select **"Add Widgets..."**.
2. Type **"GNOME Quick Settings"** into the search bar.
3. Drag and drop the widget onto your panel (recommended: in the system tray area or beside the clock).
4. Click the panel capsule icon to toggle open your GNOME Quick Settings!

### 3. Reloading Plasma (If updating an existing installation)
If you updated from a previous version while Plasma was running, reload `plasmashell`:
```bash
systemctl --user restart plasma-plasmashell
```

---

## ⌨️ Global Keyboard Shortcut

You can bind a global keyboard shortcut to toggle the Quick Settings popup (e.g. `Meta + A` or `Ctrl + Alt + Q`):
1. Open **System Settings** → **Keyboard** → **Shortcuts**.
2. Select **Plasma** → find **GNOME Quick Settings**.
3. Set your preferred shortcut key combination and click **Apply**.

---

## ⚙️ Configuration & Customization

Right-click the panel icon and choose **"Configure GNOME Quick Settings..."**:
- **Panel Visibility**: Choose whether to show/hide the battery indicator, volume pill, Wi-Fi icon, Hotspot, or Bluetooth indicator on the panel.
- **Toggle Visibility**: Enable or disable specific pill toggles in the popup control center.
- **Icon Sizing**: Configure panel and popup tile icon sizes to match your desktop scaling.

---

## 📂 Project Structure

```
kde_gnome_tray/
├── metadata.json                          # Plasma 6 applet metadata (version 1.1.2)
├── install.sh                             # Automated installer with dependency preflight
├── package.sh                             # Builds C++ plugin & packages .plasmoid
├── org.kde.plasma.gnomequicksettings.plasmoid # Distributable Plasma 6 package
├── README.md                              # Complete documentation & dependency guide
├── CHANGELOG.md                           # Detailed release notes and version history
├── plugin/                                # C++ QML Extension Plugin
│   └── plugin.cpp                         # WindowHelper implementation (KWindowEffects blur control)
├── contents/
│   ├── config/                            # Applet configuration XML & UI
│   │   ├── config.qml                     # Settings categories registration
│   │   ├── main.xml                       # Config entries schema
│   │   ├── ConfigGeneral.qml              # General toggles & screenshot tool config
│   │   ├── ConfigAppearance.qml           # Panel follow, blur & tile ordering
│   │   └── ConfigSupport.qml              # Support Me & donation links
│   ├── icons/                             # GNOME Symbolic SVG icons
│   ├── scripts/                           # Native system control scripts
│   │   ├── network.sh                     # nmcli Wi-Fi & Hotspot control & scanning
│   │   ├── bluetooth.sh                   # bluetoothctl power & pairing
│   │   ├── audio.sh                       # wpctl / pactl / amixer volume, sinks & streams
│   │   ├── brightness.sh                  # brightnessctl & DBus display brightness
│   │   ├── power.sh                       # Battery, power profiles, and session actions
│   │   └── devices.sh                     # Location, Camera, Mic, and KDE Connect
│   └── ui/
│       ├── main.qml                       # Root Plasmoid item
│       ├── CompactRepresentation.qml      # Panel status indicator capsule
│       ├── FullRepresentation.qml         # Popup Quick Settings card
│       ├── components/
│       │   ├── StatusToolTip.qml          # Edge-aware native floating indicator hover popup
│       │   ├── PillToggle.qml             # Rounded capsule toggle button
│       │   ├── CurvedSlider.qml           # Rounded volume & brightness slider
│       │   ├── MediaCard.qml              # MPRIS media player card
│       │   └── AudioMixerCard.qml         # Per-app audio stream & sink mixer card
│       ├── views/
│       │   ├── VolumeView.qml             # Dedicated sound & audio mixer sub-view
│       │   ├── NetworkView.qml            # Wi-Fi network scanner drawer
│       │   ├── BluetoothView.qml          # Bluetooth device drawer
│       │   ├── HotspotView.qml            # Hotspot configuration drawer
│       │   ├── KdeConnectView.qml         # KDE Connect device drawer
│       │   ├── PowerView.qml              # Power profiles & battery drawer
│       │   ├── DndView.qml                # Do Not Disturb duration drawer
│       │   ├── CameraView.qml             # Camera privacy & active apps drawer
│       │   ├── MicrophoneView.qml         # Microphone privacy & active apps drawer
│       │   ├── LocationView.qml           # Geolocation privacy & active apps drawer
│       │   └── WidgetSettingsView.qml     # In-popup tile configuration drawer
│       └── plugin/                        # Compiled C++ plugin output
│           ├── libgnomequicksettingsplugin.so
│           └── qmldir
```

---

## 💖 Support Development

If you enjoy using **GNOME Quick Settings for KDE Plasma 6** and want to support its ongoing development, improvements, and updates, you can buy me a coffee via PayPal:

[![Donate with PayPal](https://img.shields.io/badge/Donate-PayPal-blue.svg?style=for-the-badge&logo=paypal)](https://paypal.me/VimleshRaturi)

**PayPal Link**: [https://paypal.me/VimleshRaturi](https://paypal.me/VimleshRaturi)

Your support is deeply appreciated!

---

## ❓ Troubleshooting

### 1. "Cannot load library ... undefined symbol"
Ensure that `install.sh` built the plugin using `package.sh` on your current Qt6/KF6 installation. Running `./install.sh` recompiles the C++ plugin against your installed libraries.

### 2. Backlight Brightness slider does not adjust brightness
Ensure your user account has permission to adjust display backlight via `brightnessctl`:
```bash
sudo usermod -aG video $USER
```
Log out and log back in for group membership to take effect.

### 3. Audio volume does not adjust
Check if PipeWire WirePlumber or PulseAudio is active:
```bash
wpctl status || pactl info
```

---

## 📜 License

This project is licensed under the **GNU General Public License v3.0 or later** (GPL-3.0-or-later). See [LICENSE](LICENSE) for details.
