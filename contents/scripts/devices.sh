#!/usr/bin/env bash
# devices.sh - Helper script for Privacy, Location, Camera, Mic, and KDE Connect toggles
set -euo pipefail

CMD="${1:-status}"

get_mic_status() {
    local muted="false"
    if command -v wpctl >/dev/null 2>&1; then
        local out
        out=$(wpctl get-volume @DEFAULT_AUDIO_SOURCE@ 2>/dev/null || true)
        if echo "$out" | grep -qi "MUTED"; then
            muted="true"
        fi
    elif command -v pactl >/dev/null 2>&1; then
        local out
        out=$(pactl get-source-mute @DEFAULT_SOURCE@ 2>/dev/null || true)
        if echo "$out" | grep -qi "yes"; then
            muted="true"
        fi
    fi
    echo "$muted"
}

toggle_mic() {
    if command -v wpctl >/dev/null 2>&1; then
        wpctl set-mute @DEFAULT_AUDIO_SOURCE@ toggle >/dev/null 2>&1 || true
    elif command -v pactl >/dev/null 2>&1; then
        pactl set-source-mute @DEFAULT_SOURCE@ toggle >/dev/null 2>&1 || true
    fi
    local m
    m=$(get_mic_status)
    local apps
    apps=$(get_mic_apps)
    echo "{\"mic_muted\": $m, \"mic_apps\": $apps}"
}

