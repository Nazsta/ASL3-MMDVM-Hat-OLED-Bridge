#!/usr/bin/env bash
# ==============================================================================
# SCRIPT 2 OF 2: INSTALL & WIRE ISOLATED MMDVM HAT NODE ON ASL3 (DEBIAN 13)
# Run this script ON YOUR ASL3 RASPBERRY PI after uploading wpsd_mmdvm_files.tar.gz
# ==============================================================================
set -euo pipefail

# ==============================================================================
# USER CONFIGURATION VARIABLES — EDIT THESE TO MATCH YOUR STATION BEFORE RUNNING
# ==============================================================================
ARCHIVE_PATH="$HOME/wpsd_mmdvm_files.tar.gz"

# Station & DMR Details
CALLSIGN="M7AGK"                  # Your amateur radio callsign
DMR_ID_BASE="2358987"             # Your 7-digit DMR ID
DMR_ID_1911="235898712"           # Unique 9-digit DMR ID+SSID for the hat bridge
DMR_LOCAL_PASS="mmdvm"            # Local password between MMDVM-Host & relay
DMR_COLOR_CODE="12"               # DMR Color Code matching your radio & MMDVM-Host.ini
DMR_TALKGROUP="786"               # Local DMR TalkGroup matching your radio channel
DMR_SLOT="2"                      # DMR Timeslot (1 or 2)

# Asterisk / ASL3 Node Numbers
MAIN_NODE="41387"                 # Your main public ASL3 node number
EXISTING_DVS_NODE="1883"          # Your existing private DVSwitch node (left untouched)
NEW_HAT_NODE="1911"               # New isolated private node for your MMDVM hat

# Isolated Port Map for NEW_HAT_NODE (Must NOT collide with EXISTING_DVS_NODE!)
HOST_MASTER_PORT="62031"          # Port MMDVM-Host connects to (matches MMDVM-Host.ini)
BRIDGE_MASTER_PORT="62035"        # Port MMDVM_Bridge_1911 connects to
BRIDGE_LOCAL_PORT="62036"         # Local UDP port for MMDVM_Bridge_1911
TLV_TX_PORT="31110"               # DVSwitch -> Analog_Bridge TLV port
TLV_RX_PORT="31113"               # Analog_Bridge -> DVSwitch TLV port
USRP_TX_PORT="32011"              # Analog_Bridge -> Asterisk USRP port
USRP_RX_PORT="34011"              # Asterisk -> Analog_Bridge USRP port

# Allmon3 & Boot Auto-Link Options
AMI_USER="admin"                  # Asterisk Manager username in /etc/allmon3/allmon3.ini
AMI_PASS="make4An1ce-secret"      # Asterisk Manager password in /etc/allmon3/allmon3.ini
AUTO_LINK_ON_BOOT="yes"           # "yes" to auto-link MAIN_NODE -> NEW_HAT_NODE on boot
# ==============================================================================

echo "=================================================================="
echo " ASL3 + WPSD Palisade MMDVM Hat Installer (Node $NEW_HAT_NODE)"
echo "=================================================================="

if [[ ! -f "$ARCHIVE_PATH" ]]; then
    echo "ERROR: Could not find $ARCHIVE_PATH"
    echo "Upload wpsd_mmdvm_files.tar.gz to $HOME first."
    exit 1
fi

# ------------------------------------------------------------------------------
# PHASE 1: Extract Binaries, Register Libraries, & Enable I2C/UART Hardware
# ------------------------------------------------------------------------------
echo "[1/7] Extracting $ARCHIVE_PATH to /opt/wpsd/..."
sudo tar -xzf "$ARCHIVE_PATH" -C /

echo "[2/7] Registering /opt/wpsd/lib and ensuring mosquitto is installed..."
echo "/opt/wpsd/lib" | sudo tee /etc/ld.so.conf.d/wpsd.conf > /dev/null
sudo ldconfig
sudo apt-get update -qq && sudo apt-get install -y -qq mosquitto libmosquitto1 i2c-tools

echo "[3/7] Enabling I2C and Hardware UART in /boot/firmware/config.txt & cmdline.txt..."
CONFIG_TXT="/boot/firmware/config.txt"
CMDLINE_TXT="/boot/firmware/cmdline.txt"

