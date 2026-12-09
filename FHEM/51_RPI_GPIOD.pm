# --- TEIL 1 / 12 ---
##############################################################################
# $Id: 51_RPI_GPIOD.pm 1029 2026-12-09 15:45:00Z Stelaku_und_Google_KI $
# 51_RPI_GPIOD.pm
##############################################################################
# FHEM Module for Raspberry Pi 1-5 GPIO control via Linux Character Device
# (gpiochip ioctl v2 API with automatic v1 fallback & timer debouncing).
#
# define <name> RPI_GPIOD <Pin> [/dev/gpiochipX]
# where <Pin> is one of RPi's BCM GPIO numbers
#
# This module is not an official part of FHEM.
#
# FHEM is free software: you can redistribute it and/or modify
# it under the terms of the GNU General Public License as published by
# the Free Software Foundation, either version 2 of the License, or
# (at your option) any later version.
#
# FHEM is distributed in the hope that it will be useful,
# but WITHOUT ANY WARRANTY; without even the implied warranty of
# MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
# GNU General Public License for more details.
#
# You should have received a copy of the GNU General Public License
# along with FHEM.  If not, see <http://gnu.org>.
##############################################################################

# Changelog
#
# 1.9.4 - 2026-12-09 - Fix in ShutdownFn: Ausgaenge beim Beenden logisch auf
#                      'off' schalten (beruecksichtigt active_low=yes -> HIGH,
#                      statt Low-Active-Relais durch physisch LOW einzuschalten)
# 1.9.3 - 2026-12-08 - Automatischer Fallback fuer pud_resistor (up/down/off) ueber
#                      raspi-gpio/pinctrl/gpio auf aelteren Kerneln (z.B. Buster)
# 1.9.2 - 2026-12-06 - Reading 'Pinlevel' high/low fuer Kompatibilitaet zu
#                      51_RPI_GPIO.pm hinzugefuegt inkl. Whitelist & Commandref
# 1.9.1 - 2026-12-06 - ShutdownFn & SIGTERM-Handler: Zieht alle Ausgaenge
#                      beim Beenden/Stoppen von FHEM auf physisch LOW (0);
#                      restoreOnStartup auf [off|on|last] (Standard: off)
#                      umgestellt und Commandref-Tabelle ergaenzt
# 1.9.0 - 2026-12-04 - Anpassung an offizielle FHEM SVN Guidelines:
#                      Umbenennung auf 51_RPI_GPIOD.pm, $Id$-Tag, ShutdownFn,
#                      Verzicht auf Manipulation von %attr in Define/Notify/Attr,
#                      sauberes GetFn/SetFn Handling fuer '?'
# 1.8.7 - 2026-12-01 - Schutz fuer benutzerdefinierte userReadings in der
#                      Reading-Whitelist ergaenzt & Commandref aktualisiert
# 1.8.6 - 2026-12-01 - Dynamische Reading-Whitelist (RPI_GPIOD_CleanupReadings)
#                      eingefuehrt, um nicht benoetigte Readings je nach
#                      direction/Attributen automatisch zu entfernen
# 1.8.5 - 2026-12-01 - Zentrale Konstanten fuer alle Attribut-Standardwerte
#                      (DEFAULT_*) am Modulanfang eingefuehrt
# 1.8.4 - 2026-12-01 - Attributliste waehrend fhem.cfg-Start vollstaendig halten
# 1.8.3 - 2026-12-01 - Start-Reihenfolge fuer Attributliste beim Laden korrigiert
# 1.8.2 - 2026-12-01 - 4-Byte Alignment-Padding in BuildV2Struct fuer aarch64
# 1.8.1 - 2026-12-01 - API_MODE als sichtbares Internal ($hash->{API_MODE})
# 1.8.0 - 2026-12-01 - Readings umbenannt in Dblclick, Longpress, Counter und Toggle
#                      (inkl. automatischer Migration alter Readings & Commandref)
# 1.7.0 - 2026-11-30 - Neuer Set-Befehl 'resetCounter' zum Zuruecksetzen von 'counter'
#                      auf 0 bei Eingaengen (inkl. Commandref-Ergaenzung)
# 1.6.4 - 2026-11-30 - Vollstaendige Konsolidierung & Inline-Attribut-Hilfetexte
# 1.6.3 - 2026-11-30 - FHEMWEB Inline-Hilfetexte (id="RPI_GPIOD-attr-...") aktiviert
# 1.6.2 - 2026-11-30 - Commandref-Kopfzeile & Maintainer-Hinweis
# 1.6.1 - 2026-11-30 - Hinweis auf Google KI & FHEM-Forum Einplatinencomputer ergaenzt
# 1.6.0 - 2026-11-30 - FHEM Commandref-Dokumentation (html & html_DE) hinzugefuegt
# 1.5.0 - 2026-11-30 - Dynamische Attributliste (setDevAttrList) fuer Ausgaenge/Eingaenge
# 1.4.3 - 2026-11-30 - Reading 'value' entfernt, 'get <name> state' ohne Popup
# 1.4.2 - 2026-11-30 - Array-Indizes in Define/Get korrigiert
# 1.4.1 - 2026-11-30 - Reading 'Toggle' auf kleingeschriebenes 'toggle' umgestellt
# 1.4.0 - 2026-11-30 - Internals aufgeraeumt & Reading 'counter' hinzugefuegt
# 1.3.5 - 2026-11-30 - get ohne FHEMWEB-Popup (return undef)
# 1.3.4 - 2026-11-30 - set-Zeile bei Eingaengen in FHEMWEB ausgeblendet (return "")
# 1.3.3 - 2026-11-30 - Timer-basierte Taster-Entprellung (RPI_GPIOD_DebounceTimer)
# 1.3.2 - 2026-11-30 - Prototypen-Fix in RPI_GPIOD_RequestV1 (7 Parameter)
# 1.3.1 - 2026-11-30 - Byte-Offset fuer fd in struct gpioevent_request auf 44 korrigiert
# 1.3.0 - 2026-11-30 - Prototyp-Fix fuer RPI_GPIOD_BuildV2Struct (4 Parameter)
# 1.2.9 - 2026-11-30 - Nur-Lese-Kapselung (<&=) fuer v1_event File-Deskriptoren
# 1.2.8 - 2026-11-30 - Perl 5.40 64-Bit Sign-Extension-Fix & GPIO CDEV v1 Fallback
# 1.2.7 - 2026-11-30 - SetExtensions (on-for-timer, blink, on-till, etc.) integriert
# 1.2.0 - 2026-11-30 - poll_interval, toggletostate, restoreOnStartup & disable ergaenzt
# 1.1.0 - 2026-11-30 - interrupt, pud_resistor, doubleclick_in_ms & longpressinterval
# 1.0.1 - 2026-11-30 - Entwickler-Tag auf 'Google KI' gesetzt
# 1.0.0 - 2026-11-30 - Initiale Version
##############################################################################

package main;

use strict;
use warnings;
use POSIX;
use Fcntl;
use Time::HiRes qw(gettimeofday);
use SetExtensions;

my $VERSION = "1.9.4";

# Zentrale Standardwerte (Defaults) fuer Attribute
use constant {
    DEFAULT_DIRECTION           => "input",
    DEFAULT_ACTIVE_LOW          => "no",
    DEFAULT_DEBOUNCE_IN_MS      => 30,
    DEFAULT_INTERRUPT           => "both",
    DEFAULT_PUD_RESISTOR        => "off",
    DEFAULT_DOUBLECLICK_IN_MS   => 0,
    DEFAULT_LONGPRESSINTERVAL   => 1,
    DEFAULT_POLL_INTERVAL       => 0,
    DEFAULT_TOGGLETOSTATE       => "no",
    DEFAULT_RESTORE_ON_STARTUP  => "off",
};
# --- TEIL 2 / 12 ---
# Linux GPIO v2 & v1 ioctl Konstanten
use constant {
    # v2 API
    GPIO_V2_GET_LINE_IOCTL              => 0xC250B407,
    GPIO_V2_LINE_SET_VALUES_IOCTL       => 0xC010B40F,
    GPIO_V2_LINE_GET_VALUES_IOCTL       => 0xC010B40E,

    GPIO_V2_LINE_FLAG_ACTIVE_LOW        => (1 << 1),
    GPIO_V2_LINE_FLAG_INPUT             => (1 << 2),
    GPIO_V2_LINE_FLAG_OUTPUT            => (1 << 3),
    GPIO_V2_LINE_FLAG_EDGE_RISING       => (1 << 4),
    GPIO_V2_LINE_FLAG_EDGE_FALLING      => (1 << 5),
    GPIO_V2_LINE_FLAG_BIAS_PULL_UP      => (1 << 8),
    GPIO_V2_LINE_FLAG_BIAS_PULL_DOWN    => (1 << 9),

    GPIO_V2_LINE_ATTR_ID_DEBOUNCE       => 3,
    GPIO_V2_LINE_EVENT_RISING_EDGE      => 1,
    GPIO_V2_LINE_EVENT_FALLING_EDGE     => 2,

    # v1 API (Fallback)
    GPIO_GET_LINEHANDLE_IOCTL           => 0xC16CB403,
    GPIO_GET_LINEEVENT_IOCTL            => 0xC030B404,
    GPIOHANDLE_GET_LINE_VALUES_IOCTL    => 0xC040B408,
    GPIOHANDLE_SET_LINE_VALUES_IOCTL    => 0xC040B409,

    GPIOHANDLE_REQUEST_INPUT            => (1 << 0),
    GPIOHANDLE_REQUEST_OUTPUT           => (1 << 1),
    GPIOHANDLE_REQUEST_ACTIVE_LOW       => (1 << 2),
    GPIOHANDLE_REQUEST_BIAS_PULL_UP     => (1 << 5),
    GPIOHANDLE_REQUEST_BIAS_PULL_DOWN   => (1 << 6),

    GPIOEVENT_REQUEST_RISING_EDGE       => (1 << 0),
    GPIOEVENT_REQUEST_FALLING_EDGE      => (1 << 1),
    GPIOEVENT_REQUEST_BOTH_EDGES        => ((1 << 0) | (1 << 1)),

    GPIOEVENT_EVENT_RISING_EDGE         => 0x01,
    GPIOEVENT_EVENT_FALLING_EDGE        => 0x02,
};

