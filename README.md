# 51_RPI_GPIOD

FHEM-Modul zur direkten Ansteuerung der GPIO-Pins eines Raspberry Pi (Modelle 1 bis 5) über die moderne Linux Character-Device-Schnittstelle (`/dev/gpiochip*` mittels `ioctl`) – voll kompatibel ab Debian Bookworm bis Trixie sowie auf älteren Kerneln.

Das Modul löst die veraltete, ab neueren Linux-Kerneln nicht mehr verfügbare `/sys/class/gpio`-Schnittstelle von `RPI_GPIO` ab und benötigt keinerlei zusätzliche Perl-Bibliotheken aus CPAN.

## Dokumentation & Support

* **FHEMWiki – Modulseite:** [RPI_GPIOD](https://wiki.fhem.de/wiki/RPI_GPIOD)
* **FHEMWiki – Grundlagen & Modulvergleich:** [Raspberry Pi: GPIOs schalten](https://wiki.fhem.de/wiki/Raspberry_Pi:_GPIOs_schalten)
* **FHEMWiki – Vorgängermodul (sysfs):** [RPI_GPIO](https://wiki.fhem.de/wiki/RPI_GPIO)
* **FHEM-Forum:** [Support- und Diskussionsthread im Bereich Einplatinencomputer](https://forum.fhem.de/index.php?topic=146071.msg1373092#msg1373092)


## Funktionsumfang

* **Volle Hardware-Kompatibilität (Raspberry Pi 1 bis 5):** Automatische Erkennung des passenden GPIO-Chips (`/dev/gpiochip4` auf Raspberry Pi 5, `/dev/gpiochip0` auf Raspberry Pi 1–4).
* **Moderne GPIO CDEV v2 API mit v1-Fallback:** Nutzt die aktuelle Linux-Kernel-Schnittstelle (v2) und fällt auf älteren Kerneln (z. B. Buster/Bullseye) automatisch auf die v1-API zurück.
* **Eingänge (`direction = input`):**
  * Sofortige Flankenauswertung per Kernel-Interrupt (`rising`, `falling`, `both`)
  * Hardware- und timerbasierte Taster-Entprellung (`debounce_in_ms`)
  * Erkennung von Doppelklicks (`Dblclick`) und langem Tastendruck (`Longpress`)
  * Automatischer Impulszähler (`Counter`) mit `resetCounter`-Befehl sowie optionaler Umschaltfunktion (`Toggle`)
  * Interne Pull-Up-/Pull-Down-Widerstände (`pud_resistor`) inklusive Fallback über `pinctrl`/`raspi-gpio`/`gpio`
* **Ausgänge (`direction = output`):**
  * Direkte Schaltung mit `on`, `off`, `toggle`, `1`, `0`
  * Vollständige Unterstützung von `SetExtensions` (`on-for-timer`, `off-for-timer`, `blink`, `on-till`, `intervals`, ...)
  * Konfigurierbares Startverhalten (`restoreOnStartup`) sowie sicheres Ausschalten beim Beenden von FHEM unter Berücksichtigung von `active_low`

## Voraussetzungen

Der Systembenutzer `fhem` muss Mitglied der Gruppe `gpio` sein (auf Raspberry Pi OS meist bereits standardmäßig eingerichtet):

```bash
sudo usermod -aG gpio fhem
```

Anschließend ist einmalig ein Neustart FHEM bzw. des Systems erforderlich.

## Installation & Update in FHEM

Füge das Repository einmalig über die FHEM-Kommandozeile hinzu, lade das Modul herunter und starte FHEM anschließend neu:

**1. Quelle einmalig hinzufügen:**

```text
update add https://raw.githubusercontent.com/stelaku/fhem-51_RPI_GPIOD/main/controls_51_RPI_GPIOD.txt
```

**2. Modul herunterladen / aktualisieren:**

```text
update all https://raw.githubusercontent.com/stelaku/fhem-51_RPI_GPIOD/main/controls_51_RPI_GPIOD.txt
```

**3. Anschließend FHEM einmal neu starten:**

```text
shutdown restart
```

## Schnellstart / Beispiele

```text
# Taster an BCM GPIO 17 mit internem Pull-Up gegen GND
define Taster_Wohnzimmer RPI_GPIOD 17
attr Taster_Wohnzimmer pud_resistor up
attr Taster_Wohnzimmer active_low yes
attr Taster_Wohnzimmer doubleclick_in_ms 400
attr Taster_Wohnzimmer longpressinterval 1.5

# Low-Active-Relais an BCM GPIO 22 als Ausgang
define Relais_Licht RPI_GPIOD 22
attr Relais_Licht direction output
attr Relais_Licht active_low yes
attr Relais_Licht restoreOnStartup off
```
