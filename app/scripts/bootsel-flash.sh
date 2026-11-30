#!/usr/bin/env bash

MCU=$1
FIRMWARE=$2

if [ "$EUID" -ne 0 ]; then
	echo "ERROR: Please run as root"
	exit 1
fi

SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
# shellcheck source=../configuration/scripts/ratos-common.sh
source "$SCRIPT_DIR/common.sh"

if [ -z "$MCU" ] || [ -z "$FIRMWARE" ]; then
	echo "ERROR: Please specify the BOOTSEL storage device and firmware file"
	exit 1
fi
if [ ! -e "$MCU" ]; then
	echo "ERROR: MCU device $MCU does not exist"
	exit 1
fi
if [ ! -f "$FIRMWARE" ]; then
	echo "ERROR: Firmware file $FIRMWARE does not exist"
	exit 1
fi

MCU_DEVICE=$(readlink -f "$MCU")
if [ -z "$MCU_DEVICE" ]; then
	echo "ERROR: Could not resolve MCU device $MCU"
	exit 1
fi

klipper_was_running=false
if command -v service >/dev/null 2>&1 && service klipper status >/dev/null 2>&1; then
	service klipper stop || exit 1
	klipper_was_running=true
else
	echo "Klipper service is not running; continuing with BOOTSEL flashing."
fi
restore_klipper() {
	if [ "$klipper_was_running" = true ]; then
		service klipper start
	fi
}
trap restore_klipper EXIT
mounted_device=""
mountpoint=""

mounted_device=$MCU_DEVICE
if ! udisksctl mount -b "$mounted_device" -o sync; then
	echo "ERROR: Could not mount the BOOTSEL storage device"
	exit 1
fi
mountpoint=$(findmnt -rn -S "$mounted_device" -o TARGET | head -n 1)
if [ -z "$mountpoint" ]; then
	echo "ERROR: Could not find the BOOTSEL storage mount point"
	udisksctl unmount -b "$mounted_device" || true
	exit 1
fi

if ! cp "$FIRMWARE" "$mountpoint/"; then
	echo "ERROR: Could not copy firmware to BOOTSEL storage"
	udisksctl unmount -b "$mounted_device" || true
	exit 1
fi

sync
udisksctl unmount -b "$mounted_device" || {
	echo "ERROR: Could not safely unmount BOOTSEL storage"
	exit 1
}
echo "Flashing successful."