# Verhindert 64-Bit Sign-Extension bei ioctl-Konstanten in Perl >= 5.36
sub RPI_GPIOD_IoctlCmd($) {
    return unpack("L", pack("L", $_[0]));
}

###############################################################################
# FHEM Modul Initialisierung
###############################################################################
sub RPI_GPIOD_Initialize($) {
    my ($hash) = @_;

    $hash->{DefFn}      = "RPI_GPIOD_Define";
    $hash->{UndefFn}    = "RPI_GPIOD_Undef";
    $hash->{ShutdownFn} = "RPI_GPIOD_Shutdown";
    $hash->{SetFn}      = "RPI_GPIOD_Set";
    $hash->{GetFn}      = "RPI_GPIOD_Get";
    $hash->{AttrFn}     = "RPI_GPIOD_Attr";
    $hash->{ReadFn}     = "RPI_GPIOD_Read";
    $hash->{NotifyFn}   = "RPI_GPIOD_Notify";

    if (!$main::RPI_GPIOD_TERM_HOOKED) {
        $main::RPI_GPIOD_TERM_HOOKED = 1;
        my $prev_term = $SIG{TERM};
        $SIG{TERM} = sub {
            foreach my $d (keys %defs) {
                RPI_GPIOD_Shutdown($defs{$d})
                    if (defined($defs{$d}{TYPE}) && $defs{$d}{TYPE} eq "RPI_GPIOD");
            }
            if (ref($prev_term) eq "CODE") {
                $prev_term->(@_);
            } else {
                exit(0);
            }
        };
    }

    $hash->{AttrList}   = "active_low:yes,no " .
                          "debounce_in_ms " .
                          "direction:input,output " .
                          "interrupt:none,falling,rising,both " .
                          "pud_resistor:off,up,down " .
                          "doubleclick_in_ms " .
                          "longpressinterval " .
                          "poll_interval " .
                          "toggletostate:yes,no " .
                          "restoreOnStartup:off,on,last " .
                          "disable:0,1 " .
                          $readingFnAttributes;
}
# --- TEIL 3 / 12 ---
###############################################################################
# Dynamische Attributliste je nach direction (input vs output)
###############################################################################
sub RPI_GPIOD_UpdateAttrList($;$) {
    my ($hash, $dir_override) = @_;
    my $name = $hash->{NAME};
    my $dir  = $dir_override // AttrVal($name, "direction", DEFAULT_DIRECTION);

    my $list;
    if ($dir eq "output") {
        $list = "active_low:yes,no " .
                "direction:input,output " .
                "restoreOnStartup:off,on,last " .
                "disable:0,1 " .
                $readingFnAttributes;
    } else {
        $list = "active_low:yes,no " .
                "debounce_in_ms " .
                "direction:input,output " .
                "interrupt:none,falling,rising,both " .
                "pud_resistor:off,up,down " .
                "doubleclick_in_ms " .
                "longpressinterval " .
                "poll_interval " .
                "toggletostate:yes,no " .
                "disable:0,1 " .
                $readingFnAttributes;
    }

    setDevAttrList($name, $list) if (defined(&setDevAttrList));
}

###############################################################################
# Define: define <name> RPI_GPIOD <gpio_num> [chip]
###############################################################################
sub RPI_GPIOD_Define($$) {
    my ($hash, $def) = @_;
    my @a = split("[ \t][ \t]*", $def);

    return "Usage: define <name> RPI_GPIOD <gpio_number> [/dev/gpiochipX]" if (@a < 3 || @a > 4);

    my $name = $a[0];
    my $pin  = $a[2];
    return "GPIO number must be numeric" if ($pin !~ /^\d+$/);

    my $chip = $a[3] // RPI_GPIOD_DetectChip();
    return "Invalid gpiochip device path" if ($chip !~ m|^/dev/gpiochip\d+$|);

    $hash->{DEF}       = defined($a[3]) ? "$pin $chip" : "$pin";
    $hash->{VERSION}   = $VERSION;
    $hash->{PIN}       = $pin;
    $hash->{CHIP}      = $chip;
    $hash->{NOTIFYDEV} = "global";

    if ($init_done) {
        RPI_GPIOD_UpdateAttrList($hash);
        my $err = RPI_GPIOD_SetupLine($hash);
        return $err if ($err);
    }

    return undef;
}

###############################################################################
# NotifyFn
###############################################################################
sub RPI_GPIOD_Notify($$) {
    my ($hash, $dev) = @_;
    return if ($dev->{NAME} ne "global");
    return if (!grep(m/^INITIALIZED|REREADCFG$/, @{$dev->{CHANGED}}));

    RPI_GPIOD_SetupLine($hash);
    return undef;
}

###############################################################################
# Automatische Erkennung des Haupt-GPIO-Chips (Pi 1-4 vs Pi 5)
###############################################################################
sub RPI_GPIOD_DetectChip() {
    if (-r "/proc/device-tree/model") {
        if (open(my $fh, "<", "/proc/device-tree/model")) {
            my $model = <$fh>;
            close($fh);
            if ($model && $model =~ /Raspberry Pi 5/ && -e "/dev/gpiochip4") {
                return "/dev/gpiochip4";
            }
        }
    }
    return "/dev/gpiochip0";
}
# --- TEIL 4 / 12 ---
###############################################################################
# Undef, Shutdown & CloseLine
###############################################################################
sub RPI_GPIOD_Undef($$) {
    my ($hash, $name) = @_;
    SetExtensionsCancel($hash);
    RPI_GPIOD_CloseLine($hash);
    return undef;
}

sub RPI_GPIOD_Shutdown($) {
    my ($hash) = @_;
    my $name       = $hash->{NAME};
    my $dir        = AttrVal($name, "direction", DEFAULT_DIRECTION);
    my $active_low = AttrVal($name, "active_low", DEFAULT_ACTIVE_LOW);
    my $pin        = $hash->{PIN};

    # 1. Ueber das aktive Handle logisch auf 'off' (0) schalten,
    # ohne das Reading 'state' zu veraendern (fuer restoreOnStartup=last).
    # Bei active_low=yes bedeutet logisch 'off' physisch HIGH (1)!
    if ($dir eq "output" && defined($hash->{LINE_FH}) && !IsDisabled($name)) {
        my $fh       = $hash->{LINE_FH};
        my $api_mode = $hash->{API_MODE} // "v2";

        if ($api_mode eq "v2") {
            my $val_struct = pack("QQ", 0, 1);
            ioctl($fh, RPI_GPIOD_IoctlCmd(GPIO_V2_LINE_SET_VALUES_IOCTL), $val_struct);
        } else {
            my $val_struct = pack("C", 0) . ("\0" x 63);
            ioctl($fh, RPI_GPIOD_IoctlCmd(GPIOHANDLE_SET_LINE_VALUES_IOCTL), $val_struct);
        }
    }

    RPI_GPIOD_CloseLine($hash);

    # 2. Pin nach Freigabe der cdev-Line im sicheren Ruhezustand (logisch 'off') halten:
    # active_low=no  -> OUTPUT LOW  (dl)
    # active_low=yes -> OUTPUT HIGH (dh), damit Low-Active-Relais ausgeschaltet bleiben!
    if ($dir eq "output" && !IsDisabled($name)) {
        my $drive_level = ($active_low eq "yes") ? "dh" : "dl";
        if (-x "/usr/bin/pinctrl") {
            system("/usr/bin/pinctrl", "set", $pin, "op", $drive_level);
        } elsif (-x "/usr/bin/raspi-gpio") {
            system("/usr/bin/raspi-gpio", "set", $pin, "op", $drive_level);
        }
    }

    return undef;
}

