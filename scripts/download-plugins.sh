#!/usr/bin/env bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LADSPA_DIR="${1:-$HOME/.ladspa}"
mkdir -p "$LADSPA_DIR"

echo "==> Checking and preparing LADSPA plugins in $LADSPA_DIR..."

# Check if plugins already exist locally in repo plugins/ folder
if [ -d "$SCRIPT_DIR/plugins" ]; then
    echo "==> Copying bundled plugins from repository..."
    cp -u "$SCRIPT_DIR/plugins"/*.so "$LADSPA_DIR/" 2>/dev/null || true
fi

# DeepFilterNet LADSPA Plugin
if [ ! -f "$LADSPA_DIR/libdeep_filter_ladspa.so" ]; then
    echo "==> Downloading libdeep_filter_ladspa.so from DeepFilterNet release..."
    DF_URL="https://github.com/Rikorose/DeepFilterNet/releases/download/v0.5.6/libdeep_filter_ladspa-x86_64-unknown-linux-gnu.so"
    if curl -fSL -o "$LADSPA_DIR/libdeep_filter_ladspa.so" "$DF_URL" 2>/dev/null; then
        chmod +x "$LADSPA_DIR/libdeep_filter_ladspa.so"
        echo "    ✓ Downloaded libdeep_filter_ladspa.so"
    else
        echo "    ⚠️ Could not auto-download DeepFilterNet from GitHub. If you already have it, please place it in $LADSPA_DIR"
    fi
fi

# RNNoise LADSPA Plugin
if [ ! -f "$LADSPA_DIR/librnnoise_ladspa.so" ]; then
    echo "==> Downloading librnnoise_ladspa.so..."
    RN_URL="https://github.com/werman/noise-suppression-for-voice/releases/download/v1.03/linux-rnnoise-ladspa.zip"
    TMP_ZIP=$(mktemp /tmp/rnnoise_XXXXXX.zip)
    if curl -fSL -o "$TMP_ZIP" "$RN_URL" 2>/dev/null; then
        unzip -q -o "$TMP_ZIP" -d /tmp/rnnoise_ext 2>/dev/null || true
        find /tmp/rnnoise_ext -name "librnnoise_ladspa.so" -exec cp {} "$LADSPA_DIR/" \;
        rm -rf "$TMP_ZIP" /tmp/rnnoise_ext
        echo "    ✓ Downloaded librnnoise_ladspa.so"
    fi
fi

echo "==> Plugin setup step completed."
