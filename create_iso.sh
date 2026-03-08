#!/bin/bash
set -e

# Configuration
SOURCE_ISO=$(find . -maxdepth 1 -name "ubuntu-24.04*-live-server-amd64.iso" -size +2G | head -n 1 | sed 's|./||')
TARGET_ISO="olympus-autoinstall.iso"
WORK_DIR="./iso_work"
DEFAULT_URL="https://releases.ubuntu.com/24.04.1/ubuntu-24.04.1-live-server-amd64.iso"

echo "=== Olympus Autoinstall ISO Generator (v24.04.4+) ==="

# 1. Install Dependencies
echo "[1/6] Checking dependencies..."
if [[ "$OSTYPE" == "darwin"* ]]; then
    if ! command -v 7z &> /dev/null; then brew install p7zip; fi
    if ! command -v xorriso &> /dev/null; then brew install xorriso; fi
else
    if ! command -v 7z &> /dev/null; then sudo apt-get update && sudo apt-get install -y p7zip-full; fi
    if ! command -v xorriso &> /dev/null; then sudo apt-get install -y xorriso; fi
fi

# 2. Download/Verify ISO
if [ -n "$SOURCE_ISO" ] && [ -f "$SOURCE_ISO" ]; then
    echo "[2/6] Using valid existing ISO: $SOURCE_ISO"
else
    find . -maxdepth 1 -name "ubuntu-24.04*-live-server-amd64.iso" -size -2G -delete || true
    echo "[2/6] No valid ISO found. Downloading Ubuntu 24.04.1 Server ISO..."
    SOURCE_ISO="ubuntu-24.04.1-live-server-amd64.iso"
    curl -L --fail -o "$SOURCE_ISO" "$DEFAULT_URL"
fi

# 3. Extract ISO
echo "[3/6] Extracting ISO contents..."
rm -rf "$WORK_DIR"
mkdir -p "$WORK_DIR"
7z x "$SOURCE_ISO" -o"$WORK_DIR" -y > /dev/null

# 4. Prepare Cloud-Init Data
echo "[4/6] Injecting user-data and meta-data..."
mkdir -p "$WORK_DIR/nocloud"
cp user-data meta-data "$WORK_DIR/nocloud/"
touch "$WORK_DIR/nocloud/vendor-data"

# 5. Modify Boot Loader (GRUB)
echo "[5/6] Updating GRUB configuration..."
if [[ "$OSTYPE" == "darwin"* ]]; then
    sed -i '' 's|---|autoinstall ds=nocloud\\\;s=/cdrom/nocloud/ ---|g' "$WORK_DIR/boot/grub/grub.cfg"
    sed -i '' 's/set timeout=30/set timeout=1/g' "$WORK_DIR/boot/grub/grub.cfg"
else
    sed -i 's|---|autoinstall ds=nocloud\\\;s=/cdrom/nocloud/ ---|g' "$WORK_DIR/boot/grub/grub.cfg"
    sed -i 's/set timeout=30/set timeout=1/g' "$WORK_DIR/boot/grub/grub.cfg"
fi

# 6. Repackage ISO
echo "[6/6] Generating $TARGET_ISO..."

# Find boot image paths RELATIVE to the WORK_DIR for xorriso
MBR_REL=$(find "$WORK_DIR" -name "1-Boot-NoEmul.img" | sed "s|$WORK_DIR/||" | head -n 1)
EFI_REL=$(find "$WORK_DIR" -name "2-Boot-NoEmul.img" | sed "s|$WORK_DIR/||" | head -n 1)

# Fallback for older ISO versions
if [ -z "$MBR_REL" ]; then MBR_REL=$(find "$WORK_DIR" -name "boot_hybrid.img" | sed "s|$WORK_DIR/||" | head -n 1); fi
if [ -z "$EFI_REL" ]; then EFI_REL=$(find "$WORK_DIR" -name "efi.img" | sed "s|$WORK_DIR/||" | head -n 1); fi

if [ -z "$MBR_REL" ] || [ -z "$EFI_REL" ]; then
    echo "Error: Could not find boot files in the extracted ISO."
    exit 1
fi

echo "Found MBR: $MBR_REL"
echo "Found EFI: $EFI_REL"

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
echo "=== Success! Created: $TARGET_ISO ==="