sub RPI_GPIOD_CloseLine($) {
    my ($hash) = @_;
    my $name = $hash->{NAME};

    RemoveInternalTimer($hash, "RPI_GPIOD_LongpressTimer");
    RemoveInternalTimer($hash, "RPI_GPIOD_DoubleclickTimeout");
    RemoveInternalTimer($hash, "RPI_GPIOD_PollTimer");
    RemoveInternalTimer($hash, "RPI_GPIOD_DebounceTimer");
    delete $hash->{HELPER}{WAIT_DOUBLECLICK};
    delete $hash->{HELPER}{LONGPRESS_ACTIVE};
    delete $hash->{HELPER}{STABLE_VAL};

    delete $selectlist{$name};

    if (defined($hash->{LINE_FH})) {
        close($hash->{LINE_FH});
        delete $hash->{LINE_FH};
        delete $hash->{FD};
    }
}

###############################################################################
# Hilfsfunktion: v2 Request-Struktur bauen (4 Parameter, 592 Bytes fuer aarch64)
###############################################################################
sub RPI_GPIOD_BuildV2Struct($$$$) {
    my ($pin, $consumer, $flags, $debounce_ms) = @_;

    my @offsets = ($pin, (0) x 63);
    my $num_attrs = 0;
    my $attrs_bin = "";

    if ($debounce_ms > 0) {
        $num_attrs = 1;
        my $debounce_us = $debounce_ms * 1000;
        my $mask = 1;
        $attrs_bin .= pack("LLQQ", GPIO_V2_LINE_ATTR_ID_DEBOUNCE, 0, $debounce_us, $mask);
    }
    $attrs_bin .= "\0" x (240 - length($attrs_bin));

    my $config_bin = pack("QL6", $flags, $num_attrs, 0, 0, 0, 0, 0) . $attrs_bin;

    return pack("L64", @offsets) .
           pack("a32", $consumer) .
           $config_bin .
           pack("LLL5l", 1, 16, 0, 0, 0, 0, 0, -1);
}
# --- TEIL 5 / 12 ---
###############################################################################
# Hilfsfunktion: v1 API Fallback (7 Parameter)
###############################################################################
sub RPI_GPIOD_RequestV1($$$$$$$) {
    my ($chip_fh, $pin, $consumer, $dir, $active_low, $interrupt, $pud) = @_;

    my $hflags = ($dir eq "output") ? GPIOHANDLE_REQUEST_OUTPUT : GPIOHANDLE_REQUEST_INPUT;
    $hflags |= GPIOHANDLE_REQUEST_ACTIVE_LOW if ($active_low eq "yes");

    if ($pud eq "up") {
        $hflags |= GPIOHANDLE_REQUEST_BIAS_PULL_UP;
    } elsif ($pud eq "down") {
        $hflags |= GPIOHANDLE_REQUEST_BIAS_PULL_DOWN;
    }

    my $bias_rejected = 0;

    if ($dir eq "input" && $interrupt ne "none") {
        my $eflags = 0;
        $eflags = GPIOEVENT_REQUEST_RISING_EDGE  if ($interrupt eq "rising");
        $eflags = GPIOEVENT_REQUEST_FALLING_EDGE if ($interrupt eq "falling");
        $eflags = GPIOEVENT_REQUEST_BOTH_EDGES   if ($interrupt eq "both");

        my $ev_req = pack("LLLa32l", $pin, $hflags, $eflags, $consumer, -1);
        my $ret = ioctl($chip_fh, RPI_GPIOD_IoctlCmd(GPIO_GET_LINEEVENT_IOCTL), $ev_req);

        if (!$ret && $pud ne "off") {
            $hflags &= ~(GPIOHANDLE_REQUEST_BIAS_PULL_UP | GPIOHANDLE_REQUEST_BIAS_PULL_DOWN);
            $ev_req = pack("LLLa32l", $pin, $hflags, $eflags, $consumer, -1);
            $ret = ioctl($chip_fh, RPI_GPIOD_IoctlCmd(GPIO_GET_LINEEVENT_IOCTL), $ev_req);
            $bias_rejected = 1 if ($ret);
        }

        if ($ret) {
            my $fd = unpack("l", substr($ev_req, 44, 4));
            return ($fd, "v1_event", undef, $bias_rejected) if ($fd >= 0);
        }
        return (-1, undef, "v1 GPIO_GET_LINEEVENT_IOCTL failed: $!", 0);
    } else {
        my @offsets = ($pin, (0) x 63);
        my $req = pack("L64", @offsets) .
                  pack("L", $hflags) .
                  ("\0" x 64) .
                  pack("a32", $consumer) .
                  pack("Ll", 1, -1);

        my $ret = ioctl($chip_fh, RPI_GPIOD_IoctlCmd(GPIO_GET_LINEHANDLE_IOCTL), $req);
        if (!$ret && $pud ne "off") {
            $hflags &= ~(GPIOHANDLE_REQUEST_BIAS_PULL_UP | GPIOHANDLE_REQUEST_BIAS_PULL_DOWN);
            $req = pack("L64", @offsets) .
                   pack("L", $hflags) .
                   ("\0" x 64) .
                   pack("a32", $consumer) .
                   pack("Ll", 1, -1);
            $ret = ioctl($chip_fh, RPI_GPIOD_IoctlCmd(GPIO_GET_LINEHANDLE_IOCTL), $req);
            $bias_rejected = 1 if ($ret);
        }

        if ($ret) {
            my $fd = unpack("l", substr($req, -4, 4));
            return ($fd, "v1_handle", undef, $bias_rejected) if ($fd >= 0);
        }
        return (-1, undef, "v1 GPIO_GET_LINEHANDLE_IOCTL failed: $!", 0);
    }
}