grep -q "^dtparam=i2c_arm=on" "$CONFIG_TXT" || echo "dtparam=i2c_arm=on" | sudo tee -a "$CONFIG_TXT" > /dev/null
grep -q "^dtoverlay=disable-bt" "$CONFIG_TXT" || echo "dtoverlay=disable-bt" | sudo tee -a "$CONFIG_TXT" > /dev/null
grep -q "^dtoverlay=uart0" "$CONFIG_TXT" || echo "dtoverlay=uart0" | sudo tee -a "$CONFIG_TXT" > /dev/null

# Remove serial console if present so Linux does not block /dev/ttyAMA0
sudo sed -i 's/console=serial0,115200 //g' "$CMDLINE_TXT"

# Create wpsd system user with hardware permissions
sudo useradd -r -s /usr/sbin/nologin -G dialout,gpio,i2c wpsd 2>/dev/null || true
sudo chown -R wpsd:wpsd /opt/wpsd

# ------------------------------------------------------------------------------
# PHASE 2: Create Lightweight Local Homebrew DMR Master Relay
# ------------------------------------------------------------------------------
echo "[4/7] Creating local Homebrew DMR Master relay (/opt/wpsd/bin/dmr_local_master.py)..."
sudo tee /opt/wpsd/bin/dmr_local_master.py > /dev/null <<EOF
import socket, select

s1 = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s1.bind(("127.0.0.1", ${HOST_MASTER_PORT}))
s2 = socket.socket(socket.AF_INET, socket.SOCK_DGRAM)
s2.bind(("127.0.0.1", ${BRIDGE_MASTER_PORT}))

peers = {s1: None, s2: None}
salt = b"1234"

while True:
    r, _, _ = select.select([s1, s2], [], [])
    for sock in r:
        data, addr = sock.recvfrom(2048)
        peers[sock] = addr
        other = s2 if sock is s1 else s1
        if data.startswith(b"RPTL"):
            sock.sendto(b"RPTACK" + salt, addr)
        elif data.startswith(b"RPTK"):
            sock.sendto(b"RPTACK" + data[4:8], addr)
        elif data.startswith(b"RPTC"):
            sock.sendto(b"RPTACK" + data[4:8], addr)
        elif data.startswith(b"RPTPING"):
            sock.sendto(b"MSTPONG" + data[7:], addr)
        elif data.startswith(b"DMRD") and peers[other]:
            other.sendto(data, peers[other])
EOF
sudo chown wpsd:wpsd /opt/wpsd/bin/dmr_local_master.py

# ------------------------------------------------------------------------------
# PHASE 3: Clone & Isolate DVSwitch / Analog_Bridge Configs for NEW_HAT_NODE
# ------------------------------------------------------------------------------
echo "[5/7] Creating isolated DVSwitch configs for node $NEW_HAT_NODE..."
MB_INI="/opt/MMDVM_Bridge/MMDVM_Bridge_${NEW_HAT_NODE}.ini"
DVS_INI="/opt/MMDVM_Bridge/DVSwitch_${NEW_HAT_NODE}.ini"
AB_INI="/opt/Analog_Bridge/Analog_Bridge_${NEW_HAT_NODE}.ini"

sudo cp /opt/MMDVM_Bridge/MMDVM_Bridge.ini "$MB_INI"
sudo cp /opt/MMDVM_Bridge/DVSwitch.ini "$DVS_INI"
sudo cp /opt/Analog_Bridge/Analog_Bridge.ini "$AB_INI"

# Update MMDVM_Bridge_<NODE>.ini
sudo sed -i "s/^Callsign=.*/Callsign=${CALLSIGN}/" "$MB_INI"
sudo sed -i "s/^Id=.*/Id=${DMR_ID_1911}/" "$MB_INI"
sudo sed -i "s/^ColorCode=.*/ColorCode=${DMR_COLOR_CODE}/" "$MB_INI"
sudo sed -i "s/^FileRoot=.*/FileRoot=MMDVM_Bridge_${NEW_HAT_NODE}/" "$MB_INI"
sudo sed -i "s/^Address=.*/Address=127.0.0.1/" "$MB_INI"
sudo sed -i "s/^Port=.*/Port=${BRIDGE_MASTER_PORT}/" "$MB_INI"
sudo sed -i "s/^Local=.*/Local=${BRIDGE_LOCAL_PORT}/" "$MB_INI"
sudo sed -i "s/^Password=.*/Password=${DMR_LOCAL_PASS}/" "$MB_INI"