get_mic_apps() {
    if command -v python3 >/dev/null 2>&1; then
        python3 - << 'PYEOF'
import subprocess, json, os, glob

home = os.path.expanduser("~")
def get_desktop_info(desktop_id):
    paths = [
        f"/var/lib/flatpak/exports/share/applications/{desktop_id}.desktop",
        f"{home}/.local/share/flatpak/exports/share/applications/{desktop_id}.desktop",
        f"/usr/share/applications/{desktop_id}.desktop",
        f"/usr/local/share/applications/{desktop_id}.desktop",
        f"{home}/.local/share/applications/{desktop_id}.desktop",
    ]
    for p in paths:
        if os.path.isfile(p):
            try:
                with open(p, "r", encoding="utf-8", errors="ignore") as f:
                    name, icon = "", ""
                    for line in f:
                        if line.startswith("Name=") and not name:
                            name = line.strip().split("=", 1)[1]
                        elif line.startswith("Icon=") and not icon:
                            icon = line.strip().split("=", 1)[1]
                        if name and icon:
                            return name, icon
                    if name: return name, icon
            except Exception:
                pass
    return "", ""

def find_native_desktop(comm):
    matches = glob.glob(f"/usr/share/applications/*{comm}*.desktop")
    for p in matches:
        try:
            with open(p, "r", encoding="utf-8", errors="ignore") as f:
                name, icon = "", ""
                for line in f:
                    if line.startswith("Name=") and not name:
                        name = line.strip().split("=", 1)[1]
                    elif line.startswith("Icon=") and not icon:
                        icon = line.strip().split("=", 1)[1]
                    if name and icon:
                        return name, icon
                if name:
                    return name, icon or "audio-input-microphone-symbolic"
        except Exception:
            pass
    return comm.capitalize(), "audio-input-microphone-symbolic"

def get_apps():
    apps = []
    seen_pids = set()

    # 1. Inspect PulseAudio / PipeWire source outputs
    try:
        clients_out = subprocess.run(["pactl", "list", "clients"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True).stdout
        clients = {}
        cur_client = None
        for line in clients_out.splitlines():
            line = line.strip()
            if line.startswith("Client #"):
                cur_client = line.split("#")[1]
                clients[cur_client] = {}
            elif cur_client and "=" in line:
                k, v = line.split("=", 1)
                clients[cur_client][k.strip()] = v.strip().strip("\"")

        so_out = subprocess.run(["pactl", "list", "source-outputs"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True).stdout
        cur_so = None
        so_list = []
        for line in so_out.splitlines():
            sline = line.strip()
            if sline.startswith("Source Output #"):
                cur_so = {"id": sline.split("#")[1]}
                so_list.append(cur_so)
            elif cur_so and ":" in sline and "=" not in sline:
                k, v = sline.split(":", 1)
                cur_so[k.strip()] = v.strip()
            elif cur_so and "=" in sline:
                k, v = sline.split("=", 1)
                cur_so[k.strip()] = v.strip().strip("\"")

        for so in so_list:
            c_id = so.get("Client")
            c_info = clients.get(c_id, {})
            pid_str = so.get("application.process.id") or c_info.get("application.process.id")
            pid = int(pid_str) if pid_str and pid_str.isdigit() else 0
            if pid and pid in seen_pids:
                continue
            if pid:
                seen_pids.add(pid)

            app_name = so.get("application.name") or c_info.get("application.name") or ""
            icon = so.get("application.icon_name") or c_info.get("application.icon_name") or ""
            binary = c_info.get("application.process.binary", "")
            flatpak_id = ""

            if pid:
                try:
                    with open(f"/proc/{pid}/environ", "rb") as f:
                        env = f.read().decode("utf-8", errors="ignore")
                        for el in env.split("\0"):
                            if el.startswith("FLATPAK_ID="):
                                flatpak_id = el.split("=", 1)[1]
                                break
                except Exception:
                    pass

            if flatpak_id:
                fn, fi = get_desktop_info(flatpak_id)
                if fn: app_name = fn
                if fi: icon = fi
                details = "Flatpak • Recording"
            else:
                if not app_name or app_name == binary:
                    fn, fi = find_native_desktop(binary or app_name)
                    if fn: app_name = fn
                    if fi and not icon: icon = fi
                details = "Active Recording"

            apps.append({
                "pid": pid,
                "name": app_name or binary or "Microphone Application",
                "comm": binary or app_name,
                "icon": icon or "audio-input-microphone-symbolic",
                "flatpak_id": flatpak_id,
                "details": details
            })
    except Exception:
        pass

    # 2. Inspect PipeWire stream nodes
    try:
        pw_res = subprocess.run(["pw-dump"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
        if pw_res.returncode == 0:
            pw_objs = json.loads(pw_res.stdout)
            for obj in pw_objs:
                if obj.get("type") == "PipeWire:Interface:Node":
                    props = obj.get("info", {}).get("props", {})
                    if props.get("media.class") == "Stream/Input/Audio":
                        pid = props.get("application.process.id")
                        if pid and pid in seen_pids:
                            continue
                        if pid:
                            seen_pids.add(pid)
                        app_name = props.get("application.name") or props.get("node.name") or "Application"
                        icon = props.get("application.icon-name") or "audio-input-microphone-symbolic"
                        flatpak_id = props.get("pipewire.access.portal.app_id", "")
                        details = "Recording"
                        if flatpak_id:
                            fn, fi = get_desktop_info(flatpak_id)
                            if fn: app_name = fn
                            if fi: icon = fi
                            details = "Flatpak • Recording"
                        apps.append({
                            "pid": pid or 0,
                            "name": app_name,
                            "comm": props.get("node.name", ""),
                            "icon": icon,
                            "flatpak_id": flatpak_id,
                            "details": details
                        })
    except Exception:
        pass

    print(json.dumps(apps))

get_apps()
PYEOF
    else
        echo "[]"
    fi
}

stop_mic_app() {
    local pid="${1:-}"
    if [[ -n "$pid" && "$pid" =~ ^[0-9]+$ ]]; then
        kill -15 "$pid" 2>/dev/null || true
        sleep 0.2
        if kill -0 "$pid" 2>/dev/null; then
            kill -9 "$pid" 2>/dev/null || true
        fi
    fi
    local apps
    apps=$(get_mic_apps)
    echo "{\"mic_apps\": $apps}"
}

get_location_status() {
    local enabled="false"
    if command -v gsettings >/dev/null 2>&1; then
        local val
        val=$(gsettings get org.gnome.system.location enabled 2>/dev/null || echo "false")
        if [[ "$val" == "true" ]]; then
            enabled="true"
        fi
    fi
    if [[ "$enabled" != "true" ]]; then
        local in_use="false"
        if command -v busctl >/dev/null 2>&1; then
            in_use=$(busctl --system get-property org.freedesktop.GeoClue2 /org/freedesktop/GeoClue2/Manager org.freedesktop.GeoClue2.Manager InUse 2>/dev/null || echo "false")
        fi
        if echo "$in_use" | grep -qi "true"; then
            enabled="true"
        elif pgrep -f "knighttimed" >/dev/null 2>&1; then
            enabled="true"
        fi
    fi
    echo "$enabled"
}

get_location_apps() {
    local enabled
    enabled=$(get_location_status)
    if [[ "$enabled" != "true" ]]; then
        echo "[]"
        return
    fi

    if command -v python3 >/dev/null 2>&1; then
        python3 - << 'PYEOF'
import subprocess, json, os, glob

home = os.path.expanduser("~")
def get_desktop_info(desktop_id):
    paths = [
        f"/var/lib/flatpak/exports/share/applications/{desktop_id}.desktop",
        f"{home}/.local/share/flatpak/exports/share/applications/{desktop_id}.desktop",
        f"/usr/share/applications/{desktop_id}.desktop",
        f"/usr/local/share/applications/{desktop_id}.desktop",
        f"{home}/.local/share/applications/{desktop_id}.desktop",
    ]
    for p in paths:
        if os.path.isfile(p):
            try:
                with open(p, "r", encoding="utf-8", errors="ignore") as f:
                    name, icon = "", ""
                    for line in f:
                        if line.startswith("Name=") and not name:
                            name = line.strip().split("=", 1)[1]
                        elif line.startswith("Icon=") and not icon:
                            icon = line.strip().split("=", 1)[1]
                        if name and icon:
                            return name, icon
                    if name: return name, icon
            except Exception:
                pass
    return "", ""

def get_apps():
    apps = []
    seen_pids = set()

    # GeoClue InUse check
    in_use = False
    try:
        res = subprocess.run(["busctl", "--system", "get-property", "org.freedesktop.GeoClue2", "/org/freedesktop/GeoClue2/Manager", "org.freedesktop.GeoClue2.Manager", "InUse"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True)
        if "true" in res.stdout:
            in_use = True
    except Exception:
        pass

    target_bins = {
        "knighttimed": ("Night Light & Timezone", "weather-clear-night-symbolic", "KDE Location Service"),
        "kweather": ("KDE Weather", "weather-clouds-symbolic", "Weather Location"),
        "plasma-weather": ("Weather Applet", "weather-clouds-symbolic", "Weather Location"),
        "gnome-maps": ("GNOME Maps", "find-location-symbolic", "Active Navigation"),
        "marble": ("Marble Virtual Globe", "find-location-symbolic", "Active Map"),
        "geoclue-demo": ("GeoClue Agent", "find-location-symbolic", "Location Client"),
        "geoclue-demo-agent": ("GeoClue Agent", "find-location-symbolic", "Location Client"),
    }

    for pid_dir in glob.glob("/proc/[0-9]*"):
        try:
            pid = int(os.path.basename(pid_dir))
            with open(f"{pid_dir}/cmdline", "rb") as f:
                raw = f.read()
                if not raw: continue
                first_arg = raw.split(b"\0")[0].decode("utf-8", errors="ignore")
                bin_name = os.path.basename(first_arg).lower()

            flatpak_id = ""
            try:
                with open(f"{pid_dir}/environ", "rb") as f:
                    env = f.read().decode("utf-8", errors="ignore")
                    for el in env.split("\0"):
                        if el.startswith("FLATPAK_ID="):
                            flatpak_id = el.split("=", 1)[1]
                            break
            except Exception:
                pass

            if flatpak_id and ("map" in flatpak_id.lower() or "weather" in flatpak_id.lower() or "loc" in flatpak_id.lower()):
                fn, fi = get_desktop_info(flatpak_id)
                apps.append({
                    "pid": pid,
                    "name": fn or flatpak_id.split(".")[-1].capitalize(),
                    "comm": bin_name,
                    "icon": fi or "find-location-symbolic",
                    "details": "Flatpak • Location Active"
                })
                seen_pids.add(pid)
            elif bin_name in target_bins and pid not in seen_pids:
                name, icon, details = target_bins[bin_name]
                apps.append({
                    "pid": pid,
                    "name": name,
                    "comm": bin_name,
                    "icon": icon,
                    "details": details
                })
                seen_pids.add(pid)
        except Exception:
            pass

    if in_use and not apps:
        apps.append({
            "pid": 0,
            "name": "System Geolocation",
            "comm": "geoclue",
            "icon": "find-location-symbolic",
            "details": "GeoClue2 • In Use"
        })

    print(json.dumps(apps))

get_apps()
PYEOF
    else
        echo "[]"
    fi
}

stop_location_app() {
    local pid="${1:-}"
    if [[ -n "$pid" && "$pid" =~ ^[0-9]+$ && "$pid" -gt 0 ]]; then
        kill -15 "$pid" 2>/dev/null || true
        sleep 0.2
        if kill -0 "$pid" 2>/dev/null; then
            kill -9 "$pid" 2>/dev/null || true
        fi
    fi
    local apps
    apps=$(get_location_apps)
    local cur_en
    cur_en=$(get_location_status)
    if [[ "$apps" != "[]" && "$apps" != "" && "$apps" != "null" ]]; then
        cur_en="true"
    fi
    echo "{\"location_enabled\": $cur_en, \"location_apps\": $apps}"
}

toggle_location() {
    local cur
    cur=$(get_location_status)
    local nxt="true"
    if [[ "$cur" == "true" ]]; then
        nxt="false"
    fi
    if command -v gsettings >/dev/null 2>&1; then
        gsettings set org.gnome.system.location enabled "$nxt" 2>/dev/null || true
    fi
    local apps
    apps=$(get_location_apps)
    echo "{\"location_enabled\": $nxt, \"location_apps\": $apps}"
}

WP_CONF_DIR="$HOME/.config/wireplumber/wireplumber.conf.d"
WP_CAMERA_CONF="$WP_CONF_DIR/99-disable-camera.conf"

get_camera_status() {
    local blocked="false"
    if [[ -f "$WP_CAMERA_CONF" ]]; then
        blocked="true"
    elif command -v gsettings >/dev/null 2>&1; then
        local gval
        gval=$(gsettings get org.gnome.desktop.privacy disable-camera 2>/dev/null || echo "false")
        if [[ "$gval" == "true" ]]; then
            blocked="true"
        fi
    fi
    echo "$blocked"
}

set_camera_state() {
    local target="$1" # "block" or "unblock"

    if [[ "$target" == "block" ]]; then
        mkdir -p "$WP_CONF_DIR"
        cat << 'EOF' > "$WP_CAMERA_CONF"
{
  "wireplumber.profiles": {
    "main": {
      "hardware.video-capture": "disabled"
    }
  }
}
EOF
        if command -v systemctl >/dev/null 2>&1; then
            systemctl --user restart wireplumber >/dev/null 2>&1 || true
        fi
        if command -v gsettings >/dev/null 2>&1; then
            gsettings set org.gnome.desktop.privacy disable-camera true >/dev/null 2>&1 || true
        fi
        if command -v flatpak >/dev/null 2>&1; then
            flatpak override --user --nodevice=all --device=dri >/dev/null 2>&1 || true
        fi
    else
        rm -f "$WP_CAMERA_CONF"
        if command -v systemctl >/dev/null 2>&1; then
            systemctl --user restart wireplumber >/dev/null 2>&1 || true
        fi
        if command -v gsettings >/dev/null 2>&1; then
            gsettings set org.gnome.desktop.privacy disable-camera false >/dev/null 2>&1 || true
        fi
        rm -f "$HOME/.local/share/flatpak/overrides/global"
    fi
}

toggle_camera() {
    local current
    current=$(get_camera_status)
    if [[ "$current" == "true" ]]; then
        set_camera_state "unblock"
    else
        set_camera_state "block"
    fi
    local c
    c=$(get_camera_status)
    local apps
    apps=$(get_camera_apps)
    echo "{\"camera_blocked\": $c, \"camera_apps\": $apps}"
}

get_camera_apps() {
    if command -v python3 >/dev/null 2>&1; then
        python3 - << 'PYEOF'
import subprocess, json, os, glob

home = os.path.expanduser("~")
def get_desktop_info(desktop_id):
    paths = [
        f"/var/lib/flatpak/exports/share/applications/{desktop_id}.desktop",
        f"{home}/.local/share/flatpak/exports/share/applications/{desktop_id}.desktop",
        f"/usr/share/applications/{desktop_id}.desktop",
        f"/usr/local/share/applications/{desktop_id}.desktop",
        f"{home}/.local/share/applications/{desktop_id}.desktop",
    ]
    for p in paths:
        if os.path.isfile(p):
            try:
                with open(p, "r", encoding="utf-8", errors="ignore") as f:
                    name, icon = "", ""
                    for line in f:
                        if line.startswith("Name=") and not name:
                            name = line.strip().split("=", 1)[1]
                        elif line.startswith("Icon=") and not icon:
                            icon = line.strip().split("=", 1)[1]
                        if name and icon:
                            return name, icon
                    if name: return name, icon
            except Exception:
                pass
    return "", ""

def find_native_desktop(comm):
    matches = glob.glob(f"/usr/share/applications/*{comm}*.desktop")
    for p in matches:
        try:
            with open(p, "r", encoding="utf-8", errors="ignore") as f:
                name, icon = "", ""
                for line in f:
                    if line.startswith("Name=") and not name:
                        name = line.strip().split("=", 1)[1]
                    elif line.startswith("Icon=") and not icon:
                        icon = line.strip().split("=", 1)[1]
                    if name and icon:
                        return name, icon
                if name:
                    return name, icon or "camera-web-symbolic"
        except Exception:
            pass
    return comm.capitalize(), "camera-web-symbolic"

def get_apps():
    apps = []
    seen_pids = set()

    video_devs = glob.glob("/dev/video*")
    pids = []
    if video_devs:
        try:
            res = subprocess.run(["fuser"] + video_devs, stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
            for part in (res.stdout + " " + res.stderr).split():
                if part.isdigit():
                    pids.append(int(part))
        except Exception:
            pass

    for pid in pids:
        if pid in seen_pids:
            continue
        seen_pids.add(pid)

        comm = ""
        try:
            with open(f"/proc/{pid}/comm", "r") as f:
                comm = f.read().strip()
        except Exception:
            continue

        if comm in ["pipewire", "wireplumber"]:
            continue

        flatpak_id = ""
        try:
            with open(f"/proc/{pid}/environ", "rb") as f:
                env = f.read().decode("utf-8", errors="ignore")
                for line in env.split("\0"):
                    if line.startswith("FLATPAK_ID="):
                        flatpak_id = line.split("=", 1)[1]
                        break
        except Exception:
            pass

        app_name = ""
        app_icon = ""
        if flatpak_id:
            app_name, app_icon = get_desktop_info(flatpak_id)
            if not app_name:
                app_name = flatpak_id.split(".")[-1].capitalize()
            if not app_icon:
                app_icon = flatpak_id
            details = "Flatpak • In Use"
        else:
            app_name, app_icon = find_native_desktop(comm)
            details = "Active"

        apps.append({
            "pid": pid,
            "name": app_name,
            "comm": comm,
            "icon": app_icon or "camera-web-symbolic",
            "flatpak_id": flatpak_id,
            "details": details
        })

    try:
        res = subprocess.run(["pw-dump"], stdout=subprocess.PIPE, stderr=subprocess.PIPE, text=True)
        if res.returncode == 0:
            pw_objects = json.loads(res.stdout)
            video_source_ids = set()
            for obj in pw_objects:
                props = obj.get("info", {}).get("props", {})
                if props.get("media.class") == "Video/Source":
                    video_source_ids.add(obj.get("id"))

            linked_node_ids = set()
            for obj in pw_objects:
                if obj.get("type") == "PipeWire:Interface:Link":
                    props = obj.get("info", {}).get("props", {})
                    out_node = props.get("link.output.node")
                    in_node = props.get("link.input.node")
                    if out_node in video_source_ids and in_node is not None:
                        linked_node_ids.add(in_node)

            for obj in pw_objects:
                if obj.get("type") == "PipeWire:Interface:Node":
                    oid = obj.get("id")
                    props = obj.get("info", {}).get("props", {})
                    mclass = props.get("media.class", "")
                    if oid in linked_node_ids or mclass == "Stream/Input/Video":
                        pid = props.get("application.process.id")
                        if pid and pid in seen_pids:
                            continue
                        if pid:
                            seen_pids.add(pid)
                        app_name = props.get("application.name") or props.get("node.name") or "Application"
                        icon = props.get("application.icon-name") or "camera-web-symbolic"
                        flatpak_id = props.get("pipewire.access.portal.app_id", "")
                        details = "PipeWire Stream • Active"
                        if flatpak_id:
                            fn, fi = get_desktop_info(flatpak_id)
                            if fn: app_name = fn
                            if fi: icon = fi
                            details = "Flatpak • Active"
                        apps.append({
                            "pid": pid or 0,
                            "name": app_name,
                            "comm": props.get("node.name", ""),
                            "icon": icon,
                            "flatpak_id": flatpak_id,
                            "details": details
                        })
    except Exception:
        pass

    print(json.dumps(apps))

get_apps()
PYEOF
    else
        echo "[]"
    fi
}

stop_camera_app() {
    local pid="${1:-}"
    if [[ -n "$pid" && "$pid" =~ ^[0-9]+$ ]]; then
        kill -15 "$pid" 2>/dev/null || true
        sleep 0.2
        if kill -0 "$pid" 2>/dev/null; then
            kill -9 "$pid" 2>/dev/null || true
        fi
    fi
    local apps
    apps=$(get_camera_apps)
    echo "{\"camera_apps\": $apps}"
}

get_kdeconnect_status() {
    local dev_name=""
    local dev_id=""
    local reachable="false"
    local paired="false"
    local dev_type="phone"
    local battery=-1
    local qcmd=""
    if command -v qdbus6 >/dev/null 2>&1; then
        qcmd="qdbus6"
    elif command -v qdbus >/dev/null 2>&1; then
        qcmd="qdbus"
    fi

    local qdbus_ok="false"
    if [[ -n "$qcmd" ]]; then
        local devs
        if devs=$($qcmd org.kde.kdeconnect /modules/kdeconnect org.kde.kdeconnect.daemon.devices 2>/dev/null); then
            qdbus_ok="true"
            for id in $devs; do
                [[ -z "$id" ]] && continue
                local is_p
                is_p=$($qcmd org.kde.kdeconnect "/modules/kdeconnect/devices/$id" org.kde.kdeconnect.device.isPaired 2>/dev/null || echo "false")
                local is_r
                is_r=$($qcmd org.kde.kdeconnect "/modules/kdeconnect/devices/$id" org.kde.kdeconnect.device.isReachable 2>/dev/null || echo "false")
                if [[ "$is_p" == "true" && "$is_r" == "true" ]] || [[ -z "$dev_id" ]]; then
                    dev_id="$id"
                    dev_name=$($qcmd org.kde.kdeconnect "/modules/kdeconnect/devices/$id" org.kde.kdeconnect.device.name 2>/dev/null || echo "Device")
                    paired="$is_p"
                    reachable="$is_r"
                    dev_type=$($qcmd org.kde.kdeconnect "/modules/kdeconnect/devices/$id" org.kde.kdeconnect.device.type 2>/dev/null || echo "phone")
                    local bat
                    bat=$($qcmd org.kde.kdeconnect "/modules/kdeconnect/devices/$id/battery" org.kde.kdeconnect.device.battery.charge 2>/dev/null || echo "-1")
                    if [[ "$bat" =~ ^[0-9]+$ ]]; then
                        battery=$bat
                    fi
                    if [[ "$is_p" == "true" && "$is_r" == "true" ]]; then
                        break
                    fi
                fi
            done
        fi
    fi

    if [[ "$qdbus_ok" != "true" && -z "$dev_name" ]] && command -v kdeconnect-cli >/dev/null 2>&1; then
        local line
        line=$(kdeconnect-cli -l 2>/dev/null | grep -E '^\s*-\s*' | head -n 1 || true)
        if [[ -n "$line" ]]; then
            dev_name=$(echo "$line" | sed -E 's/^\s*-\s*([^:]+):.*/\1/' || true)
            dev_id=$(echo "$line" | grep -o -E '[0-9a-f]{16,}' || true)
            if echo "$line" | grep -qi "reachable"; then
                reachable="true"
            fi
        fi
    fi

    local is_conn="false"
    if [[ "$paired" == "true" && "$reachable" == "true" ]]; then
        is_conn="true"
    fi

    cat <<EOF
{
  "connected": $is_conn,
  "device_name": "$dev_name",
  "device_id": "$dev_id",
  "reachable": $reachable,
  "paired": $paired,
  "type": "$dev_type",
  "battery": $battery
}
EOF
}

get_kdeconnect_devices() {
    local qcmd=""
    if command -v qdbus6 >/dev/null 2>&1; then
        qcmd="qdbus6"
    elif command -v qdbus >/dev/null 2>&1; then
        qcmd="qdbus"
    fi

    local dev_ids=()
    if [[ -n "$qcmd" ]]; then
        local raw_devs
        raw_devs=$($qcmd org.kde.kdeconnect /modules/kdeconnect org.kde.kdeconnect.daemon.devices 2>/dev/null || true)
        while IFS= read -r id; do
            [[ -z "$id" ]] && continue
            dev_ids+=("$id")
        done <<< "$raw_devs"
    fi

    if [[ ${#dev_ids[@]} -eq 0 ]] && command -v kdeconnect-cli >/dev/null 2>&1; then
        local cli_ids
        cli_ids=$(kdeconnect-cli --id-only --list-devices 2>/dev/null || true)
        while IFS= read -r id; do
            [[ -z "$id" ]] && continue
            dev_ids+=("$id")
        done <<< "$cli_ids"
    fi

    local items=()
    for id in "${dev_ids[@]}"; do
        [[ -z "$id" ]] && continue
        local name="Unknown Device"
        local is_paired="false"
        local is_reachable="false"
        local dev_type="phone"
        local battery=-1
        local is_charging="false"

        if [[ -n "$qcmd" ]]; then
            name=$($qcmd org.kde.kdeconnect "/modules/kdeconnect/devices/$id" org.kde.kdeconnect.device.name 2>/dev/null || echo "Device")
            is_paired=$($qcmd org.kde.kdeconnect "/modules/kdeconnect/devices/$id" org.kde.kdeconnect.device.isPaired 2>/dev/null || echo "false")
            is_reachable=$($qcmd org.kde.kdeconnect "/modules/kdeconnect/devices/$id" org.kde.kdeconnect.device.isReachable 2>/dev/null || echo "false")
            dev_type=$($qcmd org.kde.kdeconnect "/modules/kdeconnect/devices/$id" org.kde.kdeconnect.device.type 2>/dev/null || echo "phone")
            
            local bat_charge
            bat_charge=$($qcmd org.kde.kdeconnect "/modules/kdeconnect/devices/$id/battery" org.kde.kdeconnect.device.battery.charge 2>/dev/null || echo "-1")
            if [[ "$bat_charge" =~ ^[0-9]+$ ]]; then
                battery=$bat_charge
                local chg
                chg=$($qcmd org.kde.kdeconnect "/modules/kdeconnect/devices/$id/battery" org.kde.kdeconnect.device.battery.isCharging 2>/dev/null || echo "false")
                if [[ "$chg" == "true" ]]; then
                    is_charging="true"
                fi
            fi
        fi

        items+=("{\"id\":\"$id\",\"name\":\"$name\",\"paired\":$is_paired,\"reachable\":$is_reachable,\"type\":\"$dev_type\",\"battery\":$battery,\"charging\":$is_charging}")
    done

    local joined
    joined=$(IFS=,; echo "${items[*]}")
    echo "[$joined]"
}

open_kdeconnect() {
    for app in kdeconnect-app kdeconnect-settings; do
        if command -v "$app" >/dev/null 2>&1; then
            "$app" >/dev/null 2>&1 &
            echo '{"success": true}'
            return 0
        fi
    done
    if command -v kcmshell6 >/dev/null 2>&1; then
        kcmshell6 kcm_kdeconnect >/dev/null 2>&1 &
        echo '{"success": true}'
        return 0
    fi
    echo '{"success": false}'
}

open_localsend() {
    nohup bash -c '
        if command -v flatpak >/dev/null 2>&1 && flatpak info org.localsend.localsend_app >/dev/null 2>&1; then
            flatpak run org.localsend.localsend_app >/dev/null 2>&1 &
            exit 0
        fi
        if command -v localsend >/dev/null 2>&1; then
            localsend >/dev/null 2>&1 &
            exit 0
        fi
        if command -v localsend_app >/dev/null 2>&1; then
            localsend_app >/dev/null 2>&1 &
            exit 0
        fi
        if [ -f /var/lib/flatpak/exports/bin/org.localsend.localsend_app ]; then
            /var/lib/flatpak/exports/bin/org.localsend.localsend_app >/dev/null 2>&1 &
            exit 0
        fi
    ' >/dev/null 2>&1 &
    echo '{"success": true, "action": "open_localsend"}'
}

open_send_file() {
    open_localsend
}

localsend_start_receive() {
    nohup bash -c '
        if command -v flatpak >/dev/null 2>&1 && flatpak info org.localsend.localsend_app >/dev/null 2>&1; then
            flatpak run org.localsend.localsend_app --hidden >/dev/null 2>&1 &
            exit 0
        fi
        if command -v localsend >/dev/null 2>&1; then
            localsend --hidden >/dev/null 2>&1 &
            exit 0
        fi
        if command -v localsend_app >/dev/null 2>&1; then
            localsend_app --hidden >/dev/null 2>&1 &
            exit 0
        fi
        if [ -f /var/lib/flatpak/exports/bin/org.localsend.localsend_app ]; then
            /var/lib/flatpak/exports/bin/org.localsend.localsend_app --hidden >/dev/null 2>&1 &
            exit 0
        fi
    ' >/dev/null 2>&1 &
    echo '{"success": true, "action": "localsend_start_receive"}'
}

localsend_stop_receive() {
    if command -v flatpak >/dev/null 2>&1; then
        flatpak kill org.localsend.localsend_app >/dev/null 2>&1 || true
    fi
    pkill -x "localsend_app" >/dev/null 2>&1 || true
    pkill -x "localsend" >/dev/null 2>&1 || true
    echo '{"success": true, "action": "localsend_stop_receive"}'
}

localsend_toggle_receive() {
    python3 -c '
import os, sys, socket, subprocess
is_running = False
try:
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.settimeout(0.15)
    if s.connect_ex(("127.0.0.1", 53317)) == 0:
        is_running = True
    s.close()
except Exception:
    pass
if not is_running:
    try:
        proc = subprocess.run(["flatpak", "ps", "--columns=application"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=0.8)
        if proc.returncode == 0 and "org.localsend.localsend_app" in proc.stdout:
            is_running = True
    except Exception:
        pass
if is_running:
    if subprocess.run(["which", "flatpak"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0:
        subprocess.run(["flatpak", "kill", "org.localsend.localsend_app"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    subprocess.run(["pkill", "-x", "localsend_app"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    subprocess.run(["pkill", "-x", "localsend"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    print("{\"success\": true, \"action\": \"localsend_toggle_receive\", \"running\": false}")
else:
    nohup_cmd = "flatpak run org.localsend.localsend_app --hidden >/dev/null 2>&1 &" if subprocess.run(["which", "flatpak"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0 else "localsend --hidden >/dev/null 2>&1 &"
    subprocess.Popen(nohup_cmd, shell=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    print("{\"success\": true, \"action\": \"localsend_toggle_receive\", \"running\": true}")
'
}

localsend_send_to_peer() {
    local target_ip=""
    local target_port="53317"
    local target_name="Device"
    local target_file=""

    if [[ "${1:-}" == "localsend_send_to_peer" ]]; then
        target_ip="${2:-}"
        target_port="${3:-53317}"
        target_name="${4:-Device}"
        target_file="${5:-}"
    else
        target_ip="${1:-}"
        target_port="${2:-53317}"
        target_name="${3:-Device}"
        target_file="${4:-}"
    fi

    if [[ -z "$target_file" ]]; then
        if command -v kdialog >/dev/null 2>&1; then
            target_file=$(kdialog --title "Send File to $target_name" --ok-label "Send" --getopenfilename --multiple --separate-output "$HOME" 2>/dev/null || true)
        elif command -v zenity >/dev/null 2>&1; then
            target_file=$(zenity --title="Send File to $target_name" --ok-label="Send" --file-selection --multiple --separator="|" 2>/dev/null || true)
        fi
    fi

    if [[ -z "$target_file" ]]; then
        echo '{"success": false, "error": "No file selected", "action": "localsend_send_to_peer", "canceled": true}'
        localsend_start_receive >/dev/null 2>&1
        return 0
    fi

    python3 - << 'PYEOF' "$target_ip" "$target_port" "$target_name" "$target_file" >/dev/null 2>&1 &
import os, sys, json, socket, ssl, mimetypes, uuid, subprocess
import urllib.request
import urllib.error

target_ip = sys.argv[1] if len(sys.argv) > 1 else ""
target_port = int(sys.argv[2]) if len(sys.argv) > 2 and sys.argv[2] else 53317
target_name = sys.argv[3] if len(sys.argv) > 3 and sys.argv[3] else target_ip
raw_paths = sys.argv[4] if len(sys.argv) > 4 else ""
file_paths = [p.strip() for p in raw_paths.replace("|", "\n").splitlines() if p.strip()]

if not target_ip or not file_paths:
    sys.exit(0)

ctx = ssl.create_default_context()
ctx.check_hostname = False
ctx.verify_mode = ssl.CERT_NONE

def notify(title, msg, icon="org.localsend.localsend_app"):
    try:
        subprocess.run(["notify-send", "-a", "Send Local", "-i", icon, title, msg], check=False)
    except Exception:
        pass

try:
    active_proto = "https"
    for proto in ["https", "http"]:
        try:
            url = f"{proto}://{target_ip}:{target_port}/api/localsend/v2/info"
            req = urllib.request.Request(url, headers={"User-Agent": "KDE-Plasma-QuickSettings"})
            with urllib.request.urlopen(req, context=ctx, timeout=3.0) as resp:
                if resp.status == 200:
                    data = json.loads(resp.read().decode('utf-8'))
                    active_proto = data.get("protocol", proto)
                    break
        except Exception:
            continue

    valid_files = [fp for fp in file_paths if os.path.isfile(fp)]
    if not valid_files:
        notify("Transfer Error", "Selected file(s) do not exist.")
        sys.exit(0)

    summary = os.path.basename(valid_files[0]) if len(valid_files) == 1 else f"{len(valid_files)} files"
    notify("Sending File", f"Sending {summary} to {target_name}...")

    for fp in valid_files:
        file_name = os.path.basename(fp)
        file_size = os.path.getsize(fp)
        mime_type, _ = mimetypes.guess_type(fp)
        if not mime_type:
            mime_type = "application/octet-stream"

        file_id = str(uuid.uuid4())

        prepare_payload = {
            "info": {
                "alias": socket.gethostname() or "KDE Plasma",
                "version": "2.0",
                "deviceModel": "Linux",
                "deviceType": "desktop",
                "fingerprint": "kde-plasma-" + str(uuid.uuid4())[:8],
                "port": 53317,
                "protocol": active_proto,
                "download": False
            },
            "files": {
                file_id: {
                    "id": file_id,
                    "fileName": file_name,
                    "size": file_size,
                    "fileType": mime_type
                }
            }
        }

        try:
            url = f"{active_proto}://{target_ip}:{target_port}/api/localsend/v2/prepare-upload"
            req = urllib.request.Request(url, data=json.dumps(prepare_payload).encode('utf-8'),
                                         headers={"Content-Type": "application/json", "User-Agent": "KDE-Plasma-QuickSettings"})
            with urllib.request.urlopen(req, context=ctx, timeout=90.0) as resp:
                if resp.status != 200:
                    notify("Transfer Declined", f"{target_name} declined {file_name}")
                    continue
                resp_data = json.loads(resp.read().decode('utf-8'))
                session_id = resp_data.get("sessionId")
                files_map = resp_data.get("files", {})
                file_token = files_map.get(file_id)

            token_param = f"&token={file_token}" if file_token else ""
            upload_url = f"{active_proto}://{target_ip}:{target_port}/api/localsend/v2/upload?sessionId={session_id}&fileId={file_id}{token_param}"
            with open(fp, "rb") as f:
                file_bytes = f.read()
            req = urllib.request.Request(upload_url, data=file_bytes, headers={
                "Content-Type": "application/octet-stream",
                "Content-Length": str(len(file_bytes)),
                "User-Agent": "KDE-Plasma-QuickSettings"
            })
            with urllib.request.urlopen(req, context=ctx, timeout=180.0) as resp:
                if resp.status == 200:
                    notify("Transfer Complete", f"Successfully sent {file_name} to {target_name}.")
                else:
                    notify("Transfer Failed", f"Failed uploading {file_name}")
        except Exception as e:
            notify("Transfer Error", f"Could not transfer {file_name}: {str(e)}")
finally:
    # Always turn back to receive mode when sending finishes
    try:
        if subprocess.run(["which", "flatpak"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL).returncode == 0:
            subprocess.Popen(["flatpak", "run", "org.localsend.localsend_app", "--hidden"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        else:
            subprocess.Popen(["localsend", "--hidden"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
    except Exception:
        pass

PYEOF
    echo '{"success": true, "action": "localsend_send_to_peer"}'
}

localsend_browse_file() {
    local chosen=""
    if command -v kdialog >/dev/null 2>&1; then
        chosen=$(kdialog --getopenfilename --multiple --separate-output "$HOME" 2>/dev/null || true)
    elif command -v zenity >/dev/null 2>&1; then
        chosen=$(zenity --file-selection --multiple --separator="|" 2>/dev/null || true)
    fi

    if [[ -z "$chosen" ]]; then
        echo '{"success": false, "files": [], "canceled": true}'
        return 0
    fi

    python3 - << 'PYEOF' "$chosen"
import sys, json, os
raw = sys.argv[1] if len(sys.argv) > 1 else ""
lines = [l.strip() for l in raw.replace("|", "\n").splitlines() if l.strip()]
files = []
for p in lines:
    if os.path.isfile(p):
        sz = os.path.getsize(p)
        if sz > 1024 * 1024:
            sz_str = f"{sz / (1024 * 1024):.1f} MB"
        elif sz > 1024:
            sz_str = f"{sz / 1024:.1f} KB"
        else:
            sz_str = f"{sz} B"
        files.append({
            "path": p,
            "name": os.path.basename(p),
            "size": sz,
            "sizeText": sz_str
        })
print(json.dumps({
    "success": len(files) > 0,
    "files": files,
    "firstPath": files[0]["path"] if files else "",
    "summary": files[0]["name"] if len(files) == 1 else f"{len(files)} files selected"
}))
PYEOF
}

localsend_send_file() {
    local target_file="${1:-}"
    nohup bash -c '
        file_to_send="'"$target_file"'"
        if [[ -z "$file_to_send" ]]; then
            if command -v kdialog >/dev/null 2>&1; then
                file_to_send=$(kdialog --getopenfilename --multiple --separate-output "$HOME" 2>/dev/null || true)
            elif command -v zenity >/dev/null 2>&1; then
                file_to_send=$(zenity --file-selection --multiple --separator=" " 2>/dev/null || true)
            fi
        fi

        if [[ -n "$file_to_send" ]]; then
            if command -v flatpak >/dev/null 2>&1 && flatpak info org.localsend.localsend_app >/dev/null 2>&1; then
                flatpak run --command=localsend --file-forwarding org.localsend.localsend_app @@u $file_to_send @@ >/dev/null 2>&1 &
                exit 0
            fi
            if command -v localsend >/dev/null 2>&1; then
                localsend $file_to_send >/dev/null 2>&1 &
                exit 0
            fi
            if [ -f /var/lib/flatpak/exports/bin/org.localsend.localsend_app ]; then
                /var/lib/flatpak/exports/bin/org.localsend.localsend_app @@u $file_to_send @@ >/dev/null 2>&1 &
                exit 0
            fi
        fi
        exit 0
    ' >/dev/null 2>&1 &
    echo '{"success": true, "action": "localsend_send_file"}'
}

sendfile_share() {
    localsend_send_file "${1:-}"
}

open_sendfile_settings() {
    open_localsend
}

ring_kdeconnect() {
    local id="${2:-}"
    if [[ -n "$id" ]] && command -v kdeconnect-cli >/dev/null 2>&1; then
        kdeconnect-cli -d "$id" --ring >/dev/null 2>&1 &
        echo '{"success": true, "action": "ring"}'
    else
        echo '{"success": false}'
    fi
}

ping_kdeconnect() {
    local id="${2:-}"
    if [[ -n "$id" ]] && command -v kdeconnect-cli >/dev/null 2>&1; then
        kdeconnect-cli -d "$id" --ping >/dev/null 2>&1 &
        echo '{"success": true, "action": "ping"}'
    else
        echo '{"success": false}'
    fi
}

share_kdeconnect() {
    local id=""
    local dev_name="Device"
    local file=""

    if [[ "${1:-}" == "kdeconnect_share" ]]; then
        id="${2:-}"
        dev_name="${3:-Device}"
        file="${4:-}"
    else
        id="${1:-}"
        dev_name="${2:-Device}"
        file="${3:-}"
    fi

    if [[ -z "$id" ]]; then
        echo '{"success": false, "error": "No device ID provided"}'
        return 1
    fi

    if [[ -z "$file" ]]; then
        if command -v kdialog >/dev/null 2>&1; then
            file=$(kdialog --title "Send File to $dev_name" --ok-label "Send" --getopenfilename --multiple --separate-output "$HOME" 2>/dev/null || true)
        elif command -v zenity >/dev/null 2>&1; then
            file=$(zenity --title="Send File to $dev_name" --ok-label="Send" --file-selection --multiple --separator="|" 2>/dev/null || true)
        fi
    fi

    if [[ -z "$file" ]]; then
        echo '{"success": false, "error": "No file selected", "canceled": true}'
        return 0
    fi

    local file_list=()
    while IFS= read -r f; do
        [[ -z "$f" ]] && continue
        if [[ "$f" == *"|"* ]]; then
            IFS='|' read -ra parts <<< "$f"
            for p in "${parts[@]}"; do
                [[ -f "$p" ]] && file_list+=("$p")
            done
        elif [[ -f "$f" ]]; then
            file_list+=("$f")
        fi
    done <<< "$file"

    if [[ ${#file_list[@]} -eq 0 ]]; then
        echo '{"success": false, "error": "Selected file does not exist"}'
        return 1
    fi

    local summary_text
    summary_text=$(basename "${file_list[0]}")
    if [[ ${#file_list[@]} -gt 1 ]]; then
        summary_text="${#file_list[@]} files"
    fi

    if command -v notify-send >/dev/null 2>&1; then
        notify-send -a "KDE Connect" -i "kdeconnect-tray-symbolic" "Sending File" "Sending $summary_text to $dev_name..."
    fi

    local sent_count=0
    for fp in "${file_list[@]}"; do
        if command -v kdeconnect-cli >/dev/null 2>&1; then
            if kdeconnect-cli -d "$id" --share "$fp" >/dev/null 2>&1; then
                ((sent_count++)) || true
            fi
        elif command -v qdbus6 >/dev/null 2>&1; then
            if qdbus6 org.kde.kdeconnect "/modules/kdeconnect/devices/$id/share" org.kde.kdeconnect.device.share.shareUrl "file://$fp" >/dev/null 2>&1; then
                ((sent_count++)) || true
            fi
        elif command -v qdbus >/dev/null 2>&1; then
            if qdbus org.kde.kdeconnect "/modules/kdeconnect/devices/$id/share" org.kde.kdeconnect.device.share.shareUrl "file://$fp" >/dev/null 2>&1; then
                ((sent_count++)) || true
            fi
        fi
    done

    if [[ $sent_count -gt 0 ]]; then
        if command -v notify-send >/dev/null 2>&1; then
            notify-send -a "KDE Connect" -i "kdeconnect-tray-symbolic" "File Sent" "Successfully sent $summary_text to $dev_name."
        fi
        echo "{\"success\": true, \"action\": \"share\", \"count\": $sent_count, \"device\": \"$dev_name\"}"
    else
        if command -v notify-send >/dev/null 2>&1; then
            notify-send -a "KDE Connect" -i "dialog-error" "Transfer Failed" "Could not send $summary_text to $dev_name."
        fi
        echo '{"success": false, "error": "Transfer failed"}'
    fi
}

sms_kdeconnect() {
    if command -v kdeconnect-sms >/dev/null 2>&1; then
        kdeconnect-sms >/dev/null 2>&1 &
        echo '{"success": true, "action": "sms"}'
    else
        echo '{"success": false}'
    fi
}

browse_kdeconnect() {
    local id="${2:-}"
    local qcmd="qdbus"
    if command -v qdbus6 >/dev/null 2>&1; then
        qcmd="qdbus6"
    fi
    if [[ -n "$id" ]]; then
        if [[ -n "$qcmd" ]]; then
            $qcmd org.kde.kdeconnect "/modules/kdeconnect/devices/$id/sftp" org.kde.kdeconnect.device.sftp.mountAndBrowse >/dev/null 2>&1 || true
        fi
        if command -v kdeconnect-cli >/dev/null 2>&1; then
            kdeconnect-cli -d "$id" --mount >/dev/null 2>&1 || true
        fi
        echo '{"success": true, "action": "browse"}'
    else
        echo '{"success": false}'
    fi
}

pair_kdeconnect() {
    local id="${2:-}"
    if [[ -n "$id" ]] && command -v kdeconnect-cli >/dev/null 2>&1; then
        kdeconnect-cli -d "$id" --pair >/dev/null 2>&1 || true
        echo '{"success": true, "action": "pair"}'
    else
        echo '{"success": false}'
    fi
}

unpair_kdeconnect() {
    local id="${2:-}"
    if [[ -n "$id" ]] && command -v kdeconnect-cli >/dev/null 2>&1; then
        kdeconnect-cli -d "$id" --unpair >/dev/null 2>&1 || true
        echo '{"success": true, "action": "unpair"}'
    else
        echo '{"success": false}'
    fi
}

refresh_kdeconnect() {
    if command -v kdeconnect-cli >/dev/null 2>&1; then
        kdeconnect-cli --refresh >/dev/null 2>&1 || true
    fi
    get_kdeconnect_devices
}

get_user_info() {
    local uid_val
    uid_val=$(id -u)
    local real_name=""
    local user_name="${USER:-$(whoami)}"
    local icon_file=""

    if command -v qdbus6 >/dev/null 2>&1; then
        real_name=$(qdbus6 --system org.freedesktop.Accounts "/org/freedesktop/Accounts/User${uid_val}" org.freedesktop.Accounts.User.RealName 2>/dev/null || true)
        icon_file=$(qdbus6 --system org.freedesktop.Accounts "/org/freedesktop/Accounts/User${uid_val}" org.freedesktop.Accounts.User.IconFile 2>/dev/null || true)
        local u
        u=$(qdbus6 --system org.freedesktop.Accounts "/org/freedesktop/Accounts/User${uid_val}" org.freedesktop.Accounts.User.UserName 2>/dev/null || true)
        [[ -n "$u" ]] && user_name="$u"
    elif command -v qdbus >/dev/null 2>&1; then
        real_name=$(qdbus --system org.freedesktop.Accounts "/org/freedesktop/Accounts/User${uid_val}" org.freedesktop.Accounts.User.RealName 2>/dev/null || true)
        icon_file=$(qdbus --system org.freedesktop.Accounts "/org/freedesktop/Accounts/User${uid_val}" org.freedesktop.Accounts.User.IconFile 2>/dev/null || true)
        local u
        u=$(qdbus --system org.freedesktop.Accounts "/org/freedesktop/Accounts/User${uid_val}" org.freedesktop.Accounts.User.UserName 2>/dev/null || true)
        [[ -n "$u" ]] && user_name="$u"
    fi

    if [[ -z "$real_name" ]]; then
        real_name=$(getent passwd "$user_name" 2>/dev/null | cut -d: -f5 | cut -d, -f1 || echo "$user_name")
    fi
    [[ -z "$real_name" ]] && real_name="$user_name"

    if [[ -n "$icon_file" && ! -f "$icon_file" ]]; then
        icon_file=""
    fi
    if [[ -z "$icon_file" ]]; then
        for f in "$HOME/.face" "$HOME/.face.icon" "$HOME/.avatar" "/var/lib/AccountsService/icons/$user_name"; do
            if [[ -f "$f" ]]; then
                icon_file="$f"
                break
            fi
        done
    fi

    local role="Standard"
    local acct_type=""
    if command -v qdbus6 >/dev/null 2>&1; then
        acct_type=$(qdbus6 --system org.freedesktop.Accounts "/org/freedesktop/Accounts/User${uid_val}" org.freedesktop.Accounts.User.AccountType 2>/dev/null || true)
    elif command -v qdbus >/dev/null 2>&1; then
        acct_type=$(qdbus --system org.freedesktop.Accounts "/org/freedesktop/Accounts/User${uid_val}" org.freedesktop.Accounts.User.AccountType 2>/dev/null || true)
    fi

    if [[ "$acct_type" == "1" ]]; then
        role="Administrator"
    elif [[ -z "$acct_type" || "$acct_type" == "0" ]]; then
        if groups 2>/dev/null | grep -E '\b(wheel|sudo|admin)\b' >/dev/null; then
            role="Administrator"
        fi
    fi

    real_name=$(echo "$real_name" | sed 's/"/\\"/g')
    user_name=$(echo "$user_name" | sed 's/"/\\"/g')
    icon_file=$(echo "$icon_file" | sed 's/"/\\"/g')
    role=$(echo "$role" | sed 's/"/\\"/g')

    echo "{\"user_real_name\": \"$real_name\", \"user_name\": \"$user_name\", \"user_avatar\": \"$icon_file\", \"user_role\": \"$role\"}"
}

open_user_management() {
    if command -v kcmshell6 >/dev/null 2>&1; then
        kcmshell6 kcm_users >/dev/null 2>&1 &
    elif command -v systemsettings >/dev/null 2>&1; then
        systemsettings kcm_users >/dev/null 2>&1 &
    elif command -v gnome-control-center >/dev/null 2>&1; then
        gnome-control-center user-accounts >/dev/null 2>&1 &
    fi
}

get_dnd_status() {
    local muted="false"
    if command -v kreadconfig6 >/dev/null 2>&1; then
        local read_val
        read_val=$(kreadconfig6 --file plasmanotifyrc --group DoNotDisturb --key NotificationSoundsMuted 2>/dev/null || true)
        if [[ "$read_val" == "true" ]]; then
            muted="true"
        fi
    fi
    echo "{\"dnd_enabled\": $muted}"
}

toggle_dnd() {
    if command -v qdbus6 >/dev/null 2>&1; then
        qdbus6 org.kde.kglobalaccel /component/plasmashell org.kde.kglobalaccel.Component.invokeShortcut "toggle do not disturb" >/dev/null 2>&1 || true
    fi
    get_dnd_status
}

get_airplane_status() {
    local air="false"
    if command -v rfkill >/dev/null 2>&1; then
        local wlan_b bt_b
        wlan_b=$(rfkill list wifi 2>/dev/null | grep -i "Soft blocked: yes" || true)
        bt_b=$(rfkill list bluetooth 2>/dev/null | grep -i "Soft blocked: yes" || true)
        if [[ -n "$wlan_b" && -n "$bt_b" ]]; then
            air="true"
        fi
    elif command -v nmcli >/dev/null 2>&1; then
        local w_rad
        w_rad=$(nmcli radio all 2>/dev/null || true)
        if echo "$w_rad" | grep -q "disabled"; then
            air="true"
        fi
    fi
    echo "$air"
}

toggle_airplane() {
    local cur
    cur=$(get_airplane_status)
    if [[ "$cur" == "true" ]]; then
        if command -v rfkill >/dev/null 2>&1; then
            rfkill unblock all 2>/dev/null || true
        fi
        if command -v nmcli >/dev/null 2>&1; then
            nmcli radio all on 2>/dev/null || true
        fi
        if command -v bluetoothctl >/dev/null 2>&1; then
            bluetoothctl power on >/dev/null 2>&1 || true
        fi
        echo '{"airplane_mode": false}'
    else
        if command -v rfkill >/dev/null 2>&1; then
            rfkill block all 2>/dev/null || true
        fi
        if command -v nmcli >/dev/null 2>&1; then
            nmcli radio all off 2>/dev/null || true
        fi
        echo '{"airplane_mode": true}'
    fi
}

get_installed_screenshot_tools_json() {
    if command -v python3 >/dev/null 2>&1; then
        python3 - << 'PYEOF'
import os, sys, glob, json

data_dirs = []
home_app = os.path.expanduser("~/.local/share/applications")
if os.path.isdir(home_app): data_dirs.append(home_app)

xdg_data_dirs = os.environ.get("XDG_DATA_DIRS", "/usr/local/share:/usr/share").split(":")
for xd in xdg_data_dirs:
    app_dir = os.path.join(xd, "applications")
    if os.path.isdir(app_dir) and app_dir not in data_dirs:
        data_dirs.append(app_dir)

for extra in ["/var/lib/flatpak/exports/share/applications", 
              os.path.expanduser("~/.local/share/flatpak/exports/share/applications"),
              "/var/lib/snapd/desktop/applications",
              "/usr/share/applications",
              "/usr/local/share/applications"]:
    if os.path.isdir(extra) and extra not in data_dirs:
        data_dirs.append(extra)

def parse_desktop_file(filepath):
    try:
        with open(filepath, "r", encoding="utf-8", errors="ignore") as f:
            content = f.read()
    except Exception:
        return None

    sections = {}
    current_sec = None
    for line in content.splitlines():
        line = line.strip()
        if not line or line.startswith("#"):
            continue
        if line.startswith("[") and line.endswith("]"):
            current_sec = line[1:-1]
            sections[current_sec] = {}
        elif current_sec and "=" in line:
            k, v = line.split("=", 1)
            sections[current_sec][k.strip()] = v.strip()

    main = sections.get("Desktop Entry", {})
    if not main or main.get("Type") != "Application":
        return None
    if main.get("NoDisplay", "false").lower() == "true":
        return None

    name = main.get("Name", "")
    generic = main.get("GenericName", "")
    comment = main.get("Comment", "")
    keywords = main.get("Keywords", "")
    categories = main.get("Categories", "")
    exec_cmd = main.get("Exec", "")

    exec_clean = " ".join([arg for arg in exec_cmd.split() if not arg.startswith("%")])

    capture_exec = None
    for sec_name, sec_data in sections.items():
        if sec_name.startswith("Desktop Action"):
            s_name = sec_data.get("Name", "").lower()
            s_exec = sec_data.get("Exec", "")
            if any(w in s_name for w in ["screenshot", "capture", "gui", "region", "rectangular"]):
                clean_action_exec = " ".join([arg for arg in s_exec.split() if not arg.startswith("%")])
                if clean_action_exec:
                    capture_exec = clean_action_exec
                    break

    return {
        "name": name,
        "generic": generic,
        "comment": comment,
        "keywords": keywords,
        "categories": categories,
        "exec": capture_exec or exec_clean
    }

seen_keys = set()
tools_list = []

for d in data_dirs:
    for f in sorted(glob.glob(os.path.join(d, "*.desktop"))):
        base_id = os.path.basename(f)
        parsed = parse_desktop_file(f)
        if not parsed:
            continue

        text = (parsed["name"] + " " + parsed["generic"] + " " + parsed["keywords"] + " " + parsed["categories"] + " " + base_id).lower()

        is_tool = False
        if "screenshot" in parsed["generic"].lower() or "screenshot" in parsed["keywords"].lower():
            is_tool = True
        elif any(sig in base_id.lower() for sig in ["spectacle", "flameshot", "ksnip", "scrot", "grim", "shutter", "gnome-screenshot", "screenshooter"]):
            is_tool = True
        elif "screenshooter" in parsed["categories"].lower():
            is_tool = True

        if is_tool:
            if "spectacle" in text:
                key = "spectacle"
                label = "Spectacle (KDE)"
            elif "flameshot" in text:
                key = "flameshot"
                label = "Flameshot"
            elif "gnome-screenshot" in text:
                key = "gnome-screenshot"
                label = "GNOME Screenshot"
            elif "ksnip" in text:
                key = "ksnip"
                label = "Ksnip"
            elif "screenshooter" in text:
                key = "xfce4-screenshooter"
                label = "XFCE Screenshooter"
            elif "shutter" in text:
                key = "shutter"
                label = "Shutter"
            else:
                key = base_id[:-8] if base_id.endswith(".desktop") else base_id
                label = parsed["name"] or key

            if key not in seen_keys:
                seen_keys.add(key)
                tools_list.append({
                    "text": label,
                    "value": key,
                    "exec": parsed["exec"],
                    "desktop_id": base_id
                })

# CLI tools check
cli_tools = [
    ("scrot", "Scrot", "scrot -s ~/Pictures/Screenshot_%Y-%m-%d_%H-%M-%S.png"),
    ("grim", "Grim / Slurp (Wayland)", "slurp | grim -g - ~/Pictures/Screenshot_$(date +%Y%m%d_%H%M%S).png"),
]
for cmd, label, exec_str in cli_tools:
    if cmd not in seen_keys:
        in_path = any(os.access(os.path.join(p, cmd), os.X_OK) for p in os.environ.get("PATH", "").split(":") if os.path.isdir(p))
        if in_path:
            seen_keys.add(cmd)
            tools_list.append({
                "text": label,
                "value": cmd,
                "exec": exec_str,
                "desktop_id": ""
            })

items = [{"text": "Auto Detect (Desktop Default)", "value": "auto"}]
for t in tools_list:
    items.append({"text": t["text"], "value": t["value"]})

res = {
    "has_screenshot_tool": len(tools_list) > 0,
    "has_spectacle": "spectacle" in seen_keys,
    "has_flameshot": "flameshot" in seen_keys,
    "has_gnome_screenshot": "gnome-screenshot" in seen_keys,
    "has_ksnip": "ksnip" in seen_keys,
    "has_xfce_screenshooter": "xfce4-screenshooter" in seen_keys,
    "has_scrot": "scrot" in seen_keys,
    "has_grim": "grim" in seen_keys,
    "installed_tools": items,
    "installed_screenshot_tools": items
}
print(json.dumps(res))
PYEOF
        return 0
    fi

    # Fallback if python3 is unavailable
    local has_spec="false"
    local has_flame="false"
    local has_gnome="false"
    local has_ksnip="false"
    local has_xfce="false"
    local has_scrot="false"
    local has_grim="false"
    local any_tool="false"

    (command -v spectacle >/dev/null 2>&1 || [ -f /usr/share/applications/org.kde.spectacle.desktop ]) && has_spec="true"
    (command -v flameshot >/dev/null 2>&1 || command -v org.flameshot.Flameshot >/dev/null 2>&1 || [ -x /var/lib/flatpak/exports/bin/org.flameshot.Flameshot ] || [ -f /var/lib/flatpak/exports/share/applications/org.flameshot.Flameshot.desktop ]) && has_flame="true"
    (command -v gnome-screenshot >/dev/null 2>&1 || [ -f /usr/share/applications/org.gnome.Screenshot.desktop ]) && has_gnome="true"
    (command -v ksnip >/dev/null 2>&1 || [ -f /usr/share/applications/org.ksnip.ksnip.desktop ]) && has_ksnip="true"
    (command -v xfce4-screenshooter >/dev/null 2>&1 || [ -f /usr/share/applications/xfce4-screenshooter.desktop ]) && has_xfce="true"
    command -v scrot >/dev/null 2>&1 && has_scrot="true"
    (command -v grimblast >/dev/null 2>&1 || command -v grim >/dev/null 2>&1) && has_grim="true"

    if [[ "$has_spec" == "true" || "$has_flame" == "true" || "$has_gnome" == "true" || "$has_ksnip" == "true" || "$has_xfce" == "true" || "$has_scrot" == "true" || "$has_grim" == "true" ]]; then
        any_tool="true"
    fi

    local items=()
    items+=('{"text": "Auto Detect (Desktop Default)", "value": "auto"}')
    [[ "$has_spec" == "true" ]] && items+=('{"text": "Spectacle (KDE)", "value": "spectacle"}')
    [[ "$has_flame" == "true" ]] && items+=('{"text": "Flameshot", "value": "flameshot"}')
    [[ "$has_gnome" == "true" ]] && items+=('{"text": "GNOME Screenshot", "value": "gnome-screenshot"}')
    [[ "$has_ksnip" == "true" ]] && items+=('{"text": "Ksnip", "value": "ksnip"}')
    [[ "$has_xfce" == "true" ]] && items+=('{"text": "XFCE Screenshooter", "value": "xfce4-screenshooter"}')
    [[ "$has_scrot" == "true" ]] && items+=('{"text": "Scrot", "value": "scrot"}')
    [[ "$has_grim" == "true" ]] && items+=('{"text": "Grim / Slurp (Wayland)", "value": "grim"}')

    local json_tools
    json_tools=$(IFS=,; echo "[${items[*]}]")

    cat <<EOF
{
  "has_spectacle": $has_spec,
  "has_flameshot": $has_flame,
  "has_gnome_screenshot": $has_gnome,
  "has_ksnip": $has_ksnip,
  "has_xfce_screenshooter": $has_xfce,
  "has_scrot": $has_scrot,
  "has_grim": $has_grim,
  "has_screenshot_tool": $any_tool,
  "installed_tools": $json_tools,
  "installed_screenshot_tools": $json_tools
}
EOF
}

get_installed_connectivity_tools_json() {
    if command -v python3 >/dev/null 2>&1; then
        python3 - << 'PYEOF'
import os, sys, shutil, json, subprocess

has_kde = False
if shutil.which("kdeconnect-cli") or shutil.which("kdeconnect-app") or os.path.isfile("/usr/share/applications/org.kde.kdeconnect.app.desktop"):
    has_kde = True

has_localsend = False
if os.path.exists("/var/lib/flatpak/exports/bin/org.localsend.localsend_app") or \
   os.path.exists("/usr/bin/localsend") or \
   os.path.exists("/usr/local/bin/localsend") or \
   shutil.which("localsend") or shutil.which("localsend_app") or \
   os.path.isfile("/var/lib/flatpak/exports/share/applications/org.localsend.localsend_app.desktop") or \
   os.path.isfile("/usr/share/applications/org.localsend.localsend_app.desktop"):
    has_localsend = True
elif shutil.which("flatpak"):
    try:
        proc = subprocess.run(["flatpak", "info", "org.localsend.localsend_app"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if proc.returncode == 0:
            has_localsend = True
    except Exception:
        pass

installed = []
if has_kde:
    installed.append({"text": "KDE Connect", "value": "kdeconnect"})
if has_localsend:
    installed.append({"text": "Send Local", "value": "localsend"})

print(json.dumps({
    "has_kdeconnect": has_kde,
    "has_localsend": has_localsend,
    "has_sendfile": has_localsend,
    "installed_tools": installed,
    "installed_connectivity_tools": installed
}))
PYEOF
    else
        local has_kde="false"
        if command -v kdeconnect-cli >/dev/null 2>&1 || command -v kdeconnect-app >/dev/null 2>&1 || [ -f /usr/share/applications/org.kde.kdeconnect.app.desktop ]; then
            has_kde="true"
        fi
        local has_ls="false"
        if command -v localsend >/dev/null 2>&1 || [ -f "/var/lib/flatpak/exports/bin/org.localsend.localsend_app" ] || [ -f "/var/lib/flatpak/exports/share/applications/org.localsend.localsend_app.desktop" ]; then
            has_ls="true"
        elif command -v flatpak >/dev/null 2>&1 && flatpak info org.localsend.localsend_app >/dev/null 2>&1; then
            has_ls="true"
        fi
        local tools="[]"
        if [ "$has_kde" = "true" ] && [ "$has_ls" = "true" ]; then
            tools='[{"text": "KDE Connect", "value": "kdeconnect"}, {"text": "Send Local", "value": "localsend"}]'
        elif [ "$has_kde" = "true" ]; then
            tools='[{"text": "KDE Connect", "value": "kdeconnect"}]'
        elif [ "$has_ls" = "true" ]; then
            tools='[{"text": "Send Local", "value": "localsend"}]'
        fi
        echo "{\"has_kdeconnect\": $has_kde, \"has_localsend\": $has_ls, \"has_sendfile\": $has_ls, \"installed_tools\": $tools, \"installed_connectivity_tools\": $tools}"
    fi
}

get_localsend_status_json() {
    if command -v python3 >/dev/null 2>&1; then
        python3 - << 'PYEOF'
import os, sys, socket, json, subprocess, shutil

installed = False
if os.path.exists("/var/lib/flatpak/exports/bin/org.localsend.localsend_app") or \
   os.path.exists("/usr/bin/localsend") or \
   os.path.exists("/usr/local/bin/localsend") or \
   os.path.isfile("/var/lib/flatpak/exports/share/applications/org.localsend.localsend_app.desktop") or \
   os.path.isfile("/usr/share/applications/org.localsend.localsend_app.desktop"):
    installed = True
elif shutil.which("localsend") or shutil.which("localsend_app"):
    installed = True
elif shutil.which("flatpak"):
    try:
        proc = subprocess.run(["flatpak", "info", "org.localsend.localsend_app"], stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        if proc.returncode == 0:
            installed = True
    except Exception:
        pass

# Check if running: socket port 53317 or flatpak ps or exact binary in /proc
is_running = False
try:
    s = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    s.settimeout(0.15)
    if s.connect_ex(('127.0.0.1', 53317)) == 0:
        is_running = True
    s.close()
except Exception:
    pass

if not is_running:
    try:
        proc = subprocess.run(["flatpak", "ps", "--columns=application"], stdout=subprocess.PIPE, stderr=subprocess.DEVNULL, text=True, timeout=0.8)
        if proc.returncode == 0 and "org.localsend.localsend_app" in proc.stdout:
            is_running = True
    except Exception:
        pass

if not is_running:
    try:
        my_pid = os.getpid()
        my_ppid = os.getppid()
        for pid_dir in os.listdir('/proc'):
            if not pid_dir.isdigit():
                continue
            pid = int(pid_dir)
            if pid in (my_pid, my_ppid):
                continue
            try:
                with open(f"/proc/{pid}/comm", "r") as f:
                    comm = f.read().strip()
                if comm in ("localsend", "localsend_app"):
                    is_running = True
                    break
                exe = os.path.realpath(f"/proc/{pid}/exe")
                if os.path.basename(exe) in ("localsend", "localsend_app"):
                    is_running = True
                    break
            except Exception:
                continue
    except Exception:
        pass

# Get local IP
local_ip = ""
try:
    s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
    s.connect(("8.8.8.8", 80))
    local_ip = s.getsockname()[0]
    s.close()
except Exception:
    pass

devices = []
# Fast UDP multicast probe for nearby LocalSend peers
try:
    sock = socket.socket(socket.AF_INET, socket.SOCK_DGRAM, socket.IPPROTO_UDP)
    sock.setsockopt(socket.IPPROTO_IP, socket.IP_MULTICAST_TTL, 2)
    sock.settimeout(0.35)
    msg = json.dumps({
        "alias": socket.gethostname() or "KDE Plasma",
        "version": "2.0",
        "deviceModel": "Linux",
        "deviceType": "desktop",
        "fingerprint": "kde-plasma-quicksettings",
        "port": 53317,
        "protocol": "https",
        "download": False,
        "announcement": True,
        "announce": True
    }).encode('utf-8')
    sock.sendto(msg, ("224.0.0.167", 53317))
    seen_ips = set()
    while True:
        try:
            data, addr = sock.recvfrom(4096)
            if addr[0] != local_ip and addr[0] != "127.0.0.1" and addr[0] not in seen_ips:
                seen_ips.add(addr[0])
                parsed = json.loads(data.decode('utf-8', errors='ignore'))
                devices.append({
                    "id": addr[0],
                    "ip": addr[0],
                    "name": parsed.get("alias", addr[0]),
                    "deviceModel": parsed.get("deviceModel", "Nearby Device"),
                    "deviceType": parsed.get("deviceType", "mobile"),
                    "port": parsed.get("port", 53317),
                    "protocol": parsed.get("protocol", "https")
                })
        except (socket.timeout, Exception):
            break
    sock.close()
except Exception:
    pass

status_text = "Ready"
if is_running:
    status_text = "Running" if not devices else f"{len(devices)} device(s) online"
elif not installed:
    status_text = "Not Installed"

print(json.dumps({
    "installed": installed,
    "running": is_running,
    "connected": is_running,
    "local_ip": local_ip,
    "port": 53317,
    "multicast": "224.0.0.167:53317",
    "status_text": status_text,
    "device_name": status_text,
    "devices": devices,
    "device_count": len(devices)
}))
PYEOF
    else
        echo '{"installed": true, "running": false, "connected": false, "local_ip": "", "port": 53317, "multicast": "224.0.0.167:53317", "status_text": "Ready", "device_name": "Ready", "devices": [], "device_count": 0}'
    fi
}

get_sendfile_status_json() {
    get_localsend_status_json
}

get_all_status() {
    local mic_muted
    mic_muted=$(get_mic_status)
    local mic_apps
    mic_apps=$(get_mic_apps)
    local loc_apps
    loc_apps=$(get_location_apps)
    local loc_enabled
    loc_enabled=$(get_location_status)
    if [[ "$loc_apps" != "[]" && "$loc_apps" != "" && "$loc_apps" != "null" ]]; then
        loc_enabled="true"
    fi
    local cam_blocked
    cam_blocked=$(get_camera_status)
    local cam_apps
    cam_apps=$(get_camera_apps)
    local kde_status
    kde_status=$(get_kdeconnect_status)
    local sf_status
    sf_status=$(get_sendfile_status_json)
    local conn_tools
    conn_tools=$(get_installed_connectivity_tools_json)
    local uinfo
    uinfo=$(get_user_info)
    local dnd_info
    dnd_info=$(get_dnd_status)
    local air_info
    air_info=$(get_airplane_status)

    local sc_json
    sc_json=$(get_installed_screenshot_tools_json)
    local sc_inner="${sc_json#\{}"
    sc_inner="${sc_inner%\}}"

    local cur_scheme
    cur_scheme=$(kreadconfig6 --file kdeglobals --group General --key ColorScheme 2>/dev/null || echo "BreezeLight")
    local is_dark="false"
    if [[ "$cur_scheme" =~ [Dd]ark ]]; then
        is_dark="true"
    fi

    cat <<EOF
{
  "mic_muted": $mic_muted,
  "mic_apps": $mic_apps,
  "location_enabled": $loc_enabled,
  "location_apps": $loc_apps,
  "camera_blocked": $cam_blocked,
  "camera_apps": $cam_apps,
  "kdeconnect": $kde_status,
  "localsend": $sf_status,
  "sendfile": $sf_status,
  "connectivity_tools": $conn_tools,
  "user": $uinfo,
  "dnd": $dnd_info,
  "airplane_mode": $air_info,
  "dark_mode": $is_dark,
  "color_scheme": "$cur_scheme",
  $sc_inner
}
EOF
}

trigger_screenshot() {
    local tool="${1:-auto}"
    # Use detached nohup subshell so it survives devices.sh script termination
    nohup bash -c '
        tool="'"$tool"'"
        sleep 0.35

        launch() {
            if command -v "$1" >/dev/null 2>&1; then
                "$@" >/dev/null 2>&1 &
                return 0
            fi
            return 1
        }

        take_spectacle() {
            launch spectacle -r || launch spectacle -g || launch spectacle || \
            launch org.kde.spectacle -r || launch org.kde.spectacle || \
            (command -v flatpak >/dev/null 2>&1 && flatpak run org.kde.spectacle -r >/dev/null 2>&1 &) || \
            launch gtk-launch org.kde.spectacle
        }

        take_flameshot() {
            launch flameshot gui || launch flameshot || \
            launch org.flameshot.Flameshot gui || launch org.flameshot.Flameshot || \
            launch /var/lib/flatpak/exports/bin/org.flameshot.Flameshot gui || \
            (command -v flatpak >/dev/null 2>&1 && flatpak run org.flameshot.Flameshot gui >/dev/null 2>&1 &) || \
            launch /snap/bin/flameshot gui || \
            launch gtk-launch org.flameshot.Flameshot
        }

        take_gnome() {
            launch gnome-screenshot -i || launch gnome-screenshot -a || launch gnome-screenshot || \
            launch gtk-launch org.gnome.Screenshot
        }

        take_ksnip() {
            launch ksnip -r || launch ksnip || launch gtk-launch org.ksnip.ksnip
        }

        take_xfce() {
            launch xfce4-screenshooter -r || launch xfce4-screenshooter || launch gtk-launch xfce4-screenshooter
        }

        take_scrot() {
            local out_dir="${HOME}/Pictures"
            mkdir -p "$out_dir" 2>/dev/null || out_dir="/tmp"
            launch scrot -s "$out_dir/Screenshot_%Y-%m-%d_%H-%M-%S.png" || launch scrot
        }

        take_grim() {
            if command -v grimblast >/dev/null 2>&1; then
                launch grimblast copy area
            elif command -v slurp >/dev/null 2>&1 && command -v grim >/dev/null 2>&1; then
                local out_dir="${HOME}/Pictures"
                mkdir -p "$out_dir" 2>/dev/null || out_dir="/tmp"
                slurp 2>/dev/null | grim -g - "$out_dir/Screenshot_$(date +%Y%m%d_%H%M%S).png" >/dev/null 2>&1 &
            fi
        }

        take_generic() {
            local t="$1"
            if command -v gtk-launch >/dev/null 2>&1; then
                launch gtk-launch "$t" && return 0
                launch gtk-launch "$t.desktop" && return 0
            fi
            if command -v gio >/dev/null 2>&1; then
                launch gio launch "$t" && return 0
            fi
            if command -v "$t" >/dev/null 2>&1; then
                launch "$t" && return 0
            fi
            return 1
        }

        case "$tool" in
            spectacle)
                take_spectacle || take_flameshot || take_gnome || take_ksnip || take_xfce || take_scrot || take_grim
                ;;
            flameshot)
                take_flameshot || take_spectacle || take_gnome || take_ksnip || take_xfce || take_scrot || take_grim
                ;;
            gnome-screenshot|gnome)
                take_gnome || take_spectacle || take_flameshot || take_ksnip || take_xfce || take_scrot || take_grim
                ;;
            ksnip)
                take_ksnip || take_spectacle || take_flameshot || take_gnome || take_xfce || take_scrot || take_grim
                ;;
            xfce4-screenshooter|xfce)
                take_xfce || take_spectacle || take_flameshot || take_gnome || take_ksnip || take_scrot || take_grim
                ;;
            scrot)
                take_scrot || take_spectacle || take_flameshot || take_gnome || take_ksnip || take_xfce || take_grim
                ;;
            grim|grimblast)
                take_grim || take_spectacle || take_flameshot || take_gnome || take_ksnip || take_xfce || take_scrot
                ;;
            auto)
                if [[ "${XDG_CURRENT_DESKTOP:-}" =~ (KDE|Plasma) ]] && (command -v spectacle >/dev/null 2>&1 || [ -f /usr/share/applications/org.kde.spectacle.desktop ]); then
                    take_spectacle
                elif [[ "${XDG_CURRENT_DESKTOP:-}" =~ (GNOME|Ubuntu) ]] && (command -v gnome-screenshot >/dev/null 2>&1 || [ -f /usr/share/applications/org.gnome.Screenshot.desktop ]); then
                    take_gnome
                elif command -v spectacle >/dev/null 2>&1 || [ -f /usr/share/applications/org.kde.spectacle.desktop ]; then
                    take_spectacle
                elif command -v flameshot >/dev/null 2>&1 || command -v org.flameshot.Flameshot >/dev/null 2>&1 || [ -x /var/lib/flatpak/exports/bin/org.flameshot.Flameshot ]; then
                    take_flameshot
                elif command -v gnome-screenshot >/dev/null 2>&1; then
                    take_gnome
                elif command -v ksnip >/dev/null 2>&1; then
                    take_ksnip
                elif command -v xfce4-screenshooter >/dev/null 2>&1; then
                    take_xfce
                elif command -v grimblast >/dev/null 2>&1 || (command -v grim >/dev/null 2>&1 && command -v slurp >/dev/null 2>&1); then
                    take_grim
                elif command -v scrot >/dev/null 2>&1; then
                    take_scrot
                else
                    take_generic "$tool"
                fi
                ;;
            *)
                take_generic "$tool" || take_spectacle || take_flameshot
                ;;
        esac
    ' >/dev/null 2>&1 &
}

case "$CMD" in
    status)
        get_all_status
        ;;
    airplane_status)
        echo "{\"airplane_mode\": $(get_airplane_status)}"
        ;;
    toggle_airplane)
        toggle_airplane
        ;;
    camera_status)
        echo "{\"camera_blocked\": $(get_camera_status)}"
        ;;
    camera_apps)
        echo "{\"camera_apps\": $(get_camera_apps)}"
        ;;
    stop_camera_app)
        stop_camera_app "${2:-}"
        ;;
    toggle_camera)
        toggle_camera
        ;;
    dnd_status)
        get_dnd_status
        ;;
    toggle_dnd)
        toggle_dnd
        ;;
    user_info)
        get_user_info
        ;;
    open_user_management)
        open_user_management
        ;;
    mic_status)
        echo "{\"mic_muted\": $(get_mic_status)}"
        ;;
    mic_apps)
        echo "{\"mic_apps\": $(get_mic_apps)}"
        ;;
    stop_mic_app)
        stop_mic_app "${2:-}"
        ;;
    toggle_mic)
        toggle_mic
        ;;
    location_status)
        cur_apps=$(get_location_apps)
        cur_en=$(get_location_status)
        if [[ "$cur_apps" != "[]" && "$cur_apps" != "" && "$cur_apps" != "null" ]]; then
            cur_en="true"
        fi
        echo "{\"location_enabled\": $cur_en}"
        ;;
    location_apps)
        cur_apps=$(get_location_apps)
        cur_en=$(get_location_status)
        if [[ "$cur_apps" != "[]" && "$cur_apps" != "" && "$cur_apps" != "null" ]]; then
            cur_en="true"
        fi
        echo "{\"location_enabled\": $cur_en, \"location_apps\": $cur_apps}"
        ;;
    stop_location_app)
        stop_location_app "${2:-}"
        ;;
    toggle_location)
        toggle_location
        ;;
    kdeconnect_status)
        get_kdeconnect_status
        ;;
    kdeconnect_devices|kdeconnect_list)
        get_kdeconnect_devices
        ;;
    kdeconnect_open)
        open_kdeconnect
        ;;
    kdeconnect_ring)
        ring_kdeconnect "$@"
        ;;
    kdeconnect_ping)
        ping_kdeconnect "$@"
        ;;
    kdeconnect_share)
        share_kdeconnect "$@"
        ;;
    kdeconnect_sms)
        sms_kdeconnect
        ;;
    kdeconnect_browse)
        browse_kdeconnect "$@"
        ;;
    kdeconnect_pair)
        pair_kdeconnect "$@"
        ;;
    kdeconnect_unpair)
        unpair_kdeconnect "$@"
        ;;
    kdeconnect_refresh)
        refresh_kdeconnect
        ;;
    open_localsend|send_file_open|open_send_file)
        open_localsend
        ;;
    localsend_start_receive)
        localsend_start_receive
        ;;
    localsend_stop_receive)
        localsend_stop_receive
        ;;
    localsend_toggle_receive)
        localsend_toggle_receive
        ;;
    localsend_status|sendfile_status)
        get_localsend_status_json
        ;;
    localsend_browse_file)
        localsend_browse_file
        ;;
    localsend_send_file|sendfile_share)
        localsend_send_file "${2:-}"
        ;;
    localsend_send_to_peer)
        localsend_send_to_peer "${2:-}" "${3:-}" "${4:-}" "${5:-}"
        ;;
    open_localsend_settings|open_sendfile_settings)
        open_localsend
        ;;
    check_connectivity_tools)
        get_installed_connectivity_tools_json
        ;;
    screenshot)
        trigger_screenshot "${2:-auto}"
        ;;
    check_screenshot_tools)
        get_installed_screenshot_tools_json
        ;;
    *)
        echo "Usage: $0 {status|camera_status|toggle_camera|dnd_status|toggle_dnd|user_info|open_user_management|mic_status|toggle_mic|location_status|toggle_location|kdeconnect_status|kdeconnect_devices|kdeconnect_open|kdeconnect_ring|kdeconnect_ping|kdeconnect_share|kdeconnect_sms|kdeconnect_browse|kdeconnect_pair|kdeconnect_unpair|kdeconnect_refresh|sendfile_status|open_send_file|sendfile_share|open_sendfile_settings|check_connectivity_tools}"
        exit 1
        ;;
esac

