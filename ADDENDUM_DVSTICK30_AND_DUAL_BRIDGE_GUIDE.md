# Addendum: Complete Guide to DVstick30 (AMBE3000F) & Dual Analog_Bridge Isolation

Running two independent `Analog_Bridge` instances on the same Raspberry Pi—one for your primary DVSwitch/TGIF network bridge (**Node `1883`**) and a second isolated bridge for your local MMDVM RF hotspot hat (**Node `1911`**)—requires careful vocoder and port separation.

This guide documents every hardware check, `udev` rule, `systemd` service flag, `.ini` block, and DMR SSID alignment needed to lock a physical **DVstick30 (`AMBE3000F`)** onto Node `1883` while running Node `1911` cleanly on software emulation (`md380-emu` + OP25).

---

## 1. Why Splitting Hardware (`1883`) + Software (`1911`) Is the Smartest Architecture

* **A DVstick30 is a single-channel hardware chip:** Even when `AMBEserver` is started with multi-client support (`-m`), the physical `AMBE3000F` chip can only process one audio frame at a time. When live audio cross-patches between TGIF (`1883`) and your local RF hotspot (`1911`) at the exact same millisecond, pointing both bridges at the same hardware stick causes interleaved packet collisions and garbled audio.
* **No need for dual `md380-emu` daemons:** If neither bridge uses hardware, both bridges collide on `md380-emu` (`127.0.0.1:2470`) unless you build and maintain a second background emulator daemon on port `2471`.
* **Zero-contention split:** Dedicating your hardware **DVstick30** to **Node `1883`** (`127.0.0.1:2460`) and dedicating the built-in **`md380-emu` software vocoder** to **Node `1911`** (`127.0.0.1:2470`) gives each bridge its own isolated vocoder pipeline—eliminating audio collisions during simultaneous cross-bridging without running extra emulator daemons.

---

## 2. Step 1: Hardware Discovery & `AMBEtest5.py` Validation

### A. Find Your Persistent USB Serial Path (`/dev/serial/by-id/`)
Never hardcode `/dev/ttyUSB0` inside `ambeserver.service`, as USB enumeration order can shift across reboots. Locate the permanent hardware ID path:

```bash
ls -l /dev/serial/by-id/
```

Look for the FTDI entry (for example: `/dev/serial/by-id/usb-FTDI_FT230X_Basic_UART_DK0EOQVF-if00-port0`).

### B. Validate Chip Model & Latency with `AMBEtest5.py`
Stop any service holding the USB stick temporarily and run DVSwitch's diagnostic script:

```bash
sudo systemctl stop ambeserver analog_bridge
python3 /opt/AMBEServer/AMBEtest5.py -s /dev/ttyUSB0 -c 50
```

**What to check in the output:**
* **Chip Identification:** Newer DVstick30 dongles report **`AMBE3000F`** (which requires `AMBEserver` with the `-o` Product ID override flag because `Analog_Bridge` cannot toggle the FTDI CBUS reset pin directly). Older ThumbDV / first-gen DVstick30 units report `AMBE3000R`.
* **Baud Rate:** Confirm the stick responds cleanly at **`460800`** bps.

---

## 3. Step 2: Permanent FTDI `latency_timer=1` Udev Rule

By default, the Linux `ftdi_sio` USB-serial driver waits **16 ms** before flushing small packets over USB, which adds jitter to 20 ms DMR AMBE voice frames. Dropping `latency_timer` to **`1`** (1 ms) brings round-trip vocoder latency down to ~10 ms (`BEST` grade in `AMBEtest5.py`).

Because writing to `/sys/bus/usb-serial/devices/ttyUSB0/latency_timer` resets to `16` on every reboot, create a permanent `udev` rule:

```bash
echo 'ACTION=="add", SUBSYSTEM=="usb-serial", DRIVER=="ftdi_sio", ATTR{latency_timer}="1"' | sudo tee /etc/udev/rules.d/99-ftdi-latency.rules > /dev/null
sudo udevadm control --reload-rules
echo 1 | sudo tee /sys/bus/usb-serial/devices/ttyUSB0/latency_timer
```

Verify after a reboot that it stays `1`:
```bash
cat /sys/bus/usb-serial/devices/ttyUSB0/latency_timer
```

---

## 4. Step 3: Full `ambeserver.service` Unit & Boot-Race Override

### A. Configure `/etc/systemd/system/ambeserver.service`
Create or edit `/etc/systemd/system/ambeserver.service` using the explicit `-i`, `-p`, `-s`, `-o`, and `-m` flags required by DVSwitch's `AMBEserver`:

```ini
[Unit]
Description=AMBE3000 DV3000 Server
After=network.target

[Service]
Type=simple
ExecStart=/usr/bin/AMBEserver -i /dev/serial/by-id/usb-FTDI_FT230X_Basic_UART_DK0EOQVF-if00-port0 -p 2460 -s 460800 -o -m
Restart=always
RestartSec=3

[Install]
WantedBy=multi-user.target
```

#### Flag Breakdown:
* `-i <path>`: Persistent `/dev/serial/by-id/...` USB device path.
* `-p 2460`: Local UDP port `AMBEserver` listens on.
* `-s 460800`: Serial baud rate for the DVstick30.
* `-o`: **Product ID override (`override_pid = 1`)** — mandatory for `AMBE3000F` DVstick30 dongles so `Analog_Bridge` passes its startup `ProdID` handshake instead of falling back to software.
* `-m`: **Multi-client mode (`multiClient = 1`)** — prevents `AMBEserver` from locking out clients if a service restarts.

