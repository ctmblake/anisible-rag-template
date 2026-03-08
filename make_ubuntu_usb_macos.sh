#!/bin/bash
set -e

# Configuration
TARGET_ISO="olympus-autoinstall.iso"

echo "=== Olympus MacOS USB Flasher ==="

# Check if ISO exists
if [ ! -f "$TARGET_ISO" ]; then
    echo "Error: $TARGET_ISO not found. Please run ./create_iso.sh first."
    exit 1
fi

# 1. Identify USB Drive
echo "[1/4] Listing available disks..."
diskutil list

echo ""
echo "!!! CAUTION !!! Selecting the wrong disk WILL destroy your data."
read -p "Enter the disk number for your USB drive (e.g. 4 for /dev/disk4): " DISK_NUM
TARGET_DISK="/dev/disk$DISK_NUM"
RAW_DISK="/dev/rdisk$DISK_NUM"

# Confirm with the user
echo ""
diskutil info $TARGET_DISK | grep -E "Device Node|Device / Media Name|Total Size"
read -p "Are you ABSOLUTELY SURE you want to overwrite $TARGET_DISK? (y/N): " CONFIRM
if [[ $CONFIRM != "y" ]]; then
    echo "Aborting."
    exit 1
fi

# 2. Unmount Disk
echo "[2/4] Unmounting $TARGET_DISK..."
diskutil unmountDisk $TARGET_DISK

# 3. Flash ISO
echo "[3/4] Flashing $TARGET_ISO to $RAW_DISK (This will take a few minutes)..."
# Use /dev/rdisk for faster raw access and bs=1m for efficiency on macOS
sudo dd if="$TARGET_ISO" of="$RAW_DISK" bs=1m status=progress
sync

# 4. Eject Disk
echo "[4/4] Ejecting $TARGET_DISK..."
diskutil eject $TARGET_DISK

echo "=== Success! ==="
echo "The USB drive is ready. You can now plug it into the Olympus node and boot."
