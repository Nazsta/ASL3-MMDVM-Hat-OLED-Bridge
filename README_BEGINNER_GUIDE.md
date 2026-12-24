## Prerequisites (Must Be Installed First)

This guide and automated setup script build on top of an already-working 64-bit ASL3 + DVSwitch station. Before starting, ensure you already have:

1. **A registered AllStarLink v3 (ASL3) node** running on a 64-bit Raspberry Pi 4.
2. **DVSwitch Server** configured with an existing private USRP node (e.g., node `1883` / `1999`), following [VALER24's ASL3 + DVSwitch Install Guide](https://github.com/VALER24/allstar-shari-dvswitch-install-guide).
3. **DVSwitch Mode Switcher** installed to switch modes and talkgroups on your existing DVSwitch node, from [firealarmss's DVSwitch Mode Switcher Repository](https://github.com/firealarmss/dvswitch_mode_switcher).


## Hardware Used & Important Modem Selection Warning

To help you compare your setup with mine, I have included the exact specification sheet for the radio hat used to build and test this project in this repository: **[AURSINC MMDVM HAT.pdf](./AURSINC%20MMDVM%20HAT.pdf)**.

### My Reference Hardware Setup
* **Board:** AURSINC MMDVM Duplex / Dual Hat (with built-in 0.96" I2C OLED display)
* **WPSD Palisade Radio/Modem Type Selected:** `MMDVM_HS_Dual_Hat (DB9MAT, DF2ET & DO7EN) for Pi (GPIO)`
* **Interface:** Raspberry Pi GPIO UART (`/dev/ttyAMA0`) + I2C OLED (`/dev/i2c-1`)

### Important: Using a Different MMDVM Hat or Modem
Because **Script 1 (`01_harvest_wpsd_palisade.sh`)** harvests your working `MMDVM-Host.ini` and `MMDVM-Display.ini` directly from your temporary **WPSD Palisade** SD card, **you must configure WPSD Palisade for your exact board before harvesting the files**:

1. **Select Your Exact Modem Type in WPSD Palisade:** If you are using a simplex (single-hat) board, a different duplex hat revision, a Zumspot, or a USB MMDVM modem instead of the AURSINC Dual Hat, choose the matching modem type in the WPSD Palisade configuration screen and verify that your radio keys up and communicates cleanly on WPSD Palisade *before* running Script 1.
2. **Verify Your Display Type:** If your board uses a different screen (e.g., Nextion, HD44780, or a different OLED controller) or has no screen at all, configure that in WPSD Palisade first—`MMDVM-Display.ini` will automatically carry those exact display settings over to your ASL3 card.
3. **USB vs. GPIO Modems:** If your MMDVM modem connects via **USB** (`/dev/ttyUSB0` or `/dev/ttyACM0`) rather than the Raspberry Pi **GPIO** pins (`/dev/ttyAMA0`), you do not need to worry about GPIO UART conflicts, as `MMDVM-Host.ini` will already point to your USB serial port.



# Beginner's Step-by-Step Guide: Local MMDVM Hat + OLED Screen on ASL3 (64-Bit)

Welcome! If you are new to Linux, SSH, AllStarLink v3 (ASL3), or DVSwitch, this guide was written specifically for you. Every concept is explained in plain English, and every command is provided ready to copy and paste.

> **Important Note Before Running the `.sh` Scripts:** Please read **[`IMPORTANT_READ_FIRST_SCRIPT_PERMISSIONS.md`](./IMPORTANT_READ_FIRST_SCRIPT_PERMISSIONS.md)** first so you know how to enable execute permissions (`chmod +x`) and avoid Windows Notepad line-ending issues.

For the full, illustrated manual with plain-English explanations, port maps, and a troubleshooting checklist, open:
* **[`ASL3_WPSD_Palisade_Beginner_Complete_Manual.pdf`](./ASL3_WPSD_Palisade_Beginner_Complete_Manual.pdf)**

*(If you already know Linux and just want the concise command reference sheet, see [`README.md`](./README.md) and [`ASL3_WPSD_Palisade_MMDVM_Hat_Complete_Guide.pdf`](./ASL3_WPSD_Palisade_MMDVM_Hat_Complete_Guide.pdf)).*

---

## What This Project Does (In Plain English)

Normally, if you want to talk into your AllStarLink node and DVSwitch bridge using a DMR handheld radio (like a Baofeng DM-32UV, Anytone, or TYT), people tell you to buy a **second Raspberry Pi** to run a hotspot.

This method lets you mount an **MMDVM Dual Hat (with a 0.96" OLED screen)** directly on top of your **existing ASL3 Raspberry Pi 4** so one single Pi handles everything:
1. Your **DMR Handheld Radio** talks over RF to the **MMDVM Hat** on your Pi.
2. Your **OLED Screen** lights up and shows your callsign, frequencies, and active TalkGroup.
3. A tiny local bridge hands your voice into a **private AllStar node (`1911`)**, which connects directly to your **main AllStar node (`41387`)** and your **existing DVSwitch / DVS Mode Switcher node (`1883`)**.
4. You keep your DMR radio parked on **one single channel** (e.g., TG 786, Slot 2) and use **DVS Mode Switcher** to hop across DMR, YSF, D-Star, P25, and NXDN seamlessly!

---

## What You Need Before Starting

* **Hardware:** Raspberry Pi 4 (running 64-bit ASL3 / Debian 13 Trixie) + GPIO MMDVM Dual Hat with 0.96" OLED display + DMR handheld radio.
* **SD Cards:**
  1. Your existing working **ASL3 SD card** (make a backup clone first!).
  2. One spare **SD card** (8GB or larger) to temporarily boot **WPSD Palisade (64-bit)**.
* **Scripts & Warning Guide in This Repo:**
  * [`IMPORTANT_READ_FIRST_SCRIPT_PERMISSIONS.md`](./IMPORTANT_READ_FIRST_SCRIPT_PERMISSIONS.md)
  * [`01_harvest_wpsd_palisade.sh`](./01_harvest_wpsd_palisade.sh)
  * [`02_install_asl3_mmdvm_hat.sh`](./02_install_asl3_mmdvm_hat.sh)

NAZSTA - M7AGK TGIF786
