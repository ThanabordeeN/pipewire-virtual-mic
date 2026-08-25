#!/usr/bin/env bash
set -e

show_help() {
    echo "Usage: $0 [option]"
    echo ""
    echo "Options:"
    echo "  krisp   - Set Krisp AI Warm Studio Microphone (DeepFilterNet) as default"
    echo "  gtcrn   - Set Warm Broadcast Microphone (GTCRN) as default"
    echo "  aec     - Set AEC Cleaned Microphone (Echo-Free) as default"
    echo "  status  - Show current default audio source and active filter chains"
    echo "  help    - Show this help message"
}

PROFILE="${1:-status}"

case "$PROFILE" in
    krisp)
        echo "==> Switching default microphone to Krisp AI..."
        pactl set-default-source effect_output.krisp 2>/dev/null || true
        echo "✓ Active Default Source is now: Krisp AI Warm Studio Mic (effect_output.krisp)"
        ;;
    gtcrn)
        echo "==> Switching default microphone to GTCRN..."
        pactl set-default-source effect_output.gtcrn 2>/dev/null || true
        echo "✓ Active Default Source is now: Warm Broadcast Mic (effect_output.gtcrn)"
        ;;
    aec)
        echo "==> Switching default microphone to AEC Cleaned Mic..."
        pactl set-default-source echo_cancel_source 2>/dev/null || true
        echo "✓ Active Default Source is now: AEC Cleaned Mic (echo_cancel_source)"
        ;;
    status)
        echo "=========================================="
        echo "   PipeWire Virtual Mic - Status"
        echo "=========================================="
        echo "Default Source:"
        pactl get-default-source 2>/dev/null || echo "Unknown"
        echo ""
        echo "Systemd Service Status:"
        systemctl --user is-active pipewire-virtual-mic.service 2>/dev/null || echo "Not running"
        echo ""
        echo "Available Filtered Sources:"
        wpctl status | grep -E "effect_output|echo_cancel_source" || pactl list sources short | grep -E "effect_output|echo_cancel"
        echo "=========================================="
        ;;
    help|--help|-h)
        show_help
        ;;
    *)
        echo "Unknown option: $PROFILE"
        show_help
        exit 1
        ;;
esac
