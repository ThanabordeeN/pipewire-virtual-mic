# PipeWire AI Virtual Microphone

A studio-grade virtual microphone setup for Linux (PipeWire) combining **Acoustic Echo Cancellation (WebRTC AEC)**, **AI Noise Suppression (DeepFilterNet / GTCRN)**, and a **Studio DSP Chain (Warm & Velvet EQ + SC4 Compressor + TAP Limiter)** to deliver crystal-clear, warm, professional voice audio without background noise or room echo.

---

## Features

* **Speaker Echo Cancellation (WebRTC AEC):** Prevents speaker output from leaking back into the microphone during calls or meetings. Uses `monitor.mode` to reference active speaker playback directly without creating an unnecessary virtual speaker device in playback settings.
* **Automatic Hardware Microphone Pinning:** Automatically detects and binds your physical microphone to the AEC capture input, preventing circular audio routing or cascading noise suppression loops.
* **AI Noise Suppression:** Choose between DeepFilterNet (48kHz full-band) or GTCRN ONNX neural models.
* **Warm & Velvet DSP Chain:**
  * Highpass Filter to cut sub-bass rumble and wind noise
  * Low Shelf + Velvet Body Peaking Boost for a deep, warm podcast vocal tone
  * Anti-Mud Peaking Cut to reduce boxy midrange frequencies
  * SC4 Vocal Compressor / Auto-Leveler for consistent speaking volume
  * TAP Peak Limiter (-1.5 dB) to prevent clipping and digital distortion
* **Automated Setup:** Easily installed and managed with user-level Systemd services that automatically start on boot.

---

## Quick Installation

### Method 1: Clone and Run the Installer

```bash
git clone https://github.com/ThanabordeeN/pipewire-virtual-mic.git
cd pipewire-virtual-mic
chmod +x install.sh switch-profile.sh uninstall.sh
./install.sh
```

> **Installation Options:**
> * `./install.sh --mic <node_name>` : Explicitly specify the hardware microphone node to capture
> * `./install.sh --no-deps` : Skip package manager dependency installation

### Method 2: One-line Installation

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/ThanabordeeN/pipewire-virtual-mic/main/install.sh)"
```

---

## Profile Switching and Microphone Management

Use the `switch-profile.sh` script (or the `switch-virtual-mic` command created in `~/.local/bin`) to manage microphones:

```bash
# 1. Switch to Krisp AI Warm Studio Mic (DeepFilterNet - Default)
switch-virtual-mic krisp

# 2. Switch to Warm Broadcast Mic (GTCRN ONNX)
switch-virtual-mic gtcrn

# 3. Switch to AEC Cleaned Mic (Echo Cancellation only, no AI noise suppression)
switch-virtual-mic aec

# 4. Show current default source, AEC hardware mic, and active filter chains
switch-virtual-mic status

# 5. List all detected physical microphones on your system
switch-virtual-mic list-mics

# 6. Change the hardware microphone captured by AEC
switch-virtual-mic set-mic <node_name>
```

---

## Repository Structure

```text
pipewire-virtual-mic/
├── assets/
│   └── audio-pipeline-flow.jpg         # Audio processing pipeline diagram
├── install.sh                          # Automated installation script
├── uninstall.sh                        # Uninstallation script
├── switch-profile.sh                   # Profile switcher and mic manager CLI
├── configs/
│   ├── 40-echo-cancel.conf.template    # PipeWire WebRTC AEC configuration template
│   ├── 50-gtcrn-mic.conf.template      # GTCRN + Broadcast DSP configuration template
│   └── 60-krisp-mic.conf.template      # DeepFilterNet + Warm Studio DSP configuration template
├── systemd/
│   └── pipewire-virtual-mic.service.template  # Systemd user service unit template
├── scripts/
│   ├── download-plugins.sh             # LADSPA plugin downloader
│   └── record-sample.sh                # Multi-track before/after sample recorder
├── samples/                            # Audio comparison samples
└── README.md
```

---

## Recording Audio Samples for Comparison

You can record a single vocal take and capture all processed tracks concurrently for before/after comparison:

```bash
# Record for 5 seconds (captures Raw, AEC, Krisp, and GTCRN in parallel)
./scripts/record-sample.sh 5

# Or run interactively (Press Enter to start, press Enter to stop)
./scripts/record-sample.sh
```

The script saves time-aligned tracks to `samples/`:
* `sample_raw.wav` (.mp3) - Raw hardware microphone (Before)
* `sample_krisp.wav` (.mp3) - Krisp AI Studio Mic (DeepFilterNet 48kHz + Warm EQ)
* `sample_gtcrn.wav` (.mp3) - Warm Broadcast Mic (GTCRN ONNX + Velvet Voice EQ)
* `sample_aec.wav` (.mp3) - WebRTC AEC Cleaned Mic
* `sample_comparison.wav` (.mp3) - Sequential concatenation (Raw -> Krisp -> GTCRN with chime cues)

After recording, an interactive player allows you to listen to each track immediately.

---

## Audio Processing Flow

![PipeWire Virtual Mic Audio Processing Flow](assets/audio-pipeline-flow.jpg)

```text
[ Hardware Microphone (ALSA) ]
              │
              ▼
  [ 40-echo-cancel.conf ]  <─── [ Reference Audio from Speaker ]
  (WebRTC Echo Cancellation)
              │
              ├──────────────────────────────────┐
              ▼                                  ▼
    [ 60-krisp-mic.conf ]              [ 50-gtcrn-mic.conf ]
    (DeepFilterNet 48kHz)              (GTCRN ONNX Model)
              │                                  │
      Highpass Filter (55Hz)             Highpass Filter (50Hz)
              │                                  │
     Warm Bass Boost (130Hz)            Deep Bass Boost (120Hz)
              │                                  │
     Velvet Body EQ (220Hz)             Warm Velvet Body (200Hz)
              │                                  │
      Anti-Mud Cut (500Hz)               Mud Cut & Mid Softener
              │                                  │
      SC4 Vocal Compressor               SC4 Vocal Compressor
              │                                  │
        TAP Peak Limiter                   TAP Peak Limiter
              │                                  │
              ▼                                  ▼
   Virtual Mic: effect_output.krisp    Virtual Mic: effect_output.gtcrn
```

---

## Requirements

* **OS:** Linux (Fedora, Ubuntu, Debian, Arch Linux, openSUSE)
* **Audio Server:** PipeWire with `libpipewire-module-filter-chain` and `libpipewire-module-echo-cancel`
* **Session Manager:** WirePlumber
* **DSP / AI Libraries:**
  * LADSPA SDK & TAP/SWH Plugins
  * ONNX Runtime (`libonnxruntime.so`)
  * DeepFilterNet LADSPA (`libdeep_filter_ladspa.so`)

---

## Uninstallation

To remove all virtual microphone configurations and systemd services:

```bash
./uninstall.sh
```

---

## License

This project is licensed under the [MIT License](LICENSE).
