# Addendum: Preventing Vocoder & Audio Port Collisions (DVstick30 / ThumbDV vs. Software Emulator)

Because this setup runs **two separate `Analog_Bridge` instances** on the same Raspberry Pi—one for your main DVSwitch/TGIF node (e.g., `1883`) and a second isolated instance for your local MMDVM RF hat node (e.g., `1911`)—both bridges will attempt to use the exact same vocoder hardware and monitoring ports if copied directly without adjustment.

If left unchanged, both bridges will collide on the USB serial port or UDP emulator port, resulting in **garbled, choppy, or watery audio**.

---

## Why These Collisions Happen

1. **Hardware USB Vocoder (`DVstick30` / `ThumbDV` on `/dev/ttyUSB0`):**
   A physical AMBE3000 USB stick is a single-channel hardware device—it can only hold one serial connection and process one audio stream at a time. If both `Analog_Bridge.ini` and `Analog_Bridge_1911.ini` have `useEmulator = false`, both fight for `/dev/ttyUSB0`.
2. **Software AMBE Emulator (`md380-emu` on `127.0.0.1:2470`):**
   When `useEmulator = true`, `Analog_Bridge` sends AMBE72 (DMR/YSF/NXDN) audio over UDP to `127.0.0.1:2470`. If **both** bridges use software emulation on port `2470` at the same time, their audio packets interleave and distort.
3. **WebProxy / Audio Monitor Port (`pcmPort = 2222`):**
   Both configuration files default to `pcmPort = 2222`. Changing the second bridge (`1911`) to `pcmPort = 2223` keeps its audio monitor port completely isolated.

---

## Scenario A: You HAVE a Hardware DVstick30 or ThumbDV (`/dev/ttyUSB0`)

Keep your hardware USB vocoder dedicated to your main DVSwitch bridge (`1883`), and switch your isolated local hat bridge (`1911`) to use the software emulator (`127.0.0.1:2470`) and isolated `pcmPort = 2223`:

1. **Open `Analog_Bridge_1911.ini`:**
   ```bash
   sudo nano /opt/Analog_Bridge/Analog_Bridge_1911.ini
   ```
2. **Update these lines under `[GENERAL]`** (and ensure `[DV3000]` is commented out with `;`):
   ```ini
   [GENERAL]
   decoderFallBack = true
   useEmulator = true
   emulatorAddress = 127.0.0.1:2470
   pcmPort = 2223
   ```
   *(Optional one-line command to apply this automatically):*
   ```bash
   sudo sed -i 's/^useEmulator = false/useEmulator = true/; s/^pcmPort = 2222/pcmPort = 2223/' /opt/Analog_Bridge/Analog_Bridge_1911.ini
   ```
3. **Save (`Ctrl + O`, `Enter`, `Ctrl + X`) and restart `analog_bridge_1911`:**
   ```bash
   sudo systemctl restart analog_bridge_1911
   ```

---

## Scenario B: You Do NOT Have a Hardware USB Vocoder (Both Bridges Use Software)

If neither bridge uses a physical USB stick, run a **second `md380-emu` instance on port `2471`** so `1883` uses port `2470` and `1911` uses port `2471`:

1. **Create a second systemd service (`md380-emu-1911.service`) listening on port `2471`:**
   ```bash
   printf "[Unit]\nDescription=MD380 Emulator 1911 (Port 2471)\nAfter=network.target\n[Service]\nType=simple\nExecStart=/usr/bin/qemu-arm-static /opt/md380-emu/md380-emu -S 2471\nRestart=always\nRestartSec=3\n[Install]\nWantedBy=multi-user.target\n" | sudo tee /etc/systemd/system/md380-emu-1911.service > /dev/null
   ```
2. **Enable and start the second emulator service:**
   ```bash
   sudo systemctl daemon-reload && sudo systemctl enable --now md380-emu-1911
   ```
3. **Point `Analog_Bridge_1911.ini` to port `2471` and `pcmPort = 2223`:**
   ```bash
   sudo nano /opt/Analog_Bridge/Analog_Bridge_1911.ini
   ```
   Update `[GENERAL]` to:
   ```ini
   [GENERAL]
   decoderFallBack = true
   useEmulator = true
   emulatorAddress = 127.0.0.1:2471
   pcmPort = 2223
   ```
   *(Optional one-line command to apply this automatically):*
   ```bash
   sudo sed -i 's/^useEmulator = false/useEmulator = true/; s/^emulatorAddress = 127.0.0.1:2470/emulatorAddress = 127.0.0.1:2471/; s/^pcmPort = 2222/pcmPort = 2223/' /opt/Analog_Bridge/Analog_Bridge_1911.ini
   ```
4. **Restart `analog_bridge_1911` and verify both services are active:**
   ```bash
   sudo systemctl restart analog_bridge_1911 && systemctl is-active md380-emu-1911 analog_bridge_1911
   ```

---

## Recommended Audio Gain Levels for `Analog_Bridge_1911.ini`

To prevent overdriving the AMBE vocoder (which can also cause clipped or garbled audio on your handheld radio), keep `tlvGain` moderate under `[AMBE_AUDIO]`:

```ini
[AMBE_AUDIO]
usrpAudio = AUDIO_USE_GAIN
usrpGain = 2.75
tlvAudio = AUDIO_USE_GAIN
tlvGain = 1.50
```

* **`usrpGain` (Digital → Analog):** Controls your voice volume going *from* your handheld radio *into* AllStar.
* **`tlvGain` (Analog → Digital):** Controls AllStar/TGIF volume going *out* to your handheld radio speaker (avoid pushing above `1.75` to prevent digital vocoder clipping).
