#!/usr/bin/env bash
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
LADSPA_DIR="${1:-$HOME/.ladspa}"
mkdir -p "$LADSPA_DIR"

RELEASE_URL="https://github.com/ThanabordeeN/pipewire-virtual-mic/releases/download/v1.0.0"

echo "==> Checking and preparing LADSPA plugins in $LADSPA_DIR..."

# Check if plugins already exist locally in repo plugins/ folder
if [ -d "$SCRIPT_DIR/plugins" ]; then
    echo "==> Copying bundled plugins from repository..."
    cp -u "$SCRIPT_DIR/plugins"/*.so "$LADSPA_DIR/" 2>/dev/null || true
fi

# 1. DeepFilterNet LADSPA Plugin
if [ ! -f "$LADSPA_DIR/libdeep_filter_ladspa.so" ]; then
    echo "==> Downloading libdeep_filter_ladspa.so..."
    if curl -fSL -o "$LADSPA_DIR/libdeep_filter_ladspa.so" "$RELEASE_URL/libdeep_filter_ladspa.so" 2>/dev/null; then
        chmod +x "$LADSPA_DIR/libdeep_filter_ladspa.so"
        echo "    ✓ Downloaded libdeep_filter_ladspa.so"
    else
        echo "    ⚠️ Could not download DeepFilterNet plugin."
    fi
fi

# 2. GTCRN LADSPA Plugin
if [ ! -f "$LADSPA_DIR/libgtcrn_ladspa.so" ]; then
    echo "==> Downloading libgtcrn_ladspa.so..."
    if curl -fSL -o "$LADSPA_DIR/libgtcrn_ladspa.so" "$RELEASE_URL/libgtcrn_ladspa.so" 2>/dev/null; then
        chmod +x "$LADSPA_DIR/libgtcrn_ladspa.so"
        echo "    ✓ Downloaded libgtcrn_ladspa.so"
    else
        echo "    ⚠️ Could not download GTCRN plugin."
    fi
fi

# 3. SC4 Mono Compressor Plugin
if [ ! -f "$LADSPA_DIR/sc4m_1916.so" ]; then
    echo "==> Downloading sc4m_1916.so..."
    if curl -fSL -o "$LADSPA_DIR/sc4m_1916.so" "$RELEASE_URL/sc4m_1916.so" 2>/dev/null; then
        chmod +x "$LADSPA_DIR/sc4m_1916.so"
        echo "    ✓ Downloaded sc4m_1916.so"
    else
        echo "    ⚠️ Could not download sc4m_1916.so plugin."
    fi
fi

# 4. TAP Limiter Plugin
if [ ! -f "$LADSPA_DIR/tap_limiter.so" ]; then
    echo "==> Downloading tap_limiter.so..."
    if curl -fSL -o "$LADSPA_DIR/tap_limiter.so" "$RELEASE_URL/tap_limiter.so" 2>/dev/null; then
        chmod +x "$LADSPA_DIR/tap_limiter.so"
        echo "    ✓ Downloaded tap_limiter.so"
    else
        echo "    ⚠️ Could not download tap_limiter.so plugin."
    fi
fi

echo "==> Plugin setup step completed."
