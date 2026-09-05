#!/usr/bin/env bash
set -e

# Colors for output
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
NC='\033[0m' # No Color

REPO_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" 2>/dev/null && pwd || echo "")"
LADSPA_TARGET_DIR="$HOME/.ladspa"
PW_CONFIG_DIR="$HOME/.config/pipewire/filter-chain.conf.d"
SYSTEMD_USER_DIR="$HOME/.config/systemd/user"
BIN_DIR="$HOME/.local/bin"

# Handle standalone execution (e.g. curl -fsSL ... | bash)
if [ -z "$REPO_DIR" ] || [ ! -d "$REPO_DIR/configs" ]; then
    echo -e "${YELLOW}==> Standalone execution detected. Setting up repository in ~/.local/share/pipewire-virtual-mic...${NC}"
    TARGET_REPO="$HOME/.local/share/pipewire-virtual-mic"
    mkdir -p "$(dirname "$TARGET_REPO")"
    if [ -d "$TARGET_REPO/.git" ]; then
        echo "Updating existing local repository..."
        git -C "$TARGET_REPO" pull --quiet || true
    else
        rm -rf "$TARGET_REPO"
        git clone --quiet https://github.com/ThanabordeeN/pipewire-virtual-mic.git "$TARGET_REPO"
    fi
    exec bash "$TARGET_REPO/install.sh" "$@"
fi

echo -e "${BLUE}======================================================${NC}"
echo -e "${BLUE}   PipeWire AI Virtual Microphone Installer            ${NC}"
echo -e "${BLUE}======================================================${NC}"

# 1. Detect Package Manager & Distro
install_dependencies() {
    echo -e "${YELLOW}==> [1/5] Checking and installing dependencies...${NC}"
    
    if command -v dnf >/dev/null 2>&1; then
        echo "Detected Fedora / RHEL (dnf)"
        sudo dnf install -y pipewire pipewire-pulseaudio wireplumber ladspa ladspa-tap-plugins ladspa-swh-plugins onnxruntime 2>/dev/null || {
            echo "Note: Some packages may need to be installed manually or are already installed."
        }
    elif command -v apt >/dev/null 2>&1; then
        echo "Detected Ubuntu / Debian (apt)"
        sudo apt update -qq
        sudo apt install -y pipewire pipewire-pulse wireplumber ladspa-sdk tap-plugins swh-plugins libwebrtc-audio-processing1 2>/dev/null || true
    elif command -v pacman >/dev/null 2>&1; then
        echo "Detected Arch Linux (pacman)"
        sudo pacman -S --needed --noconfirm pipewire pipewire-pulse wireplumber ladspa swh-plugins 2>/dev/null || true
    elif command -v zypper >/dev/null 2>&1; then
        echo "Detected openSUSE (zypper)"
        sudo zypper install -y pipewire pipewire-pulseaudio wireplumber ladspa 2>/dev/null || true
    else
        echo -e "${YELLOW}⚠️ Unknown package manager. Please ensure PipeWire, WirePlumber and LADSPA are installed.${NC}"
    fi
}

# Parse command-line options
NO_DEPS=false
TARGET_MIC=""

while [[ $# -gt 0 ]]; do
    case "$1" in
        --no-deps)
            NO_DEPS=true
            shift
            ;;
        --mic|--source)
            TARGET_MIC="$2"
            shift 2
            ;;
        -h|--help)
            echo "Usage: $0 [options]"
            echo ""
            echo "Options:"
            echo "  --no-deps          Skip package manager dependency installation"
            echo "  --mic <node_name>  Specify hardware microphone node for echo cancellation"
            echo "  -h, --help         Show this help message"
            exit 0
            ;;
        *)
            echo -e "${YELLOW}Unknown option: $1 (ignoring)${NC}"
            shift
            ;;
    esac
done

# Ask or proceed with dependency installation
if [ "$NO_DEPS" != "true" ]; then
    install_dependencies
fi

# 2. Setup LADSPA Plugins
echo -e "${YELLOW}==> [2/6] Setting up LADSPA plugins directory in $LADSPA_TARGET_DIR...${NC}"
mkdir -p "$LADSPA_TARGET_DIR"

