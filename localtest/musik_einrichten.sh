#!/bin/sh
# EmbyFlow (neu): Musik einbinden (NAS oder Partition/Festplatte an der Box) + EmbyFlow installieren/updaten.
LINK=/media/net/Musik
echo ""
echo "=== EmbyFlow: Musik einbinden + Update ==="
echo ""
echo "Wo liegt die Musik?"
echo "  1 = auf einem NAS im Netzwerk"
echo "  2 = auf einer Festplatte / Partition / USB-Stick an dieser Box"
echo "  3 = ist schon eingebunden, nur EmbyFlow updaten"
printf "Bitte 1, 2 oder 3 eingeben: "; read WO

ziel_link() {   # $1 = Ordner mit der Musik
  mkdir -p /media/net
  [ -L "$LINK" ] || [ ! -e "$LINK" ] || { echo "Hinweis: $LINK existiert schon als Ordner, bleibt so."; return; }
  ln -sfn "$1" "$LINK"
}

nas() {
  printf "IP des NAS (z. B. 192.168.178.52): "; read IP
  [ -z "$IP" ] && { echo "Abbruch: keine IP angegeben."; exit 1; }
  printf "Name der Freigabe mit der Musik (z. B. Musik): "; read SHARE
  SHARE=$(echo "$SHARE" | sed 's#\\#/#g; s#^/*##; s#/*$##')
  [ -z "$SHARE" ] && { echo "Abbruch: keine Freigabe angegeben."; exit 1; }
  printf "Benutzername des NAS (Enter = ohne Anmeldung): "; read USR
  PASS=""
  if [ -n "$USR" ]; then
    printf "Passwort (wird nicht angezeigt): "; stty -echo 2>/dev/null; read PASS; stty echo 2>/dev/null; echo
  fi
  CRED=/etc/nas_musik.cred
  if [ -n "$USR" ]; then printf 'username=%s\npassword=%s\n' "$USR" "$PASS" > $CRED; else printf 'username=guest\npassword=\n' > $CRED; fi
  chmod 600 $CRED
  echo "Teste //$IP/$SHARE ..."
  T=/tmp/efn_nas_test; mkdir -p $T
  if [ -n "$USR" ]; then INL="username=$USR,password=$PASS"; else INL="username=guest,password="; fi
  OK=""
  for AUTH in "credentials=$CRED" "$INL"; do
    for CS in "iocharset=utf8," ""; do
      for V in 3.0 2.1 2.0 1.0; do
        OPTS="ro,${CS}${AUTH},vers=$V"
        if mount -t cifs "//$IP/$SHARE" $T -o "$OPTS" 2>/dev/null; then OK="$OPTS"; umount $T 2>/dev/null; break 3; fi
      done
    done
  done
  rmdir $T 2>/dev/null
  [ -z "$OK" ] && { echo "FEHLER: //$IP/$SHARE nicht erreichbar. Freigabe, Benutzer, Passwort pruefen."; exit 1; }
  sed -i '/^Musik /d' /etc/auto.network 2>/dev/null
  echo "Musik -fstype=cifs,$OK ://$IP/$SHARE" >> /etc/auto.network
  /etc/init.d/autofs reload >/dev/null 2>&1 || /etc/init.d/autofs restart >/dev/null 2>&1
  ziel_link /media/autofs/Musik
}

