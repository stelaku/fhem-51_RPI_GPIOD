# 51_RPI_GPIOD

FHEM-Modul zur Steuerung der Raspberry Pi GPIOs über `ioctl` (ab Debian Bookworm bis Trixie).

## Installation & Update in FHEM

Führe folgende Befehle nacheinander in der FHEM-Kommandozeile aus:

    update add https://githubusercontent.com
    update all https://githubusercontent.com

Anschließend FHEM einmal neu starten:

    shutdown restart