# Disable non-DMR modes in MMDVM_Bridge_<NODE>.ini to avoid UDP port collisions
sudo python3 - <<PYEOF
p = "${MB_INI}"
s = open(p).read()
for sec in ["D-Star","System Fusion","P25","NXDN","D-Star Network","System Fusion Network","P25 Network","NXDN Network"]:
    s = s.replace(f"[{sec}]
Enable=1", f"[{sec}]
Enable=0")
open(p, "w").write(s)
PYEOF

# Update DVSwitch_<NODE>.ini (DMR section only)
sudo python3 - <<PYEOF
import configparser
cfg = configparser.ConfigParser(strict=False)
cfg.optionxform = str
cfg.read("${DVS_INI}")
if "DMR" in cfg:
    cfg["DMR"]["address"] = "127.0.0.1"
    cfg["DMR"]["txPort"] = "${TLV_TX_PORT}"
    cfg["DMR"]["rxPort"] = "${TLV_RX_PORT}"
    cfg["DMR"]["slot"] = "${DMR_SLOT}"
    cfg["DMR"]["exportTG"] = "${DMR_TALKGROUP}"
with open("${DVS_INI}", "w") as f:
    cfg.write(f)
PYEOF

# Update Analog_Bridge_<NODE>.ini (AMBE_AUDIO & USRP sections)
sudo python3 - <<PYEOF
import configparser
cfg = configparser.ConfigParser(strict=False)
cfg.optionxform = str
cfg.read("${AB_INI}")
if "AMBE_AUDIO" in cfg:
    cfg["AMBE_AUDIO"]["address"] = "127.0.0.1"
    cfg["AMBE_AUDIO"]["txPort"] = "${TLV_RX_PORT}"
    cfg["AMBE_AUDIO"]["rxPort"] = "${TLV_TX_PORT}"
    cfg["AMBE_AUDIO"]["txTg"] = "${DMR_TALKGROUP}"
    cfg["AMBE_AUDIO"]["txTs"] = "${DMR_SLOT}"
if "USRP" in cfg:
    cfg["USRP"]["address"] = "127.0.0.1"
    cfg["USRP"]["txPort"] = "${USRP_TX_PORT}"
    cfg["USRP"]["rxPort"] = "${USRP_RX_PORT}"
with open("${AB_INI}", "w") as f:
    cfg.write(f)
PYEOF

# ------------------------------------------------------------------------------
# PHASE 4: Create & Enable the 5 Systemd Services
# ------------------------------------------------------------------------------
echo "[6/7] Installing systemd services..."

sudo tee /etc/systemd/system/dmr-local-master.service > /dev/null <<EOF
[Unit]
Description=Local DMR Master Relay for Node ${NEW_HAT_NODE}
Before=mmdvm-host.service

[Service]
Type=simple
ExecStart=/usr/bin/python3 /opt/wpsd/bin/dmr_local_master.py
Restart=always
RestartSec=2

[Install]
WantedBy=multi-user.target
EOF

sudo tee /etc/systemd/system/mmdvm-host.service > /dev/null <<EOF
[Unit]
Description=WPSD MMDVM-Host Service
After=mosquitto.service dmr-local-master.service
Requires=mosquitto.service

[Service]
Type=simple
User=wpsd
Group=wpsd
ExecStart=/opt/wpsd/bin/MMDVM-Host /opt/wpsd/etc/config/MMDVM-Host.ini
Restart=on-failure
RestartSec=5
Nice=-10

[Install]
WantedBy=multi-user.target
EOF

sudo tee /etc/systemd/system/mmdvm-display.service > /dev/null <<EOF
[Unit]
Description=WPSD MMDVM-Display OLED Service
After=mmdvm-host.service mosquitto.service
Requires=mosquitto.service

[Service]
Type=simple
User=wpsd
Group=wpsd
ExecStart=/opt/wpsd/bin/MMDVM-Display /opt/wpsd/etc/config/MMDVM-Display.ini
Restart=on-failure
RestartSec=5

[Install]
WantedBy=multi-user.target
EOF

sudo tee "/etc/systemd/system/mmdvm_bridge_${NEW_HAT_NODE}.service" > /dev/null <<EOF
[Unit]
Description=MMDVM_Bridge ${NEW_HAT_NODE} Service
After=dmr-local-master.service mmdvm-host.service

[Service]
Type=simple
Restart=on-failure
RestartSec=3
WorkingDirectory=/opt/MMDVM_Bridge
Environment=DVSWITCH=${DVS_INI}
ExecStart=/opt/MMDVM_Bridge/MMDVM_Bridge ${MB_INI}
KillMode=process

[Install]
WantedBy=multi-user.target
EOF

sudo tee "/etc/systemd/system/analog_bridge_${NEW_HAT_NODE}.service" > /dev/null <<EOF
[Unit]
Description=Analog_Bridge ${NEW_HAT_NODE} Service
After=mmdvm_bridge_${NEW_HAT_NODE}.service

[Service]
Type=simple
Restart=on-failure
RestartSec=3
WorkingDirectory=/opt/Analog_Bridge
Environment=AnalogBridgeLogDir=/var/log/dvswitch
ExecStart=/opt/Analog_Bridge/Analog_Bridge ${AB_INI}
KillMode=process

[Install]
WantedBy=multi-user.target
EOF

sudo systemctl daemon-reload
sudo systemctl enable --now mosquitto dmr-local-master mmdvm-host mmdvm-display     "mmdvm_bridge_${NEW_HAT_NODE}" "analog_bridge_${NEW_HAT_NODE}"

# ------------------------------------------------------------------------------
# PHASE 5: Register Private Node in Asterisk rpt.conf & Allmon3
# ------------------------------------------------------------------------------
echo "[7/7] Configuring Asterisk node ${NEW_HAT_NODE} and Allmon3..."
RPT_CONF="/etc/asterisk/rpt.conf"
ALLMON_INI="/etc/allmon3/allmon3.ini"

if ! grep -q "^${NEW_HAT_NODE} = " "$RPT_CONF"; then
    sudo sed -i "/^${EXISTING_DVS_NODE} = /a ${NEW_HAT_NODE} = radio@127.0.0.1/${NEW_HAT_NODE},NONE" "$RPT_CONF"
fi

if ! grep -q "^\[${NEW_HAT_NODE}\]" "$RPT_CONF"; then
    sudo tee -a "$RPT_CONF" > /dev/null <<EOF

[${NEW_HAT_NODE}](node-main)
rxchannel = USRP/127.0.0.1:${USRP_RX_PORT}:${USRP_TX_PORT}
rxlevel = 700
duplex = 0
hangtime = 0
althangtime = 0
holdofftelem = 1
telemdefault = 0
EOF
fi

if [[ -f "$ALLMON_INI" ]] && ! grep -q "^\[${NEW_HAT_NODE}\]" "$ALLMON_INI"; then
    sudo tee -a "$ALLMON_INI" > /dev/null <<EOF

[${NEW_HAT_NODE}]
host=127.0.0.1
user=${AMI_USER}
pass=${AMI_PASS}
EOF
    sudo systemctl restart allmon3 || true
fi

if [[ "$AUTO_LINK_ON_BOOT" == "yes" ]]; then
    sudo mkdir -p /etc/systemd/system/asterisk.service.d
    sudo tee /etc/systemd/system/asterisk.service.d/override.conf > /dev/null <<EOF
[Service]
ExecStartPost=/bin/bash -c "sleep 5 && /usr/sbin/asterisk -rx 'rpt fun ${MAIN_NODE} *3${EXISTING_DVS_NODE}' && /usr/sbin/asterisk -rx 'rpt fun ${MAIN_NODE} *3${NEW_HAT_NODE}'"
EOF
    sudo systemctl daemon-reload
fi

echo ""
echo "=================================================================="
echo " INSTALLATION COMPLETE!"
echo "=================================================================="
echo "IMPORTANT: Reboot your Raspberry Pi now so the new I2C/UART hardware"
echo "overlays (/boot/firmware/config.txt & cmdline.txt) take effect:"
echo "    sudo reboot"
echo "=================================================================="
