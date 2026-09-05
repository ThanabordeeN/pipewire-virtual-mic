#!/usr/bin/env bash
set -e

# Colors
RED='\033[0;31m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
BLUE='\033[0;34m'
CYAN='\033[0;36m'
NC='\033[0m'

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
OUTPUT_DIR="$SCRIPT_DIR/samples"
DURATION=""
INPUT_FILE=""
GENERATE_MP3=true
TARGET_SINK=""

show_help() {
    echo "Usage: $0 [options] [duration_in_seconds]"
    echo ""
    echo "Record audio once and capture all profiles simultaneously:"
    echo "  1. Raw Hardware Microphone (Before)"
    echo "  2. WebRTC AEC Cleaned Mic"
    echo "  3. Krisp AI Warm Studio Mic (DeepFilterNet)"
    echo "  4. Warm Broadcast Mic (GTCRN)"
    echo "  5. Combined Comparison Track (Raw -> Krisp -> GTCRN with chimes)"
    echo ""
    echo "Options:"
    echo "  -d, --duration <sec>   Recording duration in seconds (default: manual Enter start/stop)"
    echo "  -o, --output-dir <dir> Output directory (default: ./samples)"
    echo "  -f, --file <file.wav>  Re-process an existing WAV file through the filter chain"
    echo "  -s, --sink <node>      Playback audio sink for previewing"
    echo "  --no-mp3               Skip generating compressed MP3 copies"
    echo "  -h, --help             Show this help message"
    echo ""
    echo "Examples:"
    echo "  $0 5                   # Record for 5 seconds with live VU meter"
    echo "  $0 -d 10               # Record for 10 seconds"
    echo "  $0                     # Press Enter to start, press Enter to stop"
}

# Parse options
while [[ $# -gt 0 ]]; do
    case "$1" in
        -d|--duration)
            DURATION="$2"
            shift 2
            ;;
        -o|--output-dir)
            OUTPUT_DIR="$2"
            shift 2
            ;;
        -f|--file)
            INPUT_FILE="$2"
            shift 2
            ;;
        -s|--sink)
            TARGET_SINK="$2"
            shift 2
            ;;
        --no-mp3)
            GENERATE_MP3=false
            shift
            ;;
        -h|--help)
            show_help
            exit 0
            ;;
        *)
            if [[ "$1" =~ ^[0-9]+$ ]]; then
                DURATION="$1"
                shift
            else
                echo -e "${RED}Unknown option: $1${NC}"
                show_help
                exit 1
            fi
            ;;
    esac
done

# Verify pipewire-virtual-mic service is running
if ! systemctl --user is-active --quiet pipewire-virtual-mic.service; then
    echo -e "${YELLOW}==> pipewire-virtual-mic.service is not active. Starting...${NC}"
    systemctl --user start pipewire-virtual-mic.service
    sleep 2
fi

# Detect hardware microphone
CONF="$HOME/.config/pipewire/filter-chain.conf.d/40-echo-cancel.conf"
HW_MIC=""
if [ -f "$CONF" ]; then
    HW_MIC=$(grep -E 'target\.object\s*=' "$CONF" | head -n 1 | sed -E 's/.*target\.object\s*=\s*"([^"]+)".*/\1/')
fi
if [ -z "$HW_MIC" ]; then
    HW_MIC=$(pactl list sources short 2>/dev/null | awk '{print $2}' | grep -v '\.monitor$' | grep -vE '^(effect_output|echo_cancel)' | head -n 1)
fi

KRISP_NODE="effect_output.krisp"
GTCRN_NODE="effect_output.gtcrn"
AEC_NODE="echo_cancel_source"

# Verify nodes exist in PipeWire
for node in "$HW_MIC" "$KRISP_NODE" "$GTCRN_NODE"; do
    if ! wpctl status 2>/dev/null | grep -q "$node" && ! pactl list sources short 2>/dev/null | grep -q "$node"; then
        echo -e "${RED}Error: Audio node '$node' not found in PipeWire.${NC}"
        echo "Please ensure pipewire-virtual-mic service is running properly."
        exit 1
    fi
done

# Detect default playback sink
if [ -z "$TARGET_SINK" ]; then
    TARGET_SINK=$(pactl get-default-sink 2>/dev/null || true)
fi

mkdir -p "$OUTPUT_DIR"

