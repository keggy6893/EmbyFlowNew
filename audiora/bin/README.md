# AUDIORA – AirPlay-Empfänger

`shairport-sync-arm` (32 Bit) und `shairport-sync-arm64` (64 Bit) sind **Shairport Sync 5.8.2**
(klassisches AirPlay), statisch gebaut mit musl. Sie brauchen keine Bibliotheken auf der Box und laufen deshalb
auf jedem Image. AUDIORA lädt bei der Einrichtung die passende Datei und prüft sie mit `SHA256SUMS`.

Eingebaut: mbedTLS 3.6.8, popt, libconfig 1.8.3, eingebautes mDNS (tinysvcmdns), ALAC-Decoder (Hammerton),
Ausgabe über eine Pipe (`/tmp/audiora/airplay.fifo`) und Metadaten (Titel, Künstler, Cover).

## Quellen und Lizenzen

| Teil | Quelle | Lizenz |
|---|---|---|
| Shairport Sync 5.8.2 | https://github.com/mikebrady/shairport-sync | siehe `licenses/shairport-sync.txt` |
| mbedTLS 3.6.8 | https://github.com/Mbed-TLS/mbedtls | Apache-2.0 / GPL-2.0, `licenses/mbedtls.txt` |
| popt | https://github.com/rpm-software-management/popt | MIT, `licenses/popt.txt` |
| libconfig 1.8.3 | https://github.com/hyperrealm/libconfig | LGPL-2.1, `licenses/libconfig-LGPL-2.1.txt` |

`build_airplay.sh` baut die Dateien aus diesen Quellen nach (Zig als Cross-Compiler, `pip install ziglang`).
Wegen der LGPL von libconfig kann so jeder die Programme mit einer geänderten libconfig neu bauen.

AUDIORA © keggy6893
