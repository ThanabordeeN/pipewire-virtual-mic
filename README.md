# 🎙️ PipeWire AI Virtual Microphone

ชุดติดตั้ง Virtual Microphone คุณภาพระดับสตูดิโอบน Linux (PipeWire) ที่ผสานระบบ **Acoustic Echo Cancellation (WebRTC AEC)**, **AI Noise Suppression (DeepFilterNet / GTCRN)** และ **Studio DSP Chain (Warm & Velvet EQ + Compressor + Limiter)** เพื่อให้ได้เสียงพูดที่คมชัด อบอุ่น และไม่มีเสียงรบกวนหรือเสียงสะท้อน

---

## ✨ จุดเด่น (Features)

* **ตัดเสียงสะท้อนจากลำโพง (WebRTC AEC):** ป้องกันไม่ให้เสียงลำโพงวนกลับเข้าไมค์เวลาคุยสายหรือประชุม โดยใช้ `monitor.mode` จับ Reference จากเสียงลำโพงที่เปิดอยู่จริง ไม่สร้าง Virtual Speaker มารกรายการ Playback Devices
* **ปักหมุดฮาร์ดแวร์ไมโครโฟนอัตโนมัติ (Hardware Mic Pinning):** ระบบจะตรวจจับและปักหมุดไมค์ตัวจริงเข้าสู่ AEC โดยตรง ป้องกันปัญหาการจับ Default Source วนกลับจนเกิด Audio Loop ซ้อนกันหลายชั้น
* **AI Noise Suppression:** เลือกใช้โมเดล DeepFilterNet (48kHz) หรือ GTCRN ONNX
* **Warm & Velvet DSP Chain:**
  * Highpass Filter ตัดเสียงลมและความถี่ต่ำที่ไม่จำเป็น
  * Low Shelf + Velvet Body Peaking Boost เพิ่มความทุ้มและเนื้อเสียงให้อบอุ่นนุ่มนวล
  * Anti-Mud Cut ลดความอู้อี้ที่ย่านกลาง
  * SC4 Compressor / Auto-Leveler ปรับระดับความดังของเสียงพูดให้สม่ำเสมอ
  * TAP Peak Limiter (-1.5 dB) ป้องกันเสียงแตก (clipping)
* **ติดตั้งและจัดการง่ายผ่าน Scripts:** ติดตั้งเสร็จพร้อมตั้งค่า Systemd User Service ให้รันอัตโนมัติเมื่อเปิดเครื่อง

---

## 🚀 การติดตั้งอย่างรวดเร็ว (Quick Installation)

### วิธีที่ 1: Clone และรัน Script ติดตั้ง

```bash
git clone https://github.com/ThanabordeeN/pipewire-virtual-mic.git
cd pipewire-virtual-mic
chmod +x install.sh switch-profile.sh uninstall.sh
./install.sh
```

> **ตัวเลือกเสริม (Installation Options):**
> * `./install.sh --mic <node_name>` : ระบุไมโครโฟนฮาร์ดแวร์ที่ต้องการให้ AEC ดักจับโดยตรง
> * `./install.sh --no-deps` : ข้ามขั้นตอนติดตั้งแพ็กเกจของระบบ

### วิธีที่ 2: รัน One-line Installer (กรณีมี GitHub Repo)

```bash
bash -c "$(curl -fsSL https://raw.githubusercontent.com/ThanabordeeN/pipewire-virtual-mic/main/install.sh)"
```

---

## 🎛️ การสลับโปรไฟล์เสียงและจัดการไมค์ (Switch Profiles & Management)

สามารถใช้ Script `switch-profile.sh` (หรือคำสั่ง `switch-virtual-mic` หลังติดตั้ง) เพื่อสลับไมโครโฟนได้ทันที:

```bash
# 1. ใช้ Krisp AI Warm Studio Mic (DeepFilterNet - ค่าเริ่มต้น)
switch-virtual-mic krisp

# 2. ใช้ Warm Broadcast Mic (GTCRN ONNX)
switch-virtual-mic gtcrn

# 3. ใช้ AEC Cleaned Mic (ตัดเสียงสะท้อนอย่างเดียว ไม่ผ่าน AI Noise Filter)
switch-virtual-mic aec

# 4. ตรวจสอบสถานะและไมโครโฟนที่ใช้งานอยู่
switch-virtual-mic status

# 5. ดูรายชื่อไมโครโฟนฮาร์ดแวร์ทั้งหมดในเครื่อง
switch-virtual-mic list-mics

# 6. เปลี่ยนไมโครโฟนฮาร์ดแวร์ต้นทางของ AEC
switch-virtual-mic set-mic <node_name>
```

---

## 📂 โครงสร้างโปรเจกต์ (Repository Structure)

```text
pipewire-virtual-mic/
├── assets/
│   └── audio-pipeline-flow.jpg         # ผังการทำงานระบบเสียง (Doodle Flow)
├── install.sh                          # Script ติดตั้งอัตโนมัติ (ติดตั้งแพ็กเกจ, LADSPA, Configs, Service)
├── uninstall.sh                        # Script ถอนการติดตั้ง
├── switch-profile.sh                   # CLI สลับโหมดไมโครโฟน
├── configs/
│   ├── 40-echo-cancel.conf.template    # PipeWire WebRTC AEC Config
│   ├── 50-gtcrn-mic.conf.template      # GTCRN + Broadcast DSP Config
│   └── 60-krisp-mic.conf.template      # DeepFilterNet + Warm Studio DSP Config
├── systemd/
│   └── pipewire-virtual-mic.service.template  # Systemd User Unit File
├── scripts/
│   └── download-plugins.sh             # Script ดาวน์โหลด LADSPA Plugins
└── README.md
```

---

## 📊 ผังการประมวลผลเสียง (Audio Processing Flow)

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

## 🛠️ ความต้องการของระบบ (Requirements)

* **OS:** Linux (Fedora, Ubuntu, Debian, Arch Linux, openSUSE)
* **Audio Server:** PipeWire พร้อม `libpipewire-module-filter-chain` และ `libpipewire-module-echo-cancel`
* **Session Manager:** WirePlumber
* **DSP / AI Libraries:**
  * LADSPA SDK & TAP/SWH Plugins
  * ONNX Runtime (`libonnxruntime.so`)
  * DeepFilterNet LADSPA (`libdeep_filter_ladspa.so`)

---

## 🗑️ การถอนการติดตั้ง (Uninstallation)

หากต้องการนำการตั้งค่าทั้งหมดออก:

```bash
./uninstall.sh
```

---

## 📄 ใบอนุญาต (License)

โปรเจกต์นี้เผยแพร่ภายใต้ [MIT License](LICENSE)
