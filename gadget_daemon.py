#!/usr/bin/env python3
"""
Odczytuje wbudowany kontroler Decka przez pygame i pisze surowe
raporty HID do /dev/hidg0 (utworzonego przez setup_gadget.sh).

Wymaga: uruchomienia jako root/uzytkownik z dostepem do /dev/hidg0
        (sudo chmod 666 /dev/hidg0  albo  sudo python3 gadget_daemon.py)

Instalacja:
    pip install pygame --break-system-packages

Uzycie:
    sudo python3 gadget_daemon.py
"""

import struct
import time
import pygame

HIDG_DEVICE = "/dev/hidg0"
SEND_HZ = 125  # gadget HID moze isc szybciej niz UDP - PC odbiera to jako natywny joystick

# Kolejnosc przyciskow -> bit w bitmasce (0..15)
BUTTON_ORDER = [
    "a", "b", "x", "y", "lb", "rb",
    "back", "start", "guide", "lstick", "rstick",
]

HAT_TO_VALUE = {
    (0, 1): 0, (1, 1): 1, (1, 0): 2, (1, -1): 3,
    (0, -1): 4, (-1, -1): 5, (-1, 0): 6, (-1, 1): 7,
    (0, 0): 8,  # neutralny
}


def clamp(v, lo, hi):
    return max(lo, min(hi, v))


def main():
    pygame.init()
    pygame.joystick.init()

    if pygame.joystick.get_count() == 0:
        print("Nie znaleziono kontrolera. Sprawdz czy Steam nie przechwytuje inputu.")
        return

    joy = pygame.joystick.Joystick(0)
    joy.init()
    print(f"Uzywam kontrolera: {joy.get_name()}")

    try:
        hidg = open(HIDG_DEVICE, "rb+", buffering=0)
    except OSError as ex:
        print(f"Nie moge otworzyc {HIDG_DEVICE}: {ex}")
        print("Uruchom najpierw setup_gadget.sh i sprawdz uprawnienia.")
        return

    interval = 1.0 / SEND_HZ

    try:
        while True:
            pygame.event.pump()

            # Osie analogowe -> int8 (-127..127) / uint8 (0..255) dla triggerow
            def axis(i):
                return joy.get_axis(i) if i < joy.get_numaxes() else 0.0

            lx = int(clamp(axis(0), -1.0, 1.0) * 127)
            ly = int(clamp(axis(1), -1.0, 1.0) * 127)
            rx = int(clamp(axis(2), -1.0, 1.0) * 127)
            ry = int(clamp(axis(3), -1.0, 1.0) * 127)
            lt = int(clamp((axis(4) + 1) / 2 * 255, 0, 255)) if joy.get_numaxes() > 4 else 0
            rt = int(clamp((axis(5) + 1) / 2 * 255, 0, 255)) if joy.get_numaxes() > 5 else 0

            # Przyciski -> bitmaska 16-bit
            buttons = 0
            for i, name in enumerate(BUTTON_ORDER):
                if i < joy.get_numbuttons() and joy.get_button(i):
                    buttons |= (1 << i)

            # Hat / dpad
            hat_val = 8
            if joy.get_numhats() > 0:
                hat_val = HAT_TO_VALUE.get(joy.get_hat(0), 8)

            report = struct.pack(
                "<HBbbbbBB",
                buttons,       # 2 bajty - buttons bitmask
                hat_val,       # 1 bajt  - hat
                lx, ly,        # 2 bajty - lewa galka (int8)
                rx, ry,        # 2 bajty - prawa galka (int8)
                lt, rt,        # 2 bajty - triggery (uint8)
            )

            hidg.write(report)
            time.sleep(interval)
    except KeyboardInterrupt:
        print("Koncze...")
    finally:
        hidg.close()


if __name__ == "__main__":
    main()
