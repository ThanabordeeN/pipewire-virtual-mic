#!/usr/bin/env bash
set -e

show_help() {
    echo "Usage: $0 [option]"
    echo ""
    echo "Options:"
    echo "  krisp              - Set Krisp AI Warm Studio Microphone (DeepFilterNet) as default"
    echo "  gtcrn              - Set Warm Broadcast Microphone (GTCRN) as default"
    echo "  aec                - Set AEC Cleaned Microphone (Echo-Free) as default"
    echo "  status             - Show current default audio source and active filter chains"
    echo "  list-mics          - List available hardware microphones"
    echo "  set-mic <node>     - Change the hardware microphone captured by AEC"
    echo "  help               - Show this help message"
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
        echo "AEC Input Hardware Mic:"
        CONF="$HOME/.config/pipewire/filter-chain.conf.d/40-echo-cancel.conf"
        if [ -f "$CONF" ]; then
            grep -E 'target\.object\s*=' "$CONF" | head -n 1 | sed -E 's/.*target\.object\s*=\s*"([^"]+)".*/\1/' || echo "Default Source"
        else
            echo "Not configured"
        fi
        echo ""
        echo "Systemd Service Status:"
        systemctl --user is-active pipewire-virtual-mic.service 2>/dev/null || echo "Not running"
        echo ""
        echo "Available Filtered Sources:"
        wpctl status | grep -E "effect_output|echo_cancel_source" || pactl list sources short | grep -E "effect_output|echo_cancel"
        echo "=========================================="
        ;;
    list-mics)
        echo "=========================================="
        echo "   Available Hardware Microphones"
        echo "=========================================="
        pactl list sources 2>/dev/null | awk '
/^[ \t]*Name: / { name = $2 }
/^[ \t]*Description: / {
    sub(/^[ \t]*Description: /, "")
    desc = $0
    if (name !~ /\.monitor$/ && name !~ /^(effect_output|echo_cancel)/) {
        printf "- %s\n  Node: %s\n\n", desc, name
    }
}'
        echo "Use '$0 set-mic <Node>' to select a hardware microphone."
        ;;
    set-mic)
        TARGET="$2"
        if [ -z "$TARGET" ]; then
            echo "Error: Please specify the hardware microphone node name or keyword (e.g. webcam, fantech)."
            echo "Usage: $0 set-mic <node-name|keyword>"
            echo "Run '$0 list-mics' to see available microphones."
            exit 1
        fi

        # Match keyword or node name to actual physical microphone
        MATCHED_NODE=$(pactl list sources 2>/dev/null | awk -v kw="$TARGET" '
            BEGIN {
                kw_clean = tolower(kw)
                gsub(/[-_ ]/, "", kw_clean)
            }
            /^[ \t]*Name: / { name = $2 }
            /^[ \t]*Description: / {
                sub(/^[ \t]*Description: /, "")
                desc = $0
                if (name !~ /\.monitor$/ && name !~ /^(effect_output|echo_cancel)/) {
                    if (name == kw) {
                        print name
                        exit
                    }
                    full_clean = tolower(name " " desc)
                    gsub(/[-_ ]/, "", full_clean)
                    if (index(full_clean, kw_clean) > 0) {
                        print name
                        exit
                    }
                }
            }
        ')

        if [ -n "$MATCHED_NODE" ]; then
            TARGET="$MATCHED_NODE"
        fi

        CONF="$HOME/.config/pipewire/filter-chain.conf.d/40-echo-cancel.conf"
        if [ -f "$CONF" ]; then
            sed -i -E "s|(target\.object\s*=\s*\")[^\"]*(\")|\1$TARGET\2|" "$CONF"
            systemctl --user restart pipewire-virtual-mic.service
            echo "✓ AEC hardware mic updated to: $TARGET"
            echo "✓ pipewire-virtual-mic service restarted."
        else
            echo "Error: $CONF not found."
            exit 1
        fi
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