RAW_OUT="$OUTPUT_DIR/sample_raw.wav"
AEC_OUT="$OUTPUT_DIR/sample_aec.wav"
KRISP_OUT="$OUTPUT_DIR/sample_krisp.wav"
GTCRN_OUT="$OUTPUT_DIR/sample_gtcrn.wav"
COMBINED_OUT="$OUTPUT_DIR/sample_comparison.wav"

PID_RAW=""
PID_AEC=""
PID_KRISP=""
PID_GTCRN=""
PID_METER=""
PID_PLAY=""

cleanup() {
    kill $PID_RAW $PID_AEC $PID_KRISP $PID_GTCRN $PID_METER $PID_PLAY 2>/dev/null || true
}
trap cleanup EXIT INT TERM

start_recording() {
    pw-record --target "$HW_MIC" --channels 1 --rate 48000 "$RAW_OUT" 2>/dev/null &
    PID_RAW=$!
    pw-record --target "$AEC_NODE" --channels 1 --rate 48000 "$AEC_OUT" 2>/dev/null &
    PID_AEC=$!
    pw-record --target "$KRISP_NODE" --channels 1 --rate 48000 "$KRISP_OUT" 2>/dev/null &
    PID_KRISP=$!
    pw-record --target "$GTCRN_NODE" --channels 1 --rate 48000 "$GTCRN_OUT" 2>/dev/null &
    PID_GTCRN=$!
}

stop_recording() {
    kill $PID_METER 2>/dev/null || true
    echo -e "\n${YELLOW}==> Finishing recording and saving audio streams...${NC}"
    kill $PID_RAW $PID_AEC $PID_KRISP $PID_GTCRN 2>/dev/null || true
    wait $PID_RAW $PID_AEC $PID_KRISP $PID_GTCRN 2>/dev/null || true
}

echo -e "${BLUE}======================================================${NC}"
echo -e "${BLUE}   PipeWire Virtual Mic - Multi-Track Recorder        ${NC}"
echo -e "${BLUE}======================================================${NC}"
echo -e "Hardware Mic (Raw): ${GREEN}$HW_MIC${NC}"
echo -e "Krisp AI Node:      ${GREEN}$KRISP_NODE${NC}"
echo -e "GTCRN AI Node:      ${GREEN}$GTCRN_NODE${NC}"
echo -e "AEC Cleaned Node:   ${GREEN}$AEC_NODE${NC}"
echo -e "Output Directory:   ${CYAN}$OUTPUT_DIR${NC}"
echo -e "${BLUE}======================================================${NC}"
echo ""

if [ -n "$INPUT_FILE" ]; then
    if [ ! -f "$INPUT_FILE" ]; then
        echo -e "${RED}Error: Input file '$INPUT_FILE' not found.${NC}"
        exit 1
    fi
    echo -e "${YELLOW}==> Replaying audio file into filter chain: $INPUT_FILE${NC}"
    start_recording
    sleep 0.2
    pw-play --target echo_cancel_capture "$INPUT_FILE" 2>/dev/null || pw-play "$INPUT_FILE" 2>/dev/null
    sleep 0.5
    stop_recording
elif [ -n "$DURATION" ]; then
    echo -e "${YELLOW}Get ready to speak into the microphone...${NC}"
    for i in 3 2 1; do
        echo -n "$i... "
        sleep 1
    done
    echo ""
    start_recording

    # Live VU meter in terminal
    python3 -c '
import sys, math, struct, time, subprocess

target = sys.argv[1]
duration = float(sys.argv[2])
start_time = time.time()
proc = subprocess.Popen(
    ["pw-record", "--target", target, "--format", "s16", "--rate", "48000", "--channels", "1", "-"],
    stdout=subprocess.PIPE, stderr=subprocess.DEVNULL
)

while True:
    data = proc.stdout.read(4800 * 2) # 0.1s
    if not data: break
    count = len(data) // 2
    samples = struct.unpack(f"{count}h", data)
    rms = math.sqrt(sum(s**2 for s in samples) / count) if count > 0 else 0
    db = 20 * math.log10(rms / 32768) if rms > 0 else -100
    bars = int(max(0, min(25, (db + 60) / 2.4)))
    bar_str = "█" * bars + "░" * (25 - bars)
    elapsed = time.time() - start_time
    print(f"\r\033[1;32m● RECORDING\033[0m [{bar_str}] \033[1;36m{db:5.1f} dB\033[0m ({elapsed:4.1f}s / {duration:4.1f}s)", end="", flush=True)
    if elapsed >= duration:
        break

