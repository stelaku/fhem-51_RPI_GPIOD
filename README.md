# 51_RPI_GPIOD

FHEM-Modul zur Steuerung der Raspberry Pi GPIOs über `ioctl` (ab Debian Bookworm bis Trixie).

## Installation & Update in FHEM

**1. Quelle einmalig hinzufügen:**

    update add https://raw.githubusercontent.com/stelaku/fhem-51_RPI_GPIOD/main/controls_51_RPI_GPIOD.txt

**2. Modul herunterladen / aktualisieren:**

    update all https://raw.githubusercontent.com/stelaku/fhem-51_RPI_GPIOD/main/controls_51_RPI_GPIOD.txt

**3. Anschließend FHEM einmal neu starten:**

    shutdown restart
