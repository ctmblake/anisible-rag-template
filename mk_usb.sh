#!/bin/bash
set -e

# Defaults
TARGET_ISO="olympus-autoinstall.iso"
WORK_DIR="./iso_work"
USER_DATA="user-data"
META_DATA="meta-data"
SOURCE_ISO=""
DEVICE=""

usage() {
    echo "Usage: $0 [-d <device>] [-u <user-data>] [-i <input-iso>] [-m <meta-data>]"
    echo "  -d: Disk device (e.g. /dev/disk4) - Optional: will trigger interactive mode if omitted"
    echo "  -u: Path to user-data file (default: user-data)"
    echo "  -i: Path to input Ubuntu ISO (optional: will look for local copy or download)"
    echo "  -m: Path to meta-data file (default: meta-data)"
    exit 1
}

# Parse Arguments
while getopts "d:u:i:m:h" opt; do
    case $opt in
        d) DEVICE=$OPTARG ;;
        u) USER_DATA=$OPTARG ;;
        i) SOURCE_ISO=$OPTARG ;;
        m) META_DATA=$OPTARG ;;
        h) usage ;;
        *) usage ;;
    esac
done

echo "=== Olympus Master USB Tool ==="

# 1. Validate Files
if [ ! -f "$USER_DATA" ]; then echo "Error: $USER_DATA not found"; exit 1; fi
if [ ! -f "$META_DATA" ]; then echo "Error: $META_DATA not found"; exit 1; fi

# 2. Detect/Download Source ISO
if [ -z "$SOURCE_ISO" ]; then
    SOURCE_ISO=$(find . -maxdepth 1 -name "ubuntu-24.04*-live-server-amd64.iso" -size +2G | head -n 1 | sed 's|./||')
fi

if [ -n "$SOURCE_ISO" ] && [ -f "$SOURCE_ISO" ]; then
    echo "[1/4] Using source ISO: $SOURCE_ISO"
else
    echo "[1/4] No source ISO found. Downloading..."
    SOURCE_ISO="ubuntu-24.04.1-live-server-amd64.iso"
    curl -L --fail -o "$SOURCE_ISO" "https://releases.ubuntu.com/24.04.1/ubuntu-24.04.1-live-server-amd64.iso"
fi

# 3. Check Dependencies
echo "[2/4] Checking dependencies..."
if [[ "$OSTYPE" == "darwin"* ]]; then
    for cmd in 7z xorriso; do
        if ! command -v $cmd &> /dev/null; then
            echo "Installing $cmd via Homebrew..."
            brew install $([[ $cmd == "7z" ]] && echo "p7zip" || echo "xorriso")
        fi
    done
else
    for cmd in 7z xorriso; do
        if ! command -v $cmd &> /dev/null; then
            sudo apt-get update && sudo apt-get install -y p7zip-full xorriso
        fi
    done
fi

# 4. Create Custom ISO
echo "[3/4] Creating custom autoinstall ISO..."
rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR/nocloud"
7z x "$SOURCE_ISO" -o"$WORK_DIR" -y > /dev/null

cp "$USER_DATA" "$WORK_DIR/nocloud/user-data"
cp "$META_DATA" "$WORK_DIR/nocloud/meta-data"
touch "$WORK_DIR/nocloud/vendor-data"

# Update GRUB (OSX/Linux compatible sed)
if [[ "$OSTYPE" == "darwin"* ]]; then
    sed -i '' 's|---|autoinstall ds=nocloud\\\;s=/cdrom/nocloud/ ---|g' "$WORK_DIR/boot/grub/grub.cfg"
    sed -i '' 's/set timeout=30/set timeout=1/g' "$WORK_DIR/boot/grub/grub.cfg"
else
    sed -i 's|---|autoinstall ds=nocloud\\\;s=/cdrom/nocloud/ ---|g' "$WORK_DIR/boot/grub/grub.cfg"
    sed -i 's/set timeout=30/set timeout=1/g' "$WORK_DIR/boot/grub/grub.cfg"
fi

# Repackage - Find boot images (Updated for 24.04.4 paths)
MBR_REL=$(find "$WORK_DIR" -name "1-Boot-NoEmul.img" | sed "s|$WORK_DIR/||" | head -n 1)
EFI_REL=$(find "$WORK_DIR" -name "2-Boot-NoEmul.img" | sed "s|$WORK_DIR/||" | head -n 1)

if [ -z "$MBR_REL" ]; then MBR_REL=$(find "$WORK_DIR" -name "boot_hybrid.img" | sed "s|$WORK_DIR/||" | head -n 1); fi
if [ -z "$EFI_REL" ]; then EFI_REL=$(find "$WORK_DIR" -name "efi.img" | sed "s|$WORK_DIR/||" | head -n 1); fi

if [ -z "$MBR_REL" ] || [ -z "$EFI_REL" ]; then
    echo "Error: Could not find boot files in the extracted ISO."
    exit 1
fi

cd "$WORK_DIR"
xorriso -as mkisofs -r \
  -V 'OLYMBUS_ISO' \
  -o "../$TARGET_ISO" \
  --grub2-mbr "./$MBR_REL" \
  -partition_offset 16 \
  --mbr-force-bootable \
  -append_partition 2 28732ac11ff8d211ba4b00a0c93ec93b "./$EFI_REL" \
  -appended_part_as_gpt \
  -iso_mbr_part_type a2a0d0ebe5b9334487c068b6b72699c7 \
  -c '/boot.catalog' \
  -b '/boot/grub/i386-pc/eltorito.img' \
    -no-emul-boot -boot-load-size 4 -boot-info-table --grub2-boot-info \
  -eltorito-alt-boot \
  -e '--interval:appended_partition_2:all::' \
    -no-emul-boot \
  . > /dev/null
cd ..
echo "Generated $TARGET_ISO"

# 5. Flash to USB
if [ -n "$DEVICE" ]; then
    echo "[4/4] Flashing to $DEVICE..."
    
    # Fix: Safely convert to rdisk without double-prefixing
    if [[ "$OSTYPE" == "darwin"* ]]; then
        # If it starts with /dev/disk, change to /dev/rdisk. If it already has 'r', do nothing.
        RAW_DEVICE=$(echo $DEVICE | sed 's|/dev/disk|/dev/rdisk|')
        diskutil unmountDisk $DEVICE
        echo "Running: sudo dd if=$TARGET_ISO of=$RAW_DEVICE bs=1m status=progress"
        sudo dd if="$TARGET_ISO" of="$RAW_DEVICE" bs=1m status=progress
        diskutil eject $DEVICE
    else
        sudo dd if="$TARGET_ISO" of="$DEVICE" bs=4M status=progress conv=fsync
    fi
    echo "=== Flash Complete! ==="
else
    echo "[4/4] No device specified. Entering interactive mode..."
    if [[ "$OSTYPE" == "darwin"* ]]; then
        ./make_ubuntu_usb_macos.sh
    else
        echo "Please use dd to flash $TARGET_ISO to your USB drive."
    fi
fi
