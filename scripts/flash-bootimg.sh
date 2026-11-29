#!/bin/sh
# flash a UEFI boot image to the R11st boot partition (p21)
set -e
IMG="$1"; MODE="$2"; TARGET="$3"
[ -n "$IMG" ] && [ -n "$MODE" ] && [ -n "$TARGET" ] || {
	echo "usage: $0 <image> twrp <serial> | $0 <image> ssh root@ip"; exit 1; }
case "$MODE" in
twrp)
	adb -s "$TARGET" push "$IMG" /tmp/uefi.img
	adb -s "$TARGET" shell 'dd if=/tmp/uefi.img of=/dev/block/bootdevice/by-name/boot bs=1M conv=fsync; sync'
	;;
ssh)
	scp "$IMG" "$TARGET":/tmp/uefi.img
	ssh "$TARGET" 'dd if=/tmp/uefi.img of=/dev/mmcblk1p21 bs=1M conv=fsync; sync'
	;;
*) echo "mode must be twrp or ssh"; exit 1 ;;
esac
echo "done"
