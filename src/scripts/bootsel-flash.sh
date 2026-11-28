#!/usr/bin/env bash

MCU=$1
FIRMWARE=$2
FLASH_DEVICE=$3

if [ "$EUID" -ne 0 ]; then
	echo "ERROR: Please run as root"
	exit 1
fi

SCRIPT_DIR=$( cd -- "$( dirname -- "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )
# shellcheck source=src/scripts/common.sh
source "$SCRIPT_DIR/common.sh"

if [ -z "$MCU" ] || [ -z "$FIRMWARE" ] || [ -z "$FLASH_DEVICE" ]; then
	echo "ERROR: Please specify the BOOTSEL device, firmware file, and USB device ID"
	exit 1
fi
if [[ ! "$FLASH_DEVICE" =~ ^[[:xdigit:]]{4}:[[:xdigit:]]{4}$ ]]; then
	echo "ERROR: Invalid USB device ID $FLASH_DEVICE"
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

KLIPPER_FIRMWARE="$KLIPPER_DIR/out/klipper.uf2"
if [ ! -f "$KLIPPER_FIRMWARE" ]; then
	echo "ERROR: Compiled Klipper firmware $KLIPPER_FIRMWARE does not exist"
	exit 1
fi
if ! cmp -s "$FIRMWARE" "$KLIPPER_FIRMWARE"; then
	echo "ERROR: Firmware file $FIRMWARE does not match the compiled Klipper output"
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

if ! make -C "$KLIPPER_DIR" flash "FLASH_DEVICE=$FLASH_DEVICE" NOSUDO=y; then
	echo "ERROR: Klipper's native USB flasher failed"
	exit 1
fi

echo "Flashing successful."
