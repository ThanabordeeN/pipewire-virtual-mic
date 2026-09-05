#!/usr/bin/env bash
set -e

RED='\033[0;31m'
YELLOW='\033[1;33m'
GREEN='\033[0;32m'
NC='\033[0m'

PW_CONFIG_DIR="$HOME/.config/pipewire/filter-chain.conf.d"
SYSTEMD_USER_DIR="$HOME/.config/systemd/user"
BIN_DIR="$HOME/.local/bin"

echo -e "${YELLOW}==> Stopping and disabling virtual mic service...${NC}"
systemctl --user stop pipewire-virtual-mic.service 2>/dev/null || true
systemctl --user disable pipewire-virtual-mic.service 2>/dev/null || true
systemctl --user stop pipewire-gtcrn.service 2>/dev/null || true
systemctl --user disable pipewire-gtcrn.service 2>/dev/null || true

echo -e "${YELLOW}==> Removing service files and configs...${NC}"
rm -f "$SYSTEMD_USER_DIR/pipewire-virtual-mic.service"
rm -f "$SYSTEMD_USER_DIR/pipewire-gtcrn.service"
systemctl --user daemon-reload

rm -f "$PW_CONFIG_DIR/40-echo-cancel.conf"
rm -f "$PW_CONFIG_DIR/40-echo-cancel.conf.bak"
rm -f "$PW_CONFIG_DIR/50-gtcrn-mic.conf"
rm -f "$PW_CONFIG_DIR/60-krisp-mic.conf"
rm -f "$BIN_DIR/switch-virtual-mic"

echo -e "${GREEN}✓ Virtual Microphone uninstalled successfully.${NC}"
