#!/bin/sh
# EmbyFlow (neu): Musik von einem NAS (Windows-Freigabe/SMB) dauerhaft einbinden – fragt alles ab.
echo ""
echo "=== EmbyFlow: Musik vom NAS einbinden ==="
echo ""
printf "IP des NAS (Enter = 192.168.178.52): "; read IP; IP=${IP:-192.168.178.52}
printf "Name der Freigabe mit der Musik (z. B. Musik): "; read SHARE
SHARE=$(echo "$SHARE" | sed 's#\\#/#g; s#^/*##; s#/*$##')
[ -z "$SHARE" ] && { echo "Abbruch: keine Freigabe angegeben."; exit 1; }
printf "Benutzername des NAS (Enter = ohne Anmeldung/Gast): "; read USR
PASS=""
if [ -n "$USR" ]; then
  printf "Passwort (wird nicht angezeigt): "; stty -echo 2>/dev/null; read PASS; stty echo 2>/dev/null; echo
fi
CRED=/etc/nas_musik.cred
if [ -n "$USR" ]; then printf 'username=%s\npassword=%s\n' "$USR" "$PASS" > $CRED; else printf 'username=guest\npassword=\n' > $CRED; fi
chmod 600 $CRED

echo ""
echo "Teste die Verbindung zu //$IP/$SHARE ..."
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
if [ -z "$OK" ]; then
  echo "FEHLER: //$IP/$SHARE ist nicht erreichbar."
  echo "Bitte Name der Freigabe, Benutzer und Passwort pruefen und den Befehl nochmal ausfuehren."
  exit 1
fi

sed -i '/^Musik /d' /etc/auto.network 2>/dev/null
echo "Musik -fstype=cifs,$OK ://$IP/$SHARE" >> /etc/auto.network
/etc/init.d/autofs reload >/dev/null 2>&1 || /etc/init.d/autofs restart >/dev/null 2>&1
mkdir -p /media/net && ln -sfn /media/autofs/Musik /media/net/Musik
sleep 2
N=$(ls /media/net/Musik 2>/dev/null | wc -l)
echo ""
echo "FERTIG: Musik ist eingebunden ($N Ordner gefunden), bleibt auch nach Neustart."
ls /media/net/Musik 2>/dev/null | head -5
echo ""
echo "Jetzt in EmbyFlow (neu) auf der Startseite 'Musik (NAS)' oeffnen."