### B. Prevent Boot-Timing Race Conditions (`analog_bridge.service`)
At cold boot, `AMBEserver` needs ~1 second to pulse the FTDI reset pin and wake up the `AMBE3000F` chip. Add a systemd drop-in override so `analog_bridge.service` always waits until `ambeserver.service` has initialized the stick:

```bash
sudo mkdir -p /etc/systemd/system/analog_bridge.service.d
printf "[Unit]
After=ambeserver.service
Wants=ambeserver.service
[Service]
ExecStartPre=/bin/sleep 2
" | sudo tee /etc/systemd/system/analog_bridge.service.d/override.conf > /dev/null
sudo systemctl daemon-reload
sudo systemctl enable --now ambeserver
```

---

## 5. Step 4: Exact `.ini` Settings & DMR SSID Alignment

### A. Main Bridge (`1883`): `/opt/Analog_Bridge/Analog_Bridge.ini`
Configure Node `1883` to connect to `AMBEserver` over UDP `127.0.0.1:2460` (`serial = false`) and lock out software fallback so it never touches port `2470`:

```ini
[GENERAL]
decoderFallBack = false         ; Strictly use hardware DVstick30 (never fall back to 2470)
useEmulator = false             ; Disable software AMBE encoder on 1883
emulatorAddress = 127.0.0.1:2470
pcmPort = 2222                  ; WebProxy / monitor port for 1883

[DV3000]
address = 127.0.0.1             ; IP address of AMBEserver
rxPort = 2460                   ; UDP port of AMBEserver
; address = /dev/ttyUSB0        ; Keep commented out when using AMBEserver
; baud = 460800                 ; Keep commented out when using AMBEserver
serial = false                  ; Must be false when connecting to AMBEserver
```

### B. Isolated Local Hat Bridge (`1911`): `/opt/Analog_Bridge/Analog_Bridge_1911.ini`
Configure Node `1911` to use the software emulator (`127.0.0.1:2470`), isolate `pcmPort = 2223`, and aim `[DV3000]` at **dummy port `2469`** so `Analog_Bridge_1911`'s hard-coded startup probe never hits `AMBEserver` on port `2460`:

```ini
[GENERAL]
decoderFallBack = true          ; Enable built-in OP25 software decoder
useEmulator = true              ; Enable md380-emu software encoder
emulatorAddress = 127.0.0.1:2470
pcmPort = 2223                  ; Isolated WebProxy / monitor port (avoids 2222 collision)

[AMBE_AUDIO]
gatewayDmrId = 2358987          ; Your base 7-digit DMR ID
repeaterID = 235898712          ; MUST match Id=235898712 in MMDVM_Bridge_1911.ini
txTg = 786                      ; Local TalkGroup sent to your handheld radio
txTs = 2                        ; Local Time Slot sent to your handheld radio
colorCode = 12                  ; Local Color Code matching your MMDVM hat
usrpAudio = AUDIO_USE_GAIN
usrpGain = 2.75                 ; Digital -> Analog gain (your handheld mic into AllStar)
tlvAudio = AUDIO_USE_GAIN
tlvGain = 1.50                  ; Analog -> Digital gain (keep <= 1.75 to prevent vocoder clipping)

[DV3000]
address = 127.0.0.1
rxPort = 2469                   ; Dummy port: diverts startup probe away from AMBEserver (2460)
serial = false
```

### C. Match DMR SSID Across `MMDVM_Bridge_1911.ini` & `rpt.conf`
1. **DMR SSID Alignment:** Ensure `Id` under `[General]` in `/opt/MMDVM_Bridge/MMDVM_Bridge_1911.ini` matches `repeaterID` in `Analog_Bridge_1911.ini` (for example, `235898712` for `1911`, while `MMDVM_Bridge.ini` uses `235898711` for `1883` and `MMDVM-Host.ini` uses base `2358987`).
2. **Unity Gain in `/etc/asterisk/rpt.conf`:** Under `[1911](node-main)`, comment out `;rxlevel = 700` so `chan_usrp` runs at its default unity gain (`500`), preventing over-driven audio into Asterisk:
   ```ini
   [1911](node-main)
   rxchannel = USRP/127.0.0.1:34011:32011
   ;rxlevel = 700
   ```

---

## 6. Step 5: Cold-Reboot Verification Checklist

After rebooting (`sudo reboot`), run this all-in-one verification command to confirm all services are active, `1883` claimed the hardware DVstick30, `1911` stayed on software emulation, and `latency_timer` remained `1`:

```bash
systemctl is-active ambeserver analog_bridge mmdvm_bridge analog_bridge_1911 mmdvm_bridge_1911 dmr-local-master mmdvm-host mmdvm-display && echo "--- FTDI Latency ---" && cat /sys/bus/usb-serial/devices/ttyUSB0/latency_timer && echo "--- 1883 (DVstick30) ---" && grep -i "DV3000" /var/log/dvswitch/Analog_Bridge.log | tail -n 5 && echo "--- 1911 (Software) ---" && sudo journalctl -u analog_bridge_1911 -n 8 --no-pager
```

### Expected Healthy Output:
* **8 `active` lines** in a row at the top.
* **`1`** printed under `--- FTDI Latency ---`.
* **`Begin DV3000 decode`** (with zero `Reset failed` warnings) under `--- 1883 (DVstick30) ---`.
* **`DV3000 not found at 127.0.0.1:2469`** followed by **`Connecting to emulator on host 127.0.0.1:2470`** and **`Using software MBE decoder version 1.2.3`** under `--- 1911 (Software) ---`.