# Copy from existing local repo plugins/ if present
if [ -d "$REPO_DIR/plugins" ]; then
    cp -rn "$REPO_DIR/plugins"/* "$LADSPA_TARGET_DIR/" 2>/dev/null || true
fi

# Download missing AI plugins if needed
if [ -f "$REPO_DIR/scripts/download-plugins.sh" ]; then
    bash "$REPO_DIR/scripts/download-plugins.sh" "$LADSPA_TARGET_DIR"
fi

# 3. Locate libonnxruntime.so
echo -e "${YELLOW}==> [3/6] Locating ONNX Runtime dynamic library...${NC}"
ORT_PATH=""
for path in \
    "/usr/lib64/libonnxruntime.so.1" \
    "/usr/lib64/libonnxruntime.so" \
    "/usr/lib/x86_64-linux-gnu/libonnxruntime.so" \
    "/usr/lib/libonnxruntime.so" \
    "/usr/local/lib/libonnxruntime.so" \
    "$HOME/.local/lib/libonnxruntime.so" \
    "$LADSPA_TARGET_DIR/libonnxruntime.so"; do
    if [ -f "$path" ] || [ -L "$path" ]; then
        ORT_PATH="$path"
        break
    fi
done

if [ -z "$ORT_PATH" ]; then
    ORT_PATH="/usr/lib64/libonnxruntime.so.1"
    echo -e "${YELLOW}⚠️ libonnxruntime.so not detected automatically. Defaulting to: $ORT_PATH${NC}"
else
    echo -e "    ✓ Found ONNX Runtime at: ${GREEN}$ORT_PATH${NC}"
fi

# 4. Hardware Microphone Detection & Selection for AEC
echo -e "${YELLOW}==> [4/6] Detecting hardware microphone for Echo Cancellation...${NC}"
if [ -z "$TARGET_MIC" ]; then
    mic_names=()
    mic_descs=()
    while IFS=$'\t' read -r name desc; do
        if [ -n "$name" ]; then
            mic_names+=("$name")
            mic_descs+=("${desc:-$name}")
        fi
    done < <(pactl list sources 2>/dev/null | awk '
/^[ \t]*Name: / { name = $2 }
/^[ \t]*Description: / {
    sub(/^[ \t]*Description: /, "")
    desc = $0
    if (name !~ /\.monitor$/ && name !~ /^(effect_output|echo_cancel)/) {
        printf "%s\t%s\n", name, desc
    }
}')

    # Check for existing target in current 40-echo-cancel.conf
    existing_target=""
    if [ -f "$PW_CONFIG_DIR/40-echo-cancel.conf" ]; then
        existing_target=$(grep -E 'target\.object\s*=' "$PW_CONFIG_DIR/40-echo-cancel.conf" | head -n 1 | sed -E 's/.*target\.object\s*=\s*"([^"]+)".*/\1/')
    fi

    default_idx=0
    matched_existing=false
    if [ -n "$existing_target" ]; then
        for i in "${!mic_names[@]}"; do
            if [ "${mic_names[$i]}" = "$existing_target" ]; then
                default_idx=$i
                matched_existing=true
                break
            fi
        done
    fi

    if [ "$matched_existing" != "true" ]; then
        curr_default=$(pactl get-default-source 2>/dev/null || true)
        if [ -n "$curr_default" ] && ! echo "$curr_default" | grep -qE '^(effect_output|echo_cancel)' && ! echo "$curr_default" | grep -q '\.monitor$'; then
            for i in "${!mic_names[@]}"; do
                if [ "${mic_names[$i]}" = "$curr_default" ]; then
                    default_idx=$i
                    break
                fi
            done
        fi
    fi

    if [ ${#mic_names[@]} -eq 0 ]; then
        echo -e "${YELLOW}⚠️ No physical microphone detected automatically.${NC}"
        TARGET_MIC=""
    elif [ ${#mic_names[@]} -eq 1 ]; then
        TARGET_MIC="${mic_names[0]}"
        echo -e "    ✓ Auto-selected microphone: ${GREEN}${mic_descs[0]}${NC}"
        echo -e "      Node: $TARGET_MIC"
    else
        echo -e "${BLUE}Detected hardware microphones:${NC}"
        for i in "${!mic_names[@]}"; do
            num=$((i+1))
            marker=""
            if [ $i -eq $default_idx ]; then
                marker=" ${GREEN}(Default / Recommended)${NC}"
            fi
            echo -e "  $num) ${mic_descs[$i]}$marker"
            echo "     Node: ${mic_names[$i]}"
        done

        if [ -t 0 ]; then
            echo ""
            read -r -p "Select microphone [1-${#mic_names[@]}] (Press Enter for default [$(($default_idx+1))]): " choice
            if [[ "$choice" =~ ^[0-9]+$ ]] && [ "$choice" -ge 1 ] && [ "$choice" -le "${#mic_names[@]}" ]; then
                selected_idx=$((choice-1))
            else
                selected_idx=$default_idx
            fi
            TARGET_MIC="${mic_names[$selected_idx]}"
        else
            TARGET_MIC="${mic_names[$default_idx]}"
        fi
        echo -e "    ✓ Using microphone: ${GREEN}$TARGET_MIC${NC}"
    fi
else
    echo -e "    ✓ Using specified microphone: ${GREEN}$TARGET_MIC${NC}"
fi

# 5. Generate PipeWire Filter-Chain Configs
echo -e "${YELLOW}==> [5/6] Deploying PipeWire filter-chain configurations...${NC}"
mkdir -p "$PW_CONFIG_DIR"

# Backup existing 40-echo-cancel.conf if present
if [ -f "$PW_CONFIG_DIR/40-echo-cancel.conf" ]; then
    cp "$PW_CONFIG_DIR/40-echo-cancel.conf" "$PW_CONFIG_DIR/40-echo-cancel.conf.bak"
fi

# 40-echo-cancel.conf
if [ -n "$TARGET_MIC" ]; then
    sed "s|@TARGET_SOURCE@|$TARGET_MIC|g" "$REPO_DIR/configs/40-echo-cancel.conf.template" > "$PW_CONFIG_DIR/40-echo-cancel.conf"
else
    sed '/target\.object/d' "$REPO_DIR/configs/40-echo-cancel.conf.template" > "$PW_CONFIG_DIR/40-echo-cancel.conf"
fi

# 50-gtcrn-mic.conf
sed "s|@LADSPA_DIR@|$LADSPA_TARGET_DIR|g" "$REPO_DIR/configs/50-gtcrn-mic.conf.template" > "$PW_CONFIG_DIR/50-gtcrn-mic.conf"

# 60-krisp-mic.conf
sed "s|@LADSPA_DIR@|$LADSPA_TARGET_DIR|g" "$REPO_DIR/configs/60-krisp-mic.conf.template" > "$PW_CONFIG_DIR/60-krisp-mic.conf"

echo "    ✓ Generated configs in: $PW_CONFIG_DIR"

# 6. Install & Enable User Systemd Service
echo -e "${YELLOW}==> [6/6] Configuring systemd user service...${NC}"
mkdir -p "$SYSTEMD_USER_DIR"

sed -e "s|@ORT_DYLIB_PATH@|$ORT_PATH|g" \
    -e "s|@LADSPA_DIR@|$LADSPA_TARGET_DIR|g" \
    -e "s|@HOME@|$HOME|g" \
    "$REPO_DIR/systemd/pipewire-virtual-mic.service.template" > "$SYSTEMD_USER_DIR/pipewire-virtual-mic.service"

# Reload and restart service
systemctl --user daemon-reload
systemctl --user enable pipewire-virtual-mic.service
systemctl --user restart pipewire-virtual-mic.service

# Setup CLI helper in ~/.local/bin
mkdir -p "$BIN_DIR"
ln -sf "$REPO_DIR/switch-profile.sh" "$BIN_DIR/switch-virtual-mic"

sleep 2

# Check status
if systemctl --user is-active --quiet pipewire-virtual-mic.service; then
    echo -e "${GREEN}✓ pipewire-virtual-mic.service is active and running!${NC}"
else
    echo -e "${RED}⚠️ pipewire-virtual-mic.service failed to start. Run 'systemctl --user status pipewire-virtual-mic.service' for logs.${NC}"
fi

# Set default source
echo -e "${YELLOW}==> Setting Krisp AI Microphone as default...${NC}"
pactl set-default-source effect_output.krisp 2>/dev/null || wpctl set-default $(wpctl status | grep "effect_output.krisp" | head -n 1 | awk '{print $1}' | tr -d '.*│') 2>/dev/null || true

echo ""
echo -e "${GREEN}======================================================${NC}"
echo -e "${GREEN}   Installation Completed Successfully!               ${NC}"
echo -e "${GREEN}======================================================${NC}"
echo "To switch microphone profiles:"
echo "  switch-virtual-mic krisp       # Krisp AI Warm Studio Mic"
echo "  switch-virtual-mic gtcrn       # Warm Broadcast Mic (GTCRN)"
echo "  switch-virtual-mic aec         # AEC Cleaned Mic"
echo "  switch-virtual-mic list-mics   # List Hardware Microphones"
echo "  switch-virtual-mic set-mic     # Change AEC Hardware Mic"
echo "  switch-virtual-mic status      # Check Current Status"
echo ""
