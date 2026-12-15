#!/sbin/sh
# Ported from HighwayStar/android_device_lenovo_TB8703 (lineage-16.0),
# original by puppet13th@xda and highwaystar_ru@xda.
#
# Writes the stock Lenovo boot.sig back into the boot partition so that the
# LK signature check passes after the boot image has been replaced.
#
# Usage: sh /system/bin/fix_boot_sign.sh
#
# Lives in system/bin rather than sbin: mkbootfs runs fs_config() on the
# ramdisk, and only bin/*, system/bin/* and vendor/bin/* are forced to 0755.
# A script under sbin/ lands in the image as 0644, so running it directly
# fails with EACCES and the GUI reports "process ended with ERROR: 126".

workdir=/tmp/mkboot
bootdevice=/dev/block/bootdevice/by-name/boot
sig=/boot.sig

if [ ! -f "$sig" ]; then
    echo "ERROR: $sig not found"
    exit 1
fi

if [ ! -b "$bootdevice" ]; then
    echo "ERROR: $bootdevice not found"
    exit 1
fi

OD=$(command -v od)
if [ -z "$OD" ]; then
    echo "ERROR: no od available"
    exit 1
fi

DD=$(command -v dd)
SED=$(command -v sed)
if [ -z "$DD" ] || [ -z "$SED" ]; then
    echo "ERROR: dd or sed missing"
    exit 1
fi

mkdir -p $workdir || exit 1
cd $workdir || exit 1

echo "Reading boot partition header..."
$DD if=$bootdevice of=boot.img bs=4096 count=1 2>/dev/null || exit 1

# boot image header v0 field offsets. -t u4 is POSIX, so it works with
# toybox od (the only one TWRP 12.1 ships) as well as GNU and busybox od.
size4d() { $OD -A n -t u4 -j $1 -N 4 boot.img | $SED 's/ //g'; }

kernel_size=$(size4d 8)
ramdisk_size=$(size4d 16)
second_size=$(size4d 24)
page_size=$(size4d 36)
dtb_size=$(size4d 40)

echo "page_size=$page_size kernel=$kernel_size ramdisk=$ramdisk_size second=$second_size dtb=$dtb_size"

case "$page_size" in
    512|1024|2048|4096|8192|16384|32768|65536) ;;
    *)
        echo "ERROR: unexpected page size ($page_size), refusing to write"
        exit 1
        ;;
esac

k_count=$(((kernel_size + page_size - 1) / page_size))
r_count=$(((ramdisk_size + page_size - 1) / page_size))
s_count=$(((second_size + page_size - 1) / page_size))
d_count=$(((dtb_size + page_size - 1) / page_size))

# kernel starts right after the header page
k_offset=1
r_offset=$((k_offset + k_count))
s_offset=$((r_offset + r_count))
d_offset=$((s_offset + s_count))

# The original script wrote at the second stage offset and ignored the dtb,
# which overwrites the dtb on images that carry one. Keep the same position
# when dtb_size is 0 and skip past the dtb otherwise.
sig_page=$d_offset
if [ "$d_count" -gt 0 ]; then
    sig_page=$((d_offset + d_count))
fi

echo "writing boot.sig at page $sig_page (byte $((sig_page * page_size)))"
$DD if=$sig of=$bootdevice bs=$page_size seek=$sig_page 2>/dev/null || {
    echo "ERROR: failed to write boot.sig"
    exit 1
}

sync
echo "Done. boot.sig written to $bootdevice at byte $((sig_page * page_size))"
$DD if=$bootdevice bs=$page_size skip=$sig_page count=1 2>/dev/null | $OD -A n -t x1 -N 4 | $SED 's/^ /read back:/'
