#!/sbin/sh
# Lenovo TB8703N: append the stock LK signature to the flashed boot image.
# This follows the verified "cat boot.img boot.sig > boot-new.img" layout.
#
# The boot image is already flashed when this action is run. Read only the
# page-aligned Android boot image payload from the boot partition, append the
# stock signature, then write the complete image back.

workdir=/tmp/mkboot
bootdevice=/dev/block/bootdevice/by-name/boot
sig=/boot.sig
partition_size=67108864
page_size_expected=2048

fail()
{
    echo "ERROR: $*"
    exit 1
}

[ -f "$sig" ] || fail "$sig not found"
[ -b "$bootdevice" ] || fail "$bootdevice not found"

DD=$(command -v dd) || fail "dd not available"
OD=$(command -v od) || fail "od not available"
CAT=$(command -v cat) || fail "cat not available"
WC=$(command -v wc) || fail "wc not available"
CMP=$(command -v cmp) || fail "cmp not available"
TR=$(command -v tr) || fail "tr not available"

mkdir -p "$workdir" || fail "cannot create $workdir"

echo "Reading boot image header..."
"$DD" if="$bootdevice" of="$workdir/header" bs=4096 count=1 2>/dev/null ||
    fail "cannot read boot header"

magic=$("$OD" -A n -t x1 -N 8 "$workdir/header" | "$TR" -d ' \n')
[ "$magic" = "414e44524f494421" ] || fail "invalid Android boot image magic"

read_u32()
{
    "$OD" -A n -t u4 -j "$1" -N 4 "$workdir/header" | "$TR" -d ' \n'
}

kernel_size=$(read_u32 8)
ramdisk_size=$(read_u32 16)
second_size=$(read_u32 24)
page_size=$(read_u32 36)
dtb_size=$(read_u32 40)

for value in "$kernel_size" "$ramdisk_size" "$second_size" "$page_size" "$dtb_size"; do
    case "$value" in
        ''|*[!0-9]*) fail "invalid boot header field" ;;
    esac
done

[ "$kernel_size" -gt 0 ] || fail "kernel size is zero"
[ "$page_size" -eq "$page_size_expected" ] ||
    fail "unexpected page size $page_size (expected $page_size_expected)"

pages_for()
{
    echo $((($1 + page_size - 1) / page_size))
}

kernel_pages=$(pages_for "$kernel_size")
ramdisk_pages=$(pages_for "$ramdisk_size")
second_pages=$(pages_for "$second_size")
dtb_pages=$(pages_for "$dtb_size")

# Header page followed by the page-aligned kernel, ramdisk, second and DTB.
image_pages=$((1 + kernel_pages + ramdisk_pages + second_pages + dtb_pages))
image_size=$((image_pages * page_size))

sig_size=$("$WC" -c < "$sig" | "$TR" -d ' \n')
case "$sig_size" in
    ''|*[!0-9]*) fail "cannot determine boot.sig size" ;;
esac
[ "$sig_size" -gt 0 ] || fail "boot.sig is empty"

new_size=$((image_size + sig_size))
[ "$new_size" -le "$partition_size" ] ||
    fail "boot image plus signature exceeds boot partition"

echo "kernel=$kernel_size ramdisk=$ramdisk_size second=$second_size dtb=$dtb_size"
echo "boot image size=$image_size, signature size=$sig_size"

echo "Reading complete boot image..."
"$DD" if="$bootdevice" of="$workdir/boot.img" bs="$page_size" count="$image_pages" 2>/dev/null ||
    fail "cannot read boot image"

read_size=$("$WC" -c < "$workdir/boot.img" | "$TR" -d ' \n')
[ "$read_size" = "$image_size" ] || fail "short boot image read ($read_size/$image_size)"

echo "Appending stock Lenovo signature..."
"$CAT" "$workdir/boot.img" "$sig" > "$workdir/boot-new.img" ||
    fail "cannot create boot-new.img"

new_file_size=$("$WC" -c < "$workdir/boot-new.img" | "$TR" -d ' \n')
[ "$new_file_size" = "$new_size" ] || fail "boot-new.img size mismatch"

echo "Writing complete boot-new.img to $bootdevice..."
"$DD" if="$workdir/boot-new.img" of="$bootdevice" bs=4096 2>/dev/null ||
    fail "failed to write boot-new.img"

sync

echo "Verifying appended signature..."
"$DD" if="$bootdevice" of="$workdir/verify.sig" bs=1 skip="$image_size" count="$sig_size" 2>/dev/null ||
    fail "cannot read back signature"
"$CMP" "$sig" "$workdir/verify.sig" >/dev/null 2>&1 ||
    fail "signature read-back mismatch"

echo "Done. boot-new.img written and signature verified."
exit 0