###############################################################################
# Bereinigt nicht benoetigte Readings anhand einer dynamischen Whitelist
# (inkl. automatischem Schutz fuer benutzerdefinierte userReadings)
###############################################################################
sub RPI_GPIOD_CleanupReadings($;$) {
    my ($hash, $override) = @_;
    my $name = $hash->{NAME};
    $override //= {};

    my $get_cfg = sub {
        my ($k, $def) = @_;
        return (exists($override->{$k}) && defined($override->{$k}))
               ? $override->{$k}
               : (exists($override->{$k}) ? $def : AttrVal($name, $k, $def));
    };

    my $dir = $get_cfg->("direction", DEFAULT_DIRECTION);

    my %allowed = (
        state    => 1,
        Pinlevel => 1,
    );

    if ($dir eq "input") {
        my $interrupt = $get_cfg->("interrupt", DEFAULT_INTERRUPT);
        my $dc_window = $get_cfg->("doubleclick_in_ms", DEFAULT_DOUBLECLICK_IN_MS);
        my $toggle    = $get_cfg->("toggletostate", DEFAULT_TOGGLETOSTATE);

        if ($interrupt ne "none") {
            $allowed{edge}      = 1;
            $allowed{Counter}   = 1;
            $allowed{Longpress} = 1;
            $allowed{Dblclick}  = 1 if ($dc_window > 0);
            $allowed{Toggle}    = 1 if ($toggle eq "yes");
        }
    }

    my $ur = $get_cfg->("userReadings", "");
    if ($ur ne "") {
        my $ur_clean = $ur;
        $ur_clean =~ s/\{(?:[^{}]++|(?R))*\}/ /g;
        foreach my $entry (split(/\s*,\s*/, $ur_clean)) {
            if ($entry =~ /^\s*([A-Za-z0-9._-]+)\s*:/) {
                $allowed{$1} = 1;
            }
        }
    }

    if (defined($hash->{READINGS})) {
        foreach my $r (keys %{$hash->{READINGS}}) {
            readingsDelete($hash, $r) if (!$allowed{$r});
        }
    }
}
# --- TEIL 6 / 12 ---
###############################################################################
# Line-Konfiguration via ioctl
###############################################################################
sub RPI_GPIOD_SetupLine($;$) {
    my ($hash, $override) = @_;
    my $name = $hash->{NAME};
    my $pin  = $hash->{PIN};
    my $chip = $hash->{CHIP};

    $override //= {};

    my $get_cfg = sub {
        my ($k, $def) = @_;
        if (exists($override->{$k})) {
            return defined($override->{$k}) ? $override->{$k} : $def;
        }
        return AttrVal($name, $k, $def);
    };

    RPI_GPIOD_CloseLine($hash);
    delete $hash->{LAST_ERROR};
    delete $hash->{DEBOUNCE_MODE};
    delete $hash->{SW_DEBOUNCE};
    delete $hash->{API_MODE};
    delete $hash->{".API_MODE"};

    my $dir      = $get_cfg->("direction", DEFAULT_DIRECTION);
    my $disabled = $get_cfg->("disable", 0);

    if ($disabled) {
        RPI_GPIOD_UpdateAttrList($hash, $dir);
        readingsSingleUpdate($hash, "state", "disabled", 1);
        return undef;
    }

    my $chip_fh;
    if (!sysopen($chip_fh, $chip, O_RDWR)) {
        my $err = "Cannot open $chip: $!";
        $hash->{STATE}      = "error";
        $hash->{LAST_ERROR} = $err;
        Log3 $name, 2, "$name: $err";
        return $err;
    }

    my $active_low = $get_cfg->("active_low", DEFAULT_ACTIVE_LOW);
    my $debounce   = $get_cfg->("debounce_in_ms", DEFAULT_DEBOUNCE_IN_MS);
    my $interrupt  = $get_cfg->("interrupt", DEFAULT_INTERRUPT);
    my $pud        = $get_cfg->("pud_resistor", DEFAULT_PUD_RESISTOR);
    my $poll_min   = $get_cfg->("poll_interval", DEFAULT_POLL_INTERVAL);

    my $flags = 0;
    $flags |= GPIO_V2_LINE_FLAG_ACTIVE_LOW if ($active_low eq "yes");

    if ($pud eq "up") {
        $flags |= GPIO_V2_LINE_FLAG_BIAS_PULL_UP;
    } elsif ($pud eq "down") {
        $flags |= GPIO_V2_LINE_FLAG_BIAS_PULL_DOWN;
    }

    if ($dir eq "output") {
        $flags |= GPIO_V2_LINE_FLAG_OUTPUT;
    } else {
        $flags |= GPIO_V2_LINE_FLAG_INPUT;
        if ($interrupt ne "none") {
            $flags |= GPIO_V2_LINE_FLAG_EDGE_RISING  if ($interrupt eq "rising"  || $interrupt eq "both");
            $flags |= GPIO_V2_LINE_FLAG_EDGE_FALLING if ($interrupt eq "falling" || $interrupt eq "both");
        }
    }

    my $consumer        = substr("FHEM_$name", 0, 31);
    my $use_sw_debounce = 0;
    my $bias_rejected   = 0;
    my $api_mode        = "v2";
    my $line_fd         = -1;

    # 1. Versuch: v2 mit Kernel-Debounce
    my $req_struct = RPI_GPIOD_BuildV2Struct($pin, $consumer, $flags, ($dir eq "input") ? $debounce : 0);
    my $ret = ioctl($chip_fh, RPI_GPIOD_IoctlCmd(GPIO_V2_GET_LINE_IOCTL), $req_struct);

    # 2. Versuch: v2 ohne Kernel-Debounce
    if (!$ret && $dir eq "input" && $debounce > 0) {
        $req_struct = RPI_GPIOD_BuildV2Struct($pin, $consumer, $flags, 0);
        $ret = ioctl($chip_fh, RPI_GPIOD_IoctlCmd(GPIO_V2_GET_LINE_IOCTL), $req_struct);
        $use_sw_debounce = 1 if ($ret);
    }

    # 3. Versuch: v2 ohne Bias-Flag
    if (!$ret && $pud ne "off") {
        my $flags_nobias = $flags & ~(GPIO_V2_LINE_FLAG_BIAS_PULL_UP | GPIO_V2_LINE_FLAG_BIAS_PULL_DOWN);
        $req_struct = RPI_GPIOD_BuildV2Struct($pin, $consumer, $flags_nobias, 0);
        $ret = ioctl($chip_fh, RPI_GPIOD_IoctlCmd(GPIO_V2_GET_LINE_IOCTL), $req_struct);
        if ($ret) {
            $use_sw_debounce = 1 if ($dir eq "input" && $debounce > 0);
            $bias_rejected   = 1;
        }
    }
# --- TEIL 7 / 12 ---
    if ($ret) {
        $line_fd = unpack("l", substr($req_struct, -4, 4));
    } else {
        # 4. Versuch: Linux GPIO CDEV v1 API Fallback
        my ($v1_fd, $v1_mode, $v1_err, $v1_bias_rej) =
            RPI_GPIOD_RequestV1($chip_fh, $pin, $consumer, $dir, $active_low, $interrupt, $pud);
        if ($v1_fd >= 0) {
            $line_fd         = $v1_fd;
            $api_mode        = $v1_mode;
            $use_sw_debounce = 1 if ($dir eq "input" && $debounce > 0);
            $bias_rejected   = $v1_bias_rej;
        } else {
            close($chip_fh);
            my $err = "GPIO ioctl failed on $chip pin $pin ($v1_err)";
            $hash->{STATE}      = "error";
            $hash->{LAST_ERROR} = $err;
            Log3 $name, 2, "$name: $err";
            return $err;
        }
    }

    close($chip_fh);

    # Fallback fuer aeltere Kernel (z.B. Raspbian Buster), die Bias-Flags per ioctl ablehnen:
    # Pull-Up / Pull-Down / Off direkt ueber raspi-gpio, pinctrl oder gpio (WiringPi) setzen
    if ($dir eq "input" && ($bias_rejected || ($api_mode =~ /^v1/ && $pud eq "off"))) {
        my $p_arg = ($pud eq "up") ? "pu" : (($pud eq "down") ? "pd" : "np");
        if (-x "/usr/bin/raspi-gpio") {
            system("/usr/bin/raspi-gpio", "set", $pin, "ip", $p_arg);
        } elsif (-x "/usr/bin/pinctrl") {
            system("/usr/bin/pinctrl", "set", $pin, "ip", $p_arg);
        } elsif (-x "/usr/bin/gpio") {
            my $w_arg = ($pud eq "up") ? "up" : (($pud eq "down") ? "down" : "tri");
            system("/usr/bin/gpio", "-g", "mode", $pin, $w_arg);
        } elsif ($bias_rejected) {
            Log3 $name, 3, "$name: Kernel rejected pud_resistor '$pud' and no CLI fallback (raspi-gpio/pinctrl/gpio) found.";
        }
    }

    if ($line_fd < 0) {
        my $err = "Invalid line file descriptor returned: $line_fd";
        $hash->{STATE}      = "error";
        $hash->{LAST_ERROR} = $err;
        Log3 $name, 2, "$name: $err";
        return $err;
    }

    my $open_mode = ($api_mode eq "v1_event") ? "<&=" : "+<&=";
    my $line_fh;
    if (!open($line_fh, $open_mode, $line_fd)) {
        my $err = "Failed to wrap fd $line_fd (mode $open_mode, api $api_mode): $!";
        $hash->{STATE}      = "error";
        $hash->{LAST_ERROR} = $err;
        Log3 $name, 2, "$name: $err";
        return $err;
    }

    fcntl($line_fh, F_SETFD, FD_CLOEXEC);
    my $fl = fcntl($line_fh, F_GETFL, 0);
    fcntl($line_fh, F_SETFL, $fl | O_NONBLOCK);

    $hash->{LINE_FH}        = $line_fh;
    $hash->{FD}             = fileno($line_fh);
    $hash->{API_MODE}       = $api_mode;
    $hash->{".SW_DEBOUNCE"} = $use_sw_debounce;

    # Alte kleingeschriebene Readings vor der Bereinigung auf neue Grossschreibung migrieren
    if ($dir eq "input") {
        my %migrate = (
            toggle      => "Toggle",
            counter     => "Counter",
            longpress   => "Longpress",
            doubleclick => "Dblclick",
        );
        while (my ($old_r, $new_r) = each %migrate) {
            my $old_val = ReadingsVal($name, $old_r, undef);
            if (defined($old_val)) {
                readingsSingleUpdate($hash, $new_r, $old_val, 0)
                    if (!defined(ReadingsVal($name, $new_r, undef)));
                readingsDelete($hash, $old_r);
            }
        }
    }

    RPI_GPIOD_CleanupReadings($hash, $override);

    if ($dir eq "input") {
        my $dc_window = $get_cfg->("doubleclick_in_ms", DEFAULT_DOUBLECLICK_IN_MS);
        my $toggle    = $get_cfg->("toggletostate", DEFAULT_TOGGLETOSTATE);

        if ($interrupt ne "none") {
            $selectlist{$name} = $hash;
        }
        my $val = RPI_GPIOD_ReadValue($hash);
        if (defined($val)) {
            $hash->{HELPER}{STABLE_VAL} = $val;
            readingsBeginUpdate($hash);
            readingsBulkUpdate($hash, "state",    $val ? "on"   : "off");
            readingsBulkUpdate($hash, "Pinlevel", $val ? "high" : "low");
            if ($interrupt ne "none") {
                readingsBulkUpdate($hash, "Longpress", "off");
                readingsBulkUpdate($hash, "Dblclick", "off") if ($dc_window > 0);
                readingsBulkUpdate($hash, "Toggle", "off")   if ($toggle eq "yes" && !defined(ReadingsVal($name, "Toggle", undef)));
                readingsBulkUpdate($hash, "Counter", 0)      if (!defined(ReadingsVal($name, "Counter", undef)));
            }
            readingsEndUpdate($hash, 1);
        }

        if ($poll_min > 0) {
            InternalTimer(gettimeofday() + ($poll_min * 60), "RPI_GPIOD_PollTimer", $hash, 0);
        }
    } else {
        my $restore = $get_cfg->("restoreOnStartup", DEFAULT_RESTORE_ON_STARTUP);
        my $target_val = 0;

        if ($restore eq "yes" || $restore eq "on") {
            $target_val = 1;
        } elsif ($restore eq "no" || $restore eq "off") {
            $target_val = 0;
        } elsif ($restore eq "last") {
            my $last_state = ReadingsVal($name, "state", "off");
            $target_val = ($last_state eq "on" || $last_state eq "1") ? 1 : 0;
        }

        RPI_GPIOD_WriteValue($hash, $target_val);
    }

    RPI_GPIOD_UpdateAttrList($hash, $dir);
    return undef;
}
# --- TEIL 8 / 12 ---
###############################################################################
# Zyklischer Poll-Timer
###############################################################################
sub RPI_GPIOD_PollTimer($) {
    my ($hash) = @_;
    my $name = $hash->{NAME};

    return if (IsDisabled($name));

    my $val = RPI_GPIOD_ReadValue($hash);
    if (defined($val)) {
        $hash->{HELPER}{STABLE_VAL} = $val;
        RPI_GPIOD_UpdateState($hash, $val);
    }

    my $poll_min = AttrVal($name, "poll_interval", DEFAULT_POLL_INTERVAL);
    if ($poll_min > 0) {
        InternalTimer(gettimeofday() + ($poll_min * 60), "RPI_GPIOD_PollTimer", $hash, 0);
    }
}

