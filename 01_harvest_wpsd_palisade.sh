#!/usr/bin/env bash
# ==============================================================================
# SCRIPT 1 OF 2: HARVEST 64-BIT MMDVM BINARIES & LIBRARIES FROM WPSD PALISADE
# Run this script ON YOUR WPSD PALISADE SD CARD via SSH before swapping cards.
# ==============================================================================
set -euo pipefail

ARCHIVE_NAME="wpsd_mmdvm_files.tar.gz"
OUTPUT_DIR="$HOME"

echo "=================================================================="
echo " WPSD Palisade -> ASL3 Binary & Config Harvester (64-bit aarch64)"
echo "=================================================================="

# 1. Verify architecture and required directories
ARCH=$(uname -m)
echo "[1/5] Detected architecture: $ARCH"
if [[ "$ARCH" != "aarch64" ]]; then
    echo "WARNING: Expected aarch64 (64-bit). Found $ARCH."
    echo "         Ensure your target ASL3 system matches this architecture."
fi

for path in /opt/wpsd/bin/MMDVM-Host /opt/wpsd/bin/MMDVM-Display /opt/wpsd/lib /opt/wpsd/etc; do
    if [[ ! -e "$path" ]]; then
        echo "ERROR: Missing $path. Is WPSD Palisade installed and configured?"
        exit 1
    fi
done

# 2. Verify shared library dependencies & boot overlays for reference
echo "[2/5] Checking shared library dependencies..."
ldd /opt/wpsd/bin/MMDVM-Host /opt/wpsd/bin/MMDVM-Display | grep -E "wiringPi|mosquitto|not found" || true

echo "[3/5] Checking /boot/firmware/config.txt hardware overlays..."
grep -E "uart|i2c|bt|serial" /boot/firmware/config.txt || true

# 3. Copy any systemd service files for reference
echo "[4/5] Copying reference systemd .service files to $OUTPUT_DIR..."
cp /etc/systemd/system/mmdvm* "$OUTPUT_DIR/" 2>/dev/null || cp /lib/systemd/system/mmdvm* "$OUTPUT_DIR/" 2>/dev/null || true

# 4. Pack binaries, libraries, and configs into a single archive
echo "[5/5] Packing /opt/wpsd/{bin,lib,etc} into $OUTPUT_DIR/$ARCHIVE_NAME..."
tar -czf "$OUTPUT_DIR/$ARCHIVE_NAME"     /opt/wpsd/bin/MMDVM-Host     /opt/wpsd/bin/MMDVM-Display     /opt/wpsd/lib/     /opt/wpsd/etc/

echo ""
echo "=================================================================="
echo " SUCCESS! Archive created at: $OUTPUT_DIR/$ARCHIVE_NAME"
echo "=================================================================="
echo "Next steps:"
echo "  1. From your Windows/Mac/Linux PC terminal, download the archive:"
echo "     scp wpsd@<PI_IP>:~/$ARCHIVE_NAME ."
echo "  2. Shut down WPSD Palisade: sudo poweroff"
echo "  3. Swap to your ASL3 SD card, boot up, and upload the archive:"
echo "     scp $ARCHIVE_NAME <ASL3_USER>@<PI_IP>:~/"
echo "  4. Run Script 2 (02_install_asl3_mmdvm_hat.sh) on your ASL3 Pi."
echo "=================================================================="