proc.terminate()
print()
' "$HW_MIC" "$DURATION"

    stop_recording
else
    echo -e "${YELLOW}Ready to record live from your microphone.${NC}"
    echo "Tip: Make some background noise (e.g. typing, fan) while speaking to test AI suppression!"
    echo ""
    read -r -p "Press [ENTER] to START recording: " _
    start_recording

    # Run live VU meter in background while waiting for Enter to stop
    python3 -c '
import sys, math, struct, time, subprocess

target = sys.argv[1]
start_time = time.time()
proc = subprocess.Popen(
    ["pw-record", "--target", target, "--format", "s16", "--rate", "48000", "--channels", "1", "-"],
    stdout=subprocess.PIPE, stderr=subprocess.DEVNULL
)

while True:
    data = proc.stdout.read(4800 * 2)
    if not data: break
    count = len(data) // 2
    samples = struct.unpack(f"{count}h", data)
    rms = math.sqrt(sum(s**2 for s in samples) / count) if count > 0 else 0
    db = 20 * math.log10(rms / 32768) if rms > 0 else -100
    bars = int(max(0, min(25, (db + 60) / 2.4)))
    bar_str = "█" * bars + "░" * (25 - bars)
    elapsed = time.time() - start_time
    print(f"\r\033[1;32m● RECORDING\033[0m [{bar_str}] \033[1;36m{db:5.1f} dB\033[0m ({elapsed:4.1f}s) [Press Enter to STOP]", end="", flush=True)

proc.terminate()
' "$HW_MIC" &
    PID_METER=$!

    read -r _
    stop_recording
fi

# Verify recordings
for f in "$RAW_OUT" "$KRISP_OUT" "$GTCRN_OUT"; do
    if [ ! -s "$f" ]; then
        echo -e "${RED}Error: Failed to record $f (file is empty).${NC}"
        exit 1
    fi
done

echo ""
echo -e "${GREEN}✓ All 3 tracks recorded simultaneously!${NC}"
echo ""

# Post-processing: Concatenate comparison track with chimes
if command -v ffmpeg >/dev/null 2>&1; then
    echo -e "${YELLOW}==> Generating concatenated comparison track...${NC}"
    CHIME_WAV="/tmp/pvm_chime_$$.wav"
    ffmpeg -y -f lavfi -i "sine=frequency=880:duration=0.25" -af "afade=t=in:ss=0:d=0.04,afade=t=out:st=0.21:d=0.04" "$CHIME_WAV" 2>/dev/null || true

    if [ -f "$CHIME_WAV" ]; then
        ffmpeg -y \
            -i "$RAW_OUT" \
            -i "$CHIME_WAV" \
            -i "$KRISP_OUT" \
            -i "$CHIME_WAV" \
            -i "$GTCRN_OUT" \
            -filter_complex "[0:0][1:0][2:0][3:0][4:0]concat=n=5:v=0:a=1[out]" \
            -map "[out]" "$COMBINED_OUT" 2>/dev/null || true
        rm -f "$CHIME_WAV"
    else
        ffmpeg -y \
            -i "$RAW_OUT" \
            -i "$KRISP_OUT" \
            -i "$GTCRN_OUT" \
            -filter_complex "[0:0][1:0][2:0]concat=n=3:v=0:a=1[out]" \
            -map "[out]" "$COMBINED_OUT" 2>/dev/null || true
    fi

    if [ "$GENERATE_MP3" = "true" ]; then
        echo -e "${YELLOW}==> Generating MP3 versions for easy sharing...${NC}"
        for wav in "$RAW_OUT" "$KRISP_OUT" "$GTCRN_OUT" "$AEC_OUT" "$COMBINED_OUT"; do
            if [ -f "$wav" ]; then
                mp3="${wav%.wav}.mp3"
                ffmpeg -y -i "$wav" -q:a 2 "$mp3" 2>/dev/null || true
            fi
        done
    fi
fi