###############################################################################
# ReadFn: Kernel-Event-Puffer leeren & Timer-Entprellung anstoessen
###############################################################################
sub RPI_GPIOD_Read($) {
    my ($hash) = @_;
    my $name = $hash->{NAME};
    my $fh   = $hash->{LINE_FH};

    return if (!$fh || IsDisabled($name));

    my $api_mode   = $hash->{API_MODE} // "v2";
    my $event_size = ($api_mode eq "v1_event") ? 16 : 48;

    my $buf;
    my $bytes = sysread($fh, $buf, $event_size * 32);

    return if (!defined($bytes) || $bytes == 0);

    my $debounce_ms = AttrVal($name, "debounce_in_ms", DEFAULT_DEBOUNCE_IN_MS);

    if ($debounce_ms > 0 && $hash->{".SW_DEBOUNCE"}) {
        RemoveInternalTimer($hash, "RPI_GPIOD_DebounceTimer");
        InternalTimer(gettimeofday() + ($debounce_ms / 1000.0), "RPI_GPIOD_DebounceTimer", $hash, 0);
        return;
    }

    my $offset = 0;
    while ($offset + $event_size <= $bytes) {
        my $event_bin = substr($buf, $offset, $event_size);
        my ($ts_ns, $id) = unpack("QL", $event_bin);

        my $is_rising = ($api_mode eq "v1_event")
                        ? ($id == GPIOEVENT_EVENT_RISING_EDGE)
                        : ($id == GPIO_V2_LINE_EVENT_RISING_EDGE);

        RPI_GPIOD_ProcessEdge($hash, $is_rising ? 1 : 0);
        $offset += $event_size;
    }
}

###############################################################################
# Timer-Callback nach Ablauf der Entprellzeit (Software-Debounce)
###############################################################################
sub RPI_GPIOD_DebounceTimer($) {
    my ($hash) = @_;
    my $name = $hash->{NAME};

    return if (IsDisabled($name));

    my $val = RPI_GPIOD_ReadValue($hash);
    return if (!defined($val));

    my $prev = $hash->{HELPER}{STABLE_VAL};
    return if (defined($prev) && $prev == $val);

    $hash->{HELPER}{STABLE_VAL} = $val;
    RPI_GPIOD_ProcessEdge($hash, $val);
}

###############################################################################
# Verarbeitet eine saubere, entprellte Flanke (1 = rising, 0 = falling)
###############################################################################
sub RPI_GPIOD_ProcessEdge($$) {
    my ($hash, $val) = @_;
    my $name = $hash->{NAME};

    my $lp_interval   = AttrVal($name, "longpressinterval", DEFAULT_LONGPRESSINTERVAL);
    my $dc_window     = AttrVal($name, "doubleclick_in_ms", DEFAULT_DOUBLECLICK_IN_MS);
    my $toggletostate = AttrVal($name, "toggletostate", DEFAULT_TOGGLETOSTATE);
    my $edge_str      = $val ? "rising" : "falling";

    $hash->{HELPER}{STABLE_VAL} = $val;

    readingsBeginUpdate($hash);
    readingsBulkUpdate($hash, "edge",     $edge_str);
    readingsBulkUpdate($hash, "state",    $val ? "on"   : "off");
    readingsBulkUpdate($hash, "Pinlevel", $val ? "high" : "low");

    if ($val == 1) {
        my $cnt = ReadingsVal($name, "Counter", 0) + 1;
        readingsBulkUpdate($hash, "Counter", $cnt);

        if ($toggletostate eq "yes") {
            my $cur_toggle = ReadingsVal($name, "Toggle", "off");
            my $new_toggle = ($cur_toggle eq "on") ? "off" : "on";
            readingsBulkUpdate($hash, "Toggle", $new_toggle);
        }

# --- TEIL 9 / 12 ---
        if ($dc_window > 0 && $hash->{HELPER}{WAIT_DOUBLECLICK}) {
            RemoveInternalTimer($hash, "RPI_GPIOD_DoubleclickTimeout");
            delete $hash->{HELPER}{WAIT_DOUBLECLICK};
            readingsBulkUpdate($hash, "Dblclick", "on");
        } else {
            readingsBulkUpdate($hash, "Dblclick", "off")
                if (ReadingsVal($name, "Dblclick", "off") eq "on");
        }

        RemoveInternalTimer($hash, "RPI_GPIOD_LongpressTimer");
        $hash->{HELPER}{LONGPRESS_ACTIVE} = 0;
        InternalTimer(gettimeofday() + $lp_interval, "RPI_GPIOD_LongpressTimer", $hash, 0);

    } else {
        RemoveInternalTimer($hash, "RPI_GPIOD_LongpressTimer");
        if ($hash->{HELPER}{LONGPRESS_ACTIVE} || ReadingsVal($name, "Longpress", "off") eq "on") {
            readingsBulkUpdate($hash, "Longpress", "off");
        }

        if ($dc_window > 0 && !$hash->{HELPER}{LONGPRESS_ACTIVE}) {
            if (ReadingsVal($name, "Dblclick", "off") eq "on") {
                readingsBulkUpdate($hash, "Dblclick", "off");
            } else {
                $hash->{HELPER}{WAIT_DOUBLECLICK} = 1;
                RemoveInternalTimer($hash, "RPI_GPIOD_DoubleclickTimeout");
                InternalTimer(gettimeofday() + ($dc_window / 1000.0), "RPI_GPIOD_DoubleclickTimeout", $hash, 0);
            }
        }
        $hash->{HELPER}{LONGPRESS_ACTIVE} = 0;
    }

    readingsEndUpdate($hash, 1);
}

###############################################################################
# Timer-Callbacks
###############################################################################
sub RPI_GPIOD_LongpressTimer($) {
    my ($hash) = @_;
    return if (IsDisabled($hash->{NAME}));
    $hash->{HELPER}{LONGPRESS_ACTIVE} = 1;
    readingsSingleUpdate($hash, "Longpress", "on", 1);
}

sub RPI_GPIOD_DoubleclickTimeout($) {
    my ($hash) = @_;
    delete $hash->{HELPER}{WAIT_DOUBLECLICK};
}

###############################################################################
# Aktuellen Pin-Wert ueber ioctl abfragen
###############################################################################
sub RPI_GPIOD_ReadValue($) {
    my ($hash) = @_;
    my $fh = $hash->{LINE_FH};
    return undef if (!$fh);

    my $api_mode = $hash->{API_MODE} // "v2";

    if ($api_mode eq "v2") {
        my $val_struct = pack("QQ", 0, 1);
        my $ret = ioctl($fh, RPI_GPIOD_IoctlCmd(GPIO_V2_LINE_GET_VALUES_IOCTL), $val_struct);
        return undef if (!$ret);
        my ($bits, $mask) = unpack("QQ", $val_struct);
        return ($bits & 1) ? 1 : 0;
    } else {
        my $val_struct = "\0" x 64;
        my $ret = ioctl($fh, RPI_GPIOD_IoctlCmd(GPIOHANDLE_GET_LINE_VALUES_IOCTL), $val_struct);
        return undef if (!$ret);
        my ($val) = unpack("C", $val_struct);
        return $val ? 1 : 0;
    }
}

