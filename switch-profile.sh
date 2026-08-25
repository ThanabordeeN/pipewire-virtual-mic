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
        wpctl set-default $(wpctl status | grep "effect_output.krisp" | head -n 1 | awk '{print $1}' | tr -d '.*│') 2>/dev/null || pactl set-default-source effect_output.krisp
        echo "✓ Active Default Source is now: Krisp AI Warm Studio Mic (effect_output.krisp)"
        ;;
    gtcrn)
        echo "==> Switching default microphone to GTCRN..."
        wpctl set-default $(wpctl status | grep "effect_output.gtcrn" | head -n 1 | awk '{print $1}' | tr -d '.*│') 2>/dev/null || pactl set-default-source effect_output.gtcrn
        echo "✓ Active Default Source is now: Warm Broadcast Mic (effect_output.gtcrn)"
        ;;
    aec)
        echo "==> Switching default microphone to AEC Cleaned Mic..."
        wpctl set-default $(wpctl status | grep "echo_cancel_source" | head -n 1 | awk '{print $1}' | tr -d '.*│') 2>/dev/null || pactl set-default-source echo_cancel_source
        echo "✓ Active Default Source is now: AEC Cleaned Mic (echo_cancel_source)"
        ;;
    status)
        echo "=========================================="
        echo "   PipeWire Virtual Mic - Status"
        echo "=========================================="
        echo "Default Source:"
        pactl get-default-source 2>/dev/null || wpctl inspect @DEFAULT_AUDIO_SOURCE@ | grep "node.name" || echo "Unknown"
        echo ""
        echo "Systemd Service Status:"
        systemctl --user is-active pipewire-virtual-mic.service 2>/dev/null || systemctl --user is-active pipewire-gtcrn.service 2>/dev/null || echo "Not running"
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