partition() {
  echo ""
  echo "Gefundene Partitionen:"
  N=0; : > /tmp/efn_parts
  for DEV in $(blkid | cut -d: -f1); do
    case "$DEV" in /dev/mmcblk*|/dev/mtd*|/dev/ubi*|/dev/loop*|/dev/ram*) continue;; esac
    TYP=$(blkid "$DEV" | sed -n 's/.* TYPE="\([^"]*\)".*/\1/p')
    case "$TYP" in ""|swap) continue;; esac
    LAB=$(blkid "$DEV" | sed -n 's/.* LABEL="\([^"]*\)".*/\1/p')
    B=$(basename "$DEV"); S=$(cat /sys/class/block/$B/size 2>/dev/null || echo 0)
    GB=$((S / 2097152))
    MP=$(awk -v d="$DEV" '$1==d {print $2; exit}' /proc/mounts)
    N=$((N+1)); echo "$DEV|$TYP|$MP" >> /tmp/efn_parts
    echo "  $N = $DEV  ${GB} GB  $TYP  ${LAB:+Name: $LAB  }${MP:+(schon da: $MP)}"
  done
  [ $N -eq 0 ] && { echo "Keine Partition gefunden. Ist die Platte/der Stick angesteckt?"; exit 1; }
  printf "Welche Partition hat die Musik? Nummer eingeben: "; read NR
  case "$NR" in ""|*[!0-9]*) echo "Abbruch: bitte nur die Nummer eingeben."; exit 1;; esac
  ZEILE=$(sed -n "${NR}p" /tmp/efn_parts); rm -f /tmp/efn_parts
  [ -z "$ZEILE" ] && { echo "Abbruch: ungueltige Nummer."; exit 1; }
  DEV=$(echo "$ZEILE" | cut -d'|' -f1); TYP=$(echo "$ZEILE" | cut -d'|' -f2); MP=$(echo "$ZEILE" | cut -d'|' -f3)
  if [ -z "$MP" ]; then
    MP=/media/musik; mkdir -p $MP
    UUID=$(blkid "$DEV" | sed -n 's/.* UUID="\([^"]*\)".*/\1/p')
    case "$TYP" in ntfs) LIST="ntfs3 ntfs-3g ntfs";; vfat|exfat) LIST="$TYP";; *) LIST="$TYP";; esac
    OKT=""
    for FT in $LIST; do
      if mount -t "$FT" "$DEV" $MP 2>/dev/null; then OKT=$FT; break; fi
    done
    [ -z "$OKT" ] && { echo "FEHLER: $DEV ($TYP) laesst sich nicht einbinden."; exit 1; }
    SRC=$DEV; [ -n "$UUID" ] && SRC="UUID=$UUID"
    sed -i '\# /media/musik #d' /etc/fstab
    echo "$SRC /media/musik $OKT defaults,nofail 0 0" >> /etc/fstab
    echo "Eingebunden: $DEV -> $MP (bleibt nach Neustart)."
  fi
  echo ""
  echo "Ordner auf der Partition:"
  ls "$MP" 2>/dev/null | head -15 | sed 's/^/  /'
  printf "In welchem Ordner liegt die Musik? (Enter = ganze Partition): "; read SUB
  SUB=$(echo "$SUB" | sed 's#^/*##; s#/*$##')
  if [ -n "$SUB" ]; then
    [ -d "$MP/$SUB" ] || { echo "FEHLER: Ordner '$SUB' gibt es nicht."; exit 1; }
    ziel_link "$MP/$SUB"
  else
    ziel_link "$MP"
  fi
}

case "$WO" in
  1) nas ;;
  2) partition ;;
  3) ;;
  *) echo "Abbruch: bitte 1, 2 oder 3."; exit 1 ;;
esac

if [ "$WO" != "3" ]; then
  sleep 2
  A=$(ls "$LINK"/ 2>/dev/null | wc -l)
  echo ""
  echo "MUSIK OK: $A Ordner gefunden."
  ls "$LINK"/ 2>/dev/null | head -5 | sed 's/^/  /'
fi

echo ""
echo "=== Jetzt wird EmbyFlow (neu) installiert / aktualisiert ==="
wget --no-check-certificate -qO /tmp/efn.sh https://raw.githubusercontent.com/keggy6893/EmbyFlowNew/main/install.sh && sh /tmp/efn.sh
echo ""
echo "Danach in EmbyFlow (neu) 'Musik (NAS)' oeffnen."