###############################################################################
# Pin-Wert ueber ioctl setzen (fuer Outputs)
###############################################################################
sub RPI_GPIOD_WriteValue($$) {
    my ($hash, $val) = @_;
    my $fh = $hash->{LINE_FH};
    return "Line not open" if (!$fh);

    my $bits = $val ? 1 : 0;
    my $api_mode = $hash->{API_MODE} // "v2";

    if ($api_mode eq "v2") {
        my $val_struct = pack("QQ", $bits, 1);
        my $ret = ioctl($fh, RPI_GPIOD_IoctlCmd(GPIO_V2_LINE_SET_VALUES_IOCTL), $val_struct);
        return "Failed to set GPIO value (v2): $!" if (!$ret);
    } else {
        my $val_struct = pack("C", $bits) . ("\0" x 63);
        my $ret = ioctl($fh, RPI_GPIOD_IoctlCmd(GPIOHANDLE_SET_LINE_VALUES_IOCTL), $val_struct);
        return "Failed to set GPIO value (v1): $!" if (!$ret);
    }

    RPI_GPIOD_UpdateState($hash, $bits);
    return undef;
}

sub RPI_GPIOD_UpdateState($$) {
    my ($hash, $val) = @_;
    readingsBeginUpdate($hash);
    readingsBulkUpdate($hash, "state",    $val ? "on"   : "off");
    readingsBulkUpdate($hash, "Pinlevel", $val ? "high" : "low");
    readingsEndUpdate($hash, 1);
}

