# 51_RPI_GPIOD

FHEM-Modul zur Steuerung der Raspberry Pi GPIOs über `ioctl` (ab Debian Bookworm bis Trixie).

## Installation & Update in FHEM

Führe folgende Befehle nacheinander in der FHEM-Kommandozeile aus:

    update add https://raw.githubusercontent.com/stelaku/fhem-51_RPI_GPIOD/main/controls_51_RPI_GPIOD.txt
    update all https://raw.githubusercontent.com/stelaku/fhem-51_RPI_GPIOD/main/controls_51_RPI_GPIOD.txt

Anschließend FHEM einmal neu starten:

    shutdown restart