# Print summary
echo ""
echo -e "${BLUE}======================================================${NC}"
echo -e "${GREEN}   Recorded Sample Files Summary                      ${NC}"
echo -e "${BLUE}======================================================${NC}"
for wav in "$RAW_OUT" "$KRISP_OUT" "$GTCRN_OUT" "$AEC_OUT" "$COMBINED_OUT"; do
    if [ -f "$wav" ]; then
        basename="$(basename "$wav")"
        size="$(du -h "$wav" | awk '{print $1}')"
        dur=""
        peak=""
        if command -v ffmpeg >/dev/null 2>&1; then
            dur="$(ffmpeg -i "$wav" 2>&1 | grep "Duration" | awk '{print $2}' | tr -d ',')"
            peak="$(ffmpeg -i "$wav" -af "volumedetect" -vn -sn -dn -f null /dev/null 2>&1 | grep "max_volume" | awk '{print $5, $6}' || true)"
        fi
        echo -e "  • ${CYAN}$basename${NC} ($size, ${dur:-N/A}, Peak: ${peak:-N/A})"
        if [ -f "${wav%.wav}.mp3" ]; then
            mp3_size="$(du -h "${wav%.wav}.mp3" | awk '{print $1}')"
            echo -e "    └─ ${basename%.wav}.mp3 ($mp3_size)"
        fi
    fi
done
echo -e "${BLUE}======================================================${NC}"
echo ""

# Interactive player if run in terminal
if [ -t 0 ] && command -v pw-play >/dev/null 2>&1; then
    play_audio() {
        local file="$1"
        local label="$2"
        echo -e "${GREEN}Playing $label through [${TARGET_SINK:-Default}]...${NC}"
        if [ -n "$TARGET_SINK" ]; then
            pw-play --target "$TARGET_SINK" "$file" || true
        else
            pw-play "$file" || true
        fi
    }

    while true; do
        sink_desc=""
        if [ -n "$TARGET_SINK" ]; then
            sink_desc="$(pactl list sinks 2>/dev/null | awk -v target="$TARGET_SINK" '/Name: /{name=$2} /Description: /{if(name==target){sub(/^[ \t]*Description: /,""); print; exit}}')"
        fi
        echo -e "${YELLOW}Audio Playback Menu:${NC}"
        echo -e "  Playback Output: ${CYAN}${sink_desc:-$TARGET_SINK}${NC}"
        echo "  [1] Play Raw Hardware Mic (Before)"
        echo "  [2] Play Krisp AI Studio Mic (DeepFilterNet)"
        echo "  [3] Play Warm Broadcast Mic (GTCRN)"
        echo "  [4] Play AEC Cleaned Mic"
        echo "  [5] Play Full Comparison Sequence (Raw -> Krisp -> GTCRN)"
        echo "  [s] Switch Playback Output Device"
        echo "  [q] Quit"
        echo ""
        read -r -p "Select option [1-5, s, q]: " choice
        case "$choice" in
            1)
                play_audio "$RAW_OUT" "Raw Hardware Mic"
                ;;
            2)
                play_audio "$KRISP_OUT" "Krisp AI"
                ;;
            3)
                play_audio "$GTCRN_OUT" "GTCRN AI"
                ;;
            4)
                play_audio "$AEC_OUT" "AEC Cleaned Mic"
                ;;
            5)
                if [ -f "$COMBINED_OUT" ]; then
                    play_audio "$COMBINED_OUT" "Full Comparison Track"
                else
                    echo "Comparison file not available."
                fi
                ;;
            s|S)
                echo ""
                echo "Available Output Sinks:"
                sinks=()
                sdescs=()
                while IFS=$'\t' read -r sname sdesc; do
                    if [ -n "$sname" ]; then
                        sinks+=("$sname")
                        sdescs+=("${sdesc:-$sname}")
                    fi
                done < <(pactl list sinks 2>/dev/null | awk '
/^[ \t]*Name: / { name = $2 }
/^[ \t]*Description: / {
    sub(/^[ \t]*Description: /, "")
    desc = $0
    printf "%s\t%s\n", name, desc
}')
                for i in "${!sinks[@]}"; do
                    marker=""
                    if [ "${sinks[$i]}" = "$TARGET_SINK" ]; then
                        marker=" ${GREEN}(Active)${NC}"
                    fi
                    echo -e "  $((i+1))) ${sdescs[$i]}$marker"
                done
                read -r -p "Select output [1-${#sinks[@]}]: " s_choice
                if [[ "$s_choice" =~ ^[0-9]+$ ]] && [ "$s_choice" -ge 1 ] && [ "$s_choice" -le "${#sinks[@]}" ]; then
                    TARGET_SINK="${sinks[$((s_choice-1))]}"
                    echo -e "Output changed to: ${GREEN}$TARGET_SINK${NC}"
                fi
                ;;
            q|Q|"")
                break
                ;;
            *)
                echo "Invalid option."
                ;;
        esac
        echo ""
    done
fi