# --- TEIL 10 / 12 ---
###############################################################################
# SetFn: Schalten von Outputs (inkl. SetExtensions) & resetCounter bei Inputs
###############################################################################
sub RPI_GPIOD_Set($@) {
    my ($hash, $name, $cmd, @a) = @_;

    return undef if (IsDisabled($name));

    my $dir = AttrVal($name, "direction", DEFAULT_DIRECTION);

    if ($dir ne "output") {
        return "Unknown argument " . ($cmd // "?") . ", choose one of resetCounter:noArg"
            if (!defined($cmd) || $cmd ne "resetCounter");

        readingsSingleUpdate($hash, "Counter", 0, 1);
        return undef;
    }

    my $list = "on:noArg off:noArg toggle:noArg";

    return SetExtensions($hash, $list, $name, $cmd, @a)
        if (!defined($cmd) || $cmd !~ /^(on|off|toggle|1|0)$/);

    SetExtensionsCancel($hash);

    my $new_val = 0;
    if ($cmd eq "on" || $cmd eq "1") {
        $new_val = 1;
    } elsif ($cmd eq "off" || $cmd eq "0") {
        $new_val = 0;
    } elsif ($cmd eq "toggle") {
        my $cur = (ReadingsVal($name, "state", "off") eq "on") ? 1 : 0;
        $new_val = $cur ? 0 : 1;
    }

    return RPI_GPIOD_WriteValue($hash, $new_val);
}

###############################################################################
# GetFn: Manueller Readout (ohne Popup-Rueckgabewert)
###############################################################################
sub RPI_GPIOD_Get($@) {
    my ($hash, $name, $cmd, @a) = @_;

    return undef if (IsDisabled($name));

    return "Unknown argument " . ($cmd // "?") . ", choose one of state:noArg"
        if (!defined($cmd) || $cmd ne "state");

    my $val = RPI_GPIOD_ReadValue($hash);
    return "Error reading GPIO state" if (!defined($val));

    $hash->{HELPER}{STABLE_VAL} = $val;
    RPI_GPIOD_UpdateState($hash, $val);
    return undef;
}

###############################################################################
# AttrFn
###############################################################################
sub RPI_GPIOD_Attr(@) {
    my ($cmd, $name, $attr_name, $attr_val) = @_;
    my $hash = $defs{$name};

    if ($attr_name eq "active_low") {
        if ($cmd eq "set" && $attr_val !~ /^(yes|no)$/) {
            return "Invalid value for active_low: must be 'yes' or 'no'";
        }
    }
    elsif ($attr_name eq "debounce_in_ms") {
        if ($cmd eq "set") {
            if ($attr_val !~ /^\d+$/ || $attr_val < 0 || $attr_val > 250) {
                return "Invalid value for debounce_in_ms: must be an integer between 0 and 250";
            }
        }
    }
    elsif ($attr_name eq "direction") {
        if ($cmd eq "set" && $attr_val !~ /^(input|output)$/) {
            return "Invalid value for direction: must be 'input' or 'output'";
        }
    }
    elsif ($attr_name eq "interrupt") {
        if ($cmd eq "set" && $attr_val !~ /^(none|falling|rising|both)$/) {
            return "Invalid value for interrupt: must be 'none', 'falling', 'rising', or 'both'";
        }
    }
    elsif ($attr_name eq "pud_resistor") {
        if ($cmd eq "set" && $attr_val !~ /^(off|up|down)$/) {
            return "Invalid value for pud_resistor: must be 'off', 'up', or 'down'";
        }
    }
    elsif ($attr_name eq "doubleclick_in_ms") {
        if ($cmd eq "set") {
            if ($attr_val !~ /^\d+$/ || $attr_val < 0 || $attr_val > 2000) {
                return "Invalid value for doubleclick_in_ms: must be an integer between 0 and 2000";
            }
        }
    }
    elsif ($attr_name eq "longpressinterval") {
        if ($cmd eq "set") {
            if ($attr_val !~ /^\d+(\.\d+)?$/ || $attr_val < 0.1 || $attr_val > 10) {
                return "Invalid value for longpressinterval: must be a number between 0.1 and 10";
            }
        }
    }
    elsif ($attr_name eq "poll_interval") {
        if ($cmd eq "set") {
            if ($attr_val !~ /^\d+$/ || $attr_val < 0 || $attr_val > 1440) {
                return "Invalid value for poll_interval: must be an integer between 0 and 1440";
            }
        }
    }
    elsif ($attr_name eq "toggletostate") {
        if ($cmd eq "set" && $attr_val !~ /^(yes|no)$/) {
            return "Invalid value for toggletostate: must be 'yes' or 'no'";
        }
    }
    elsif ($attr_name eq "restoreOnStartup") {
        if ($cmd eq "set" && $attr_val !~ /^(off|on|last|yes|no)$/) {
            return "Invalid value for restoreOnStartup: must be 'off', 'on', or 'last'";
        }
    }
    elsif ($attr_name eq "disable") {
        if ($cmd eq "set" && $attr_val !~ /^(0|1)$/) {
            return "Invalid value for disable: must be '0' or '1'";
        }
    }

    if ($init_done) {
        if ($attr_name =~ /^(active_low|debounce_in_ms|direction|interrupt|pud_resistor|doubleclick_in_ms|toggletostate|poll_interval|disable)$/) {
            my $new_val = ($cmd eq "set") ? $attr_val : undef;
            my $err = RPI_GPIOD_SetupLine($hash, { $attr_name => $new_val });
            return $err if ($err);
        }
        elsif ($attr_name eq "userReadings") {
            my $new_val = ($cmd eq "set") ? $attr_val : undef;
            RPI_GPIOD_CleanupReadings($hash, { userReadings => $new_val });
        }
    }

    return undef;
}

1;

# --- TEIL 11 / 12 ---

=pod
=item device
=item summary Controls Raspberry Pi 1-5 GPIOs directly via Linux gpiochip ioctl
=item summary_DE Steuert Raspberry Pi 1-5 GPIOs direkt per Linux gpiochip ioctl

=begin html

<a id="RPI_GPIOD"></a>
<h3>RPI_GPIOD</h3>
<ul>
  <b>Module:</b> 51_RPI_GPIOD.pm | <b>Forum:</b> Einplatinencomputer<br><br>
  <i>Note: This module was generated with the help of Google AI (Google KI). Questions, feedback, and discussions can be posted in the FHEM forum section <b>Einplatinencomputer</b>.</i><br><br>

  This module controls the General Purpose Input/Output (GPIO) pins of a Raspberry Pi (models 1 to 5) directly via the Linux Character Device <code>ioctl</code> interface (<code>/dev/gpiochip*</code>) using the modern GPIO CDEV v2 API with automatic fallback to the v1 API.<br>
  It provides hardware/timer-based debouncing, edge detection (interrupts), longpress and doubleclick recognition, an automatic pulse counter, as well as full <code>SetExtensions</code> support for outputs.<br><br>

  <b>Prerequisites:</b><br>
  The FHEM user (usually <code>fhem</code>) must have read/write access to <code>/dev/gpiochip*</code> (typically by belonging to the <code>gpio</code> group: <code>sudo usermod -aG gpio fhem</code>).<br><br>

  <a id="RPI_GPIOD-define"></a>
  <b>Define</b>
  <ul>
    <code>define &lt;name&gt; RPI_GPIOD &lt;gpio_number&gt; [/dev/gpiochipX]</code><br><br>
    <ul>
      <li><code>&lt;gpio_number&gt;</code>: BCM GPIO number of the pin (e.g., <code>17</code>).</li>
      <li><code>[/dev/gpiochipX]</code>: Optional GPIO chip device. If omitted, the module automatically selects <code>/dev/gpiochip4</code> on Raspberry Pi 5 and <code>/dev/gpiochip0</code> on Raspberry Pi 1&ndash;4.</li>
    </ul><br>
    Examples:<br>
    <code>define Button_LivingRoom RPI_GPIOD 17</code><br>
    <code>define Relay_Hallway RPI_GPIOD 22</code><br>
  </ul><br>

  <a id="RPI_GPIOD-set"></a>
  <b>Set</b>
  <ul>
    <b>For outputs (<code>direction = output</code>):</b><br>
    <code>set &lt;name&gt; &lt;value&gt;</code><br>
    Supported values: <code>on</code>, <code>off</code>, <code>toggle</code>, <code>1</code>, <code>0</code>, as well as all <code>SetExtensions</code> commands (e.g., <code>on-for-timer</code>, <code>off-for-timer</code>, <code>on-till</code>, <code>off-till</code>, <code>blink</code>, <code>intervals</code>).<br><br>
    <b>For inputs (<code>direction = input</code>):</b><br>
    <code>set &lt;name&gt; resetCounter</code><br>
    Resets the <code>Counter</code> reading back to <code>0</code>.<br>
  </ul><br>

  <a id="RPI_GPIOD-get"></a>
  <b>Get</b>
  <ul>
    <code>get &lt;name&gt; state</code><br><br>
    Reads the current physical logic state of the GPIO pin via <code>ioctl</code> and updates the <code>state</code> reading (<code>on</code> or <code>off</code>).<br>
  </ul><br>

  <a id="RPI_GPIOD-readings"></a>
  <b>Readings</b>
  <ul>
    <i>Note: Unused readings (e.g., when switching between <code>input</code> and <code>output</code> or disabling features like <code>doubleclick_in_ms</code> or <code>toggletostate</code>) are automatically cleaned up using an internal whitelist. Custom readings defined via <code>userReadings</code> are automatically preserved.</i><br><br>
    <li><code>state</code>: Current logical pin state <code>on</code>, <code>off</code>, or <code>disabled</code>.</li>
    <li><code>Pinlevel</code>: Current logical pin level <code>high</code> or <code>low</code>, mirrors <code>state</code>.</li>
    <li><code>Counter</code> (inputs with active interrupt only): Counts every debounced rising edge (<code>1</code>). Can be reset with <code>set &lt;name&gt; resetCounter</code>.</li>
    <li><code>edge</code> (inputs with active interrupt only): Direction of the last detected edge (<code>rising</code> or <code>falling</code>).</li>
    <li><code>Toggle</code> (inputs with <code>toggletostate = yes</code> only): Toggles between <code>on</code> and <code>off</code> on every rising edge.</li>
    <li><code>Longpress</code> (inputs with active interrupt only): Switches to <code>on</code> if the input remains active longer than <code>longpressinterval</code> seconds, and back to <code>off</code> upon release.</li>
    <li><code>Dblclick</code> (inputs with <code>doubleclick_in_ms &gt; 0</code> only): Switches to <code>on</code> if a second press occurs within <code>doubleclick_in_ms</code> milliseconds after releasing the button.</li>
  </ul><br>

  <a id="RPI_GPIOD-attr"></a>
  <b>Attributes</b>
  <ul>
    <li><a id="RPI_GPIOD-attr-active_low"></a><code>active_low</code> [yes|no]<br>
      Inverts the input or output logic directly in the kernel driver. Useful for buttons connected to GND (Standard: <code>no</code>).</li>
    <li><a id="RPI_GPIOD-attr-debounce_in_ms"></a><code>debounce_in_ms</code> &lt;0..250&gt;<br>
      Input only: Debounce time in milliseconds (0&ndash;250) to suppress contact bounce on mechanical switches (Standard: <code>30</code>).</li>
    <li><a id="RPI_GPIOD-attr-direction"></a><code>direction</code> [input|output]<br>
      Configures the GPIO pin either as an <code>input</code> or as an <code>output</code> (Standard: <code>input</code>).</li>
    <li><a id="RPI_GPIOD-attr-interrupt"></a><code>interrupt</code> [none|falling|rising|both]<br>
      Input only: Defines which signal edges are immediately reported via kernel events. Setting <code>none</code> disables background edge monitoring (Standard: <code>both</code>).</li>
    <li><a id="RPI_GPIOD-attr-pud_resistor"></a><code>pud_resistor</code> [off|up|down]<br>
      Input only: Enables the internal pull-up or pull-down resistor of the Raspberry Pi GPIO pin (Standard: <code>off</code>).</li>
    <li><a id="RPI_GPIOD-attr-doubleclick_in_ms"></a><code>doubleclick_in_ms</code> &lt;0..2000&gt;<br>
      Input only: Time window in milliseconds (0&ndash;2000) after releasing a button within which a second press is recognized as a <code>Dblclick</code> (Standard: <code>0</code> = disabled, recommended: <code>350&ndash;500</code>).</li>
    <li><a id="RPI_GPIOD-attr-longpressinterval"></a><code>longpressinterval</code> &lt;0.1..10&gt;<br>
      Input only: Duration in seconds (0.1&ndash;10) that an input must remain active before <code>Longpress</code> switches to <code>on</code> (Standard: <code>1</code>).</li>
    <li><a id="RPI_GPIOD-attr-poll_interval"></a><code>poll_interval</code> &lt;0..1440&gt;<br>
      Input only: Cyclic polling interval in minutes (0&ndash;1440) to read the current pin state (Standard: <code>0</code> = disabled).</li>
    <li><a id="RPI_GPIOD-attr-toggletostate"></a><code>toggletostate</code> [yes|no]<br>
      Input only: If set to <code>yes</code>, the <code>Toggle</code> reading alternates between <code>on</code> and <code>off</code> on every rising edge (Standard: <code>no</code>).</li>
    <li><a id="RPI_GPIOD-attr-restoreOnStartup"></a><code>restoreOnStartup</code> [off|on|last]<br>
      Output only: Defines the output state when FHEM starts (Standard: <code>off</code>):<br>
      <table style="border-collapse:collapse; margin-left:10px;">
        <tr><td style="padding-right:16px; white-space:nowrap;"><code>off</code></td><td>Switches the output off on startup (physical <code>LOW</code>, or <code>HIGH</code> when <code>active_low = yes</code>).</td></tr>
        <tr><td style="padding-right:16px; white-space:nowrap;"><code>on</code></td><td>Switches the output on on startup.</td></tr>
        <tr><td style="padding-right:16px; white-space:nowrap;"><code>last</code></td><td>Restores the last saved state.</td></tr>
      </table>
      <i>Note: Upon FHEM shutdown/stop, all outputs are automatically switched to logical <code>off</code> (physical <code>LOW</code>, or <code>HIGH</code> when <code>active_low = yes</code>).</i></li>
    <li><a id="RPI_GPIOD-attr-disable"></a><code>disable</code> [0|1]<br>
      Disables the device (<code>1</code>), releases the GPIO line in the Linux kernel, and stops all internal timers (Standard: <code>0</code>).</li>
  </ul>
</ul>

=end html
# --- TEIL 12 / 12 ---

=begin html_DE

<a id="RPI_GPIOD"></a>
<h3>RPI_GPIOD</h3>
<ul>
  <b>Module:</b> 51_RPI_GPIOD.pm | <b>Forum:</b> Einplatinencomputer<br><br>
  <i>Hinweis: Dieses Modul wurde mit Hilfe der Google KI generiert. Fragen, Anregungen und Diskussionen k&ouml;nnen gerne im FHEM-Forumbereich <b>Einplatinencomputer</b> gestellt werden.</i><br><br>

  Dieses Modul steuert die GPIO-Pins eines Raspberry Pi (Modelle 1 bis 5) direkt &uuml;ber die Linux Character-Device-<code>ioctl</code>-Schnittstelle (<code>/dev/gpiochip*</code>) unter Verwendung der modernen GPIO CDEV v2 API mit automatischem Fallback auf die v1 API.<br>
  Es unterst&uuml;tzt Entprellung, sofortige Flankenauswertung (Interrupts), Longpress- und Doubleclick-Erkennung, einen Impulsz&auml;hler sowie alle <code>SetExtensions</code>-Befehle f&uuml;r Ausg&auml;nge.<br><br>

  <b>Voraussetzungen:</b><br>
  Der FHEM-Benutzer (in der Regel <code>fhem</code>) ben&ouml;tigt Lese- und Schreibrechte auf <code>/dev/gpiochip*</code> (meist durch Mitgliedschaft in der Gruppe <code>gpio</code>: <code>sudo usermod -aG gpio fhem</code>).<br><br>

  <a id="RPI_GPIOD-define"></a>
  <b>Define</b>
  <ul>
    <code>define &lt;name&gt; RPI_GPIOD &lt;gpio_number&gt; [/dev/gpiochipX]</code><br><br>
    <ul>
      <li><code>&lt;gpio_number&gt;</code>: BCM-GPIO-Nummer des Pins (z.&nbsp;B. <code>17</code>).</li>
      <li><code>[/dev/gpiochipX]</code>: Optionales GPIO-Chip-Device. Ohne Angabe w&auml;hlt das Modul auf einem Raspberry Pi 5 automatisch <code>/dev/gpiochip4</code> und auf Raspberry Pi 1&ndash;4 <code>/dev/gpiochip0</code>.</li>
    </ul><br>
    Beispiele:<br>
    <code>define Taster_Stube RPI_GPIOD 17</code><br>
    <code>define Relais_Flur RPI_GPIOD 22</code><br>
  </ul><br>

  <a id="RPI_GPIOD-set"></a>
  <b>Set</b>
  <ul>
    <b>F&uuml;r Ausg&auml;nge (<code>direction = output</code>):</b><br>
    <code>set &lt;name&gt; &lt;value&gt;</code><br>
    Unterst&uuml;tzte Werte: <code>on</code>, <code>off</code>, <code>toggle</code>, <code>1</code>, <code>0</code> sowie alle <code>SetExtensions</code>-Befehle (z.&nbsp;B. <code>on-for-timer</code>, <code>off-for-timer</code>, <code>on-till</code>, <code>off-till</code>, <code>blink</code>, <code>intervals</code>).<br><br>
    <b>F&uuml;r Eing&auml;nge (<code>direction = input</code>):</b><br>
    <code>set &lt;name&gt; resetCounter</code><br>
    Setzt das Reading <code>Counter</code> wieder auf <code>0</code> zur&uuml;ck.<br>
  </ul><br>

  <a id="RPI_GPIOD-get"></a>
  <b>Get</b>
  <ul>
    <code>get &lt;name&gt; state</code><br><br>
    Liest den aktuellen physischen Logikzustand des GPIO-Pins per <code>ioctl</code> aus und aktualisiert das Reading <code>state</code> (<code>on</code> oder <code>off</code>).<br>
  </ul><br>

  <a id="RPI_GPIOD-readings"></a>
  <b>Readings</b>
  <ul>
    <i>Hinweis: Nicht mehr ben&ouml;tigte Readings (z.&nbsp;B. beim Wechsel zwischen <code>input</code> und <code>output</code> oder beim Deaktivieren von Funktionen wie <code>doubleclick_in_ms</code> oder <code>toggletostate</code>) werden automatisch &uuml;ber eine interne Whitelist bereinigt. Eigene Readings aus dem Attribut <code>userReadings</code> bleiben automatisch gesch&uuml;tzt.</i><br><br>
    <li><code>state</code>: Aktueller logischer Zustand des Pins <code>on</code>, <code>off</code> oder <code>disabled</code>.</li>
    <li><code>Pinlevel</code>: Aktueller logischer Pegel des Pins <code>high</code> oder <code>low</code>, entspricht <code>state</code>.</li>
    <li><code>Counter</code> (nur Eing&auml;nge mit aktivem Interrupt): Z&auml;hlt jede entprellte steigende Flanke (<code>1</code>) hoch. L&auml;sst sich mit <code>set &lt;name&gt; resetCounter</code> auf <code>0</code> zur&uuml;cksetzen.</li>
    <li><code>edge</code> (nur Eing&auml;nge mit aktivem Interrupt): Richtung der zuletzt erkannten Flanke (<code>rising</code> oder <code>falling</code>).</li>
    <li><code>Toggle</code> (nur Eing&auml;nge mit <code>toggletostate = yes</code>): Wechselt bei jeder steigenden Flanke zwischen <code>on</code> und <code>off</code>.</li>
    <li><code>Longpress</code> (nur Eing&auml;nge mit aktivem Interrupt): Wechselt auf <code>on</code>, wenn der Eingang l&auml;nger als <code>longpressinterval</code> Sekunden aktiv bleibt, und beim Loslassen wieder auf <code>off</code>.</li>
    <li><code>Dblclick</code> (nur Eing&auml;nge mit <code>doubleclick_in_ms &gt; 0</code>): Wechselt auf <code>on</code>, wenn innerhalb von <code>doubleclick_in_ms</code> Millisekunden nach dem Loslassen ein zweiter Tastendruck erfolgt.</li>
  </ul><br>

  <a id="RPI_GPIOD-attr"></a>
  <b>Attribute</b>
  <ul>
    <li><a id="RPI_GPIOD-attr-active_low"></a><code>active_low</code> [yes|no]<br>
      Invertiert die Ein- oder Ausgangslogik direkt im Kernel-Treiber. Praktisch f&uuml;r Taster, die gegen GND geschaltet sind (Standard: <code>no</code>).</li>
    <li><a id="RPI_GPIOD-attr-debounce_in_ms"></a><code>debounce_in_ms</code> &lt;0..250&gt;<br>
      Nur Eing&auml;nge: Entprellzeit in Millisekunden (0&ndash;250) zur Unterdr&uuml;ckung von Kontaktprellen bei mechanischen Tastern (Standard: <code>30</code>).</li>
    <li><a id="RPI_GPIOD-attr-direction"></a><code>direction</code> [input|output]<br>
      Legt fest, ob der GPIO-Pin als Eingang (<code>input</code>) oder als Ausgang (<code>output</code>) betrieben wird (Standard: <code>input</code>).</li>
    <li><a id="RPI_GPIOD-attr-interrupt"></a><code>interrupt</code> [none|falling|rising|both]<br>
      Nur Eing&auml;nge: Legt fest, welche Flankenwechsel sofort &uuml;ber Kernel-Events gemeldet werden. Mit <code>none</code> wird die Hintergrund&uuml;berwachung deaktiviert (Standard: <code>both</code>).</li>
    <li><a id="RPI_GPIOD-attr-pud_resistor"></a><code>pud_resistor</code> [off|up|down]<br>
      Nur Eing&auml;nge: Aktiviert den internen Pull-Up- oder Pull-Down-Widerstand des Raspberry Pi (Standard: <code>off</code>).</li>
    <li><a id="RPI_GPIOD-attr-doubleclick_in_ms"></a><code>doubleclick_in_ms</code> &lt;0..2000&gt;<br>
      Nur Eing&auml;nge: Zeitfenster in Millisekunden (0&ndash;2000) nach dem Loslassen, innerhalb dessen ein zweiter Tastendruck als <code>Dblclick</code> erkannt wird (Standard: <code>0</code> = deaktiviert, empfohlen: <code>350&ndash;500</code>).</li>
    <li><a id="RPI_GPIOD-attr-longpressinterval"></a><code>longpressinterval</code> &lt;0.1..10&gt;<br>
      Nur Eing&auml;nge: Dauer in Sekunden (0.1&ndash;10), die ein Eingang aktiv bleiben muss, bevor <code>Longpress</code> auf <code>on</code> wechselt (Standard: <code>1</code>).</li>
    <li><a id="RPI_GPIOD-attr-poll_interval"></a><code>poll_interval</code> &lt;0..1440&gt;<br>
      Nur Eing&auml;nge: Zyklisches Abfrageintervall in Minuten (0&ndash;1440) zum Auslesen des Pin-Zustands (Standard: <code>0</code> = deaktiviert).</li>
    <li><a id="RPI_GPIOD-attr-toggletostate"></a><code>toggletostate</code> [yes|no]<br>
      Nur Eing&auml;nge: Wenn auf <code>yes</code> gesetzt, wechselt das Reading <code>Toggle</code> bei jeder steigenden Flanke den Zustand (Standard: <code>no</code>).</li>
    <li><a id="RPI_GPIOD-attr-restoreOnStartup"></a><code>restoreOnStartup</code> [off|on|last]<br>
      Nur Ausg&auml;nge: Legt den Zustand nach dem Start von FHEM fest (Standard: <code>off</code>):<br>
      <table style="border-collapse:collapse; margin-left:10px;">
        <tr><td style="padding-right:16px; white-space:nowrap;"><code>off</code></td><td>Ausgang ist beim Start ausgeschaltet (physisch <code>LOW</code> bzw. <code>HIGH</code> bei <code>active_low = yes</code>).</td></tr>
        <tr><td style="padding-right:16px; white-space:nowrap;"><code>on</code></td><td>Ausgang ist beim Start eingeschaltet.</td></tr>
        <tr><td style="padding-right:16px; white-space:nowrap;"><code>last</code></td><td>Stellt den letzten gespeicherten Zustand wieder her.</td></tr>
      </table>
      <i>Hinweis: Beim Beenden von FHEM werden alle Ausg&auml;nge automatisch logisch auf <code>off</code> geschaltet (physisch <code>LOW</code> bzw. <code>HIGH</code> bei <code>active_low = yes</code>).</i></li>
    <li><a id="RPI_GPIOD-attr-disable"></a><code>disable</code> [0|1]<br>
      Deaktiviert das Ger&auml;t (<code>1</code>), gibt den GPIO-Pin im Linux-Kernel frei und stoppt alle internen Timer (Standard: <code>0</code>).</li>
  </ul>
</ul>

=end html_DE

=cut


