#!/bin/bash
# Konfiguracja USB gadget (HID joystick) na Steam Decku.
# Uruchom jako root: sudo ./setup_gadget.sh
#
# Wymaga: portu USB-C w trybie "device" (dual-role) i modulu libcomposite.
# Jesli po uruchomieniu nie ma /dev/hidg0 i skrypt wypisze blad przy UDC -
# port USB Decka prawdopodobnie nie wspiera trybu gadget w tym stanie.

set -e

if [ "$EUID" -ne 0 ]; then
    echo "Uruchom jako root (sudo)."
    exit 1
fi

GADGET_DIR=/sys/kernel/config/usb_gadget/padgadget

modprobe libcomposite

if [ -d "$GADGET_DIR" ]; then
    echo "Gadget juz istnieje, czyszcze..."
    echo "" > "$GADGET_DIR/UDC" 2>/dev/null || true
    rm -f "$GADGET_DIR/configs/c.1/hid.usb0" 2>/dev/null || true
    rmdir "$GADGET_DIR/configs/c.1/strings/0x409" 2>/dev/null || true
    rmdir "$GADGET_DIR/configs/c.1" 2>/dev/null || true
    rmdir "$GADGET_DIR/strings/0x409" 2>/dev/null || true
    rmdir "$GADGET_DIR/functions/hid.usb0" 2>/dev/null || true
    rmdir "$GADGET_DIR" 2>/dev/null || true
fi

mkdir -p "$GADGET_DIR"
cd "$GADGET_DIR"

echo 0x1d6b > idVendor    # Linux Foundation
echo 0x0104 > idProduct   # Multifunction Composite Gadget
echo 0x0100 > bcdDevice
echo 0x0200 > bcdUSB

mkdir -p strings/0x409
echo "CD00K001"         > strings/0x409/serialnumber
echo "Cloodowy"         > strings/0x409/manufacturer
echo "Deck Virtual Pad" > strings/0x409/product

mkdir -p configs/c.1/strings/0x409
echo "Config 1: HID" > configs/c.1/strings/0x409/configuration
echo 250             > configs/c.1/MaxPower

mkdir -p functions/hid.usb0
echo 0 > functions/hid.usb0/protocol
echo 0 > functions/hid.usb0/subclass
echo 9 > functions/hid.usb0/report_length

# Deskryptor HID: gamepad (16 przyciskow, hat switch, 2 galki, 2 triggery)
# Layout raportu (9 bajtow):
#   [0-1] buttons bitmask (16 bit)
#   [2]   hat switch (0-7, 8=neutralny)
#   [3]   X  (lewa galka, poziom, int8 -127..127)
#   [4]   Y  (lewa galka, pion,   int8 -127..127)
#   [5]   Z  (prawa galka, poziom, int8 -127..127)
#   [6]   Rz (prawa galka, pion,   int8 -127..127)
#   [7]   Rx (lewy trigger,  uint8 0..255)
#   [8]   Ry (prawy trigger, uint8 0..255)
echo -ne '\x05\x01\x09\x05\xA1\x01\xA1\x00\x05\x09\x19\x01\x29\x10\x15\x00\x25\x01\x75\x01\x95\x10\x81\x02\x05\x01\x09\x39\x15\x00\x25\x07\x35\x00\x46\x3B\x01\x65\x14\x75\x04\x95\x01\x81\x42\x75\x04\x95\x01\x81\x01\x05\x01\x09\x01\xA1\x00\x09\x30\x09\x31\x15\x81\x25\x7F\x75\x08\x95\x02\x81\x02\xC0\x09\x32\x09\x35\x15\x81\x25\x7F\x75\x08\x95\x02\x81\x02\x09\x33\x09\x34\x15\x00\x25\xFF\x75\x08\x95\x02\x81\x02\xC0\xC0' \
    > functions/hid.usb0/report_desc

ln -sf ../../functions/hid.usb0 configs/c.1/hid.usb0

UDC_NAME=$(ls /sys/class/udc 2>/dev/null | head -n 1)
if [ -z "$UDC_NAME" ]; then
    echo "BLAD: brak dostepnego UDC. Port USB Decka prawdopodobnie nie da sie przelaczyc w tryb device."
    exit 1
fi

echo "$UDC_NAME" > UDC
echo "Gadget podpiety pod UDC: $UDC_NAME"
sleep 1
if [ -e /dev/hidg0 ]; then
    echo "OK - /dev/hidg0 istnieje. Mozna odpalac gadget_daemon.py"
else
    echo "UWAGA: /dev/hidg0 sie nie pojawil - cos poszlo nie tak."
fi
