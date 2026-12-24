## Prerequisites (Must Be Installed First)

This guide and automated setup script build on top of an already-working 64-bit ASL3 + DVSwitch station. Before starting, ensure you already have:

1. **A registered AllStarLink v3 (ASL3) node** running on a 64-bit Raspberry Pi 4.
2. **DVSwitch Server** configured with an existing private USRP node (e.g., node `1883` / `1999`), following [VALER24's ASL3 + DVSwitch Install Guide](https://github.com/VALER24/allstar-shari-dvswitch-install-guide).
3. **DVSwitch Mode Switcher** installed to switch modes and talkgroups on your existing DVSwitch node, from [firealarmss's DVSwitch Mode Switcher Repository](https://github.com/firealarmss/dvswitch_mode_switcher).



# ASL3 + WPSD Palisade 64-Bit Local RF MMDVM Hat & OLED Bridge

A complete, plug-and-play method for running a GPIO MMDVM Dual Hat (with a working 0.96" I2C OLED display) directly on a **64-bit AllStarLink v3 (ASL3 / Debian Trixie)** Raspberry Pi alongside an existing DVSwitch / TGIF / DVS Mode Switcher bridge—without needing a second Raspberry Pi or compiling broken legacy 32-bit `ArduiPi_OLED` libraries.

> **Important Note Before Running the `.sh` Scripts:** Please read **[`IMPORTANT_READ_FIRST_SCRIPT_PERMISSIONS.md`](./IMPORTANT_READ_FIRST_SCRIPT_PERMISSIONS.md)** first so you know how to enable execute permissions (`chmod +x`) and avoid Windows Notepad line-ending issues.

---

## Included Files in This Repository

| File | Description |
| :--- | :--- |
| **[`IMPORTANT_READ_FIRST_SCRIPT_PERMISSIONS.md`](./IMPORTANT_READ_FIRST_SCRIPT_PERMISSIONS.md)** | **Read First Warning** — Explains `chmod +x` permissions and how to edit Script 2 safely without breaking Linux line endings. |
| **[`ASL3_WPSD_Palisade_MMDVM_Hat_Complete_Guide.pdf`](./ASL3_WPSD_Palisade_MMDVM_Hat_Complete_Guide.pdf)** | **Quick Command Reference PDF** — Concise, copy-pasteable command reference for experienced users. |
| **[`ASL3_WPSD_Palisade_Beginner_Complete_Manual.pdf`](./ASL3_WPSD_Palisade_Beginner_Complete_Manual.pdf)** | **Complete Beginner-Friendly Illustrated Manual PDF** — Detailed, plain-English walkthrough explaining *why* every step works, how to customize variables, and how to troubleshoot. |
| **[`01_harvest_wpsd_palisade.sh`](./01_harvest_wpsd_palisade.sh)** | **Script 1 (Run on WPSD Palisade SD Card)** — Automatically verifies and bundles the 64-bit `MMDVM-Host`, `MMDVM-Display`, `libwiringPi` libraries, and configs into `wpsd_mmdvm_files.tar.gz`. |
| **[`02_install_asl3_mmdvm_hat.sh`](./02_install_asl3_mmdvm_hat.sh)** | **Script 2 (Run on ASL3 SD Card)** — Configures hardware overlays, creates the local Homebrew DMR Master relay (`dmr_local_master.py`), builds isolated `_1911` DVSwitch configs, installs all 5 systemd services, and wires Asterisk + Allmon3. |
| **`README.md`** | This main repository overview (linked to `ASL3_WPSD_Palisade_MMDVM_Hat_Complete_Guide.pdf`). |
| **[`README_BEGINNER_GUIDE.md`](./README_BEGINNER_GUIDE.md)** | Companion README linked specifically to `ASL3_WPSD_Palisade_Beginner_Complete_Manual.pdf`. |

---

## Quick Start Overview

1. **Back up your working ASL3 SD card** before starting.
2. Flash **WPSD Palisade (64-bit `aarch64`)** onto a spare SD card, run the Guided Setup wizard for your MMDVM hat, and confirm your OLED screen works.
3. Run **`01_harvest_wpsd_palisade.sh`** on the WPSD Palisade Pi and copy `wpsd_mmdvm_files.tar.gz` to your PC via `scp`.
4. Swap back to your **ASL3 SD card**, upload `wpsd_mmdvm_files.tar.gz` and **`02_install_asl3_mmdvm_hat.sh`**, edit the top configuration variables in Script 2 (`CALLSIGN`, `DMR_ID_BASE`, `DMR_ID_1911`, `MAIN_NODE`, `EXISTING_DVS_NODE`, `NEW_HAT_NODE`, `AMI_PASS`), and run:
   ```bash
   chmod +x 02_install_asl3_mmdvm_hat.sh
   ./02_install_asl3_mmdvm_hat.sh
   sudo reboot
   ```
5. Open **Allmon3**, verify node `1911` is linked to your main node, and key up your DMR handheld!

---

## Documentation Links
* **Script Permissions Warning:** [`IMPORTANT_READ_FIRST_SCRIPT_PERMISSIONS.md`](./IMPORTANT_READ_FIRST_SCRIPT_PERMISSIONS.md)
* **Command Reference PDF:** [`ASL3_WPSD_Palisade_MMDVM_Hat_Complete_Guide.pdf`](./ASL3_WPSD_Palisade_MMDVM_Hat_Complete_Guide.pdf)
* **Beginner Step-by-Step Manual PDF:** [`ASL3_WPSD_Palisade_Beginner_Complete_Manual.pdf`](./ASL3_WPSD_Palisade_Beginner_Complete_Manual.pdf)
