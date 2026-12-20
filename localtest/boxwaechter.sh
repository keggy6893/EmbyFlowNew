#!/bin/sh
# Box-Waechter – schreibt alle 2 Minuten Speicher, Swap, /tmp, Temperatur und die groessten
# Programme in eine Logdatei auf der Festplatte. Ab 85 % RAM: Warnung + Zwischenspeicher leeren.
# Nach einem Absturz/Neustart sieht man so, was davor los war.
# Installieren:  sh boxwaechter.sh      Entfernen:  sh boxwaechter.sh remove
BIN=/usr/bin/boxwaechter
INIT=/etc/init.d/boxwaechter

if [ "$1" = "remove" ]; then
  [ -x $INIT ] && $INIT stop
  rm -f $BIN $INIT /etc/rc[0-6S].d/[SK]9[0-9]boxwaechter
  echo "Box-Waechter entfernt (Logdatei bleibt erhalten)."
  exit 0
fi

cat > $BIN <<'EOF'
#!/bin/sh
LIMIT=85          # % (nur Anzeige)
MINFREE=60        # MB: darunter wird es eng -> Warnung + Zwischenspeicher leeren
PAUSE=120
if [ -d /media/hdd ] && touch /media/hdd/.bw_test 2>/dev/null; then
  rm -f /media/hdd/.bw_test; LOG=/media/hdd/boxwaechter.log
else
  LOG=/home/root/boxwaechter.log
fi

temp() {
  for f in /proc/stb/sensors/temp0/value /proc/stb/sensors/temp/value /proc/stb/fp/temp_sensor_avs \
           /proc/stb/fp/temp_sensor /sys/class/thermal/thermal_zone0/temp /sys/devices/virtual/thermal/thermal_zone0/temp; do
    if [ -r "$f" ]; then
      v=$(cat "$f" 2>/dev/null | tr -dc '0-9')
      [ -n "$v" ] && { [ "$v" -gt 1000 ] && v=$((v / 1000)); echo "${v} C"; return; }
    fi
  done
  echo "?"
}

top5() {
  for p in /proc/[0-9]*; do
    awk '/^Name:/{n=$2} /^VmRSS:/{print $2, n}' "$p/status" 2>/dev/null
  done | sort -rn | head -5 | awk '{printf "%s%s %d MB", (NR>1?", ":""), $2, $1/1024}'
}

running() { cat /proc/[0-9]*/comm 2>/dev/null | grep -qi "^$1" && echo ja || echo NEIN; }

rotate() {
  if [ -f "$LOG" ] && [ "$(wc -c < "$LOG")" -gt 2000000 ]; then mv -f "$LOG" "$LOG.alt"; fi
}

rotate
{
  echo ""
  echo "=================== BOX GESTARTET $(date '+%d.%m.%Y %H:%M:%S') ==================="
  echo "Image: $(head -1 /etc/issue 2>/dev/null | sed 's/\\[nl]//g')  Kernel: $(uname -r)"
  last=$(ls -t /home/root/logs/*crash* /media/hdd/logs/*crash* 2>/dev/null | head -1)
  [ -n "$last" ] && echo "Letzter Absturzbericht: $last ($(date -r "$last" '+%d.%m. %H:%M' 2>/dev/null))"
} >> "$LOG"

while true; do
  rotate
  # Videospeicher (CMA, z. B. HD51 ~630 MB) gehoert dem Decoder -> nicht mitzaehlen
  set -- $(awk '/^MemTotal:/{t=$2} /^MemAvailable:/{a=$2} /^SwapTotal:/{st=$2} /^SwapFree:/{sf=$2}
                /^CmaTotal:/{ct=$2} /^CmaFree:/{cf=$2}
                END{t2=t-ct; a2=a-cf; if(a2<0)a2=0; printf "%d %d %d %d %d", t2/1024, a2/1024, (t2-a2)*100/t2, (st-sf)/1024, ct/1024}' /proc/meminfo)
  total=$1; avail=$2; used=$3; swap=$4; cma=$5
  tmp=$(df -m /tmp 2>/dev/null | awk 'NR==2{print $3" MB"}')
  load=$(cut -d' ' -f1-3 /proc/loadavg)
  line="$(date '+%d.%m. %H:%M') | frei ${avail} MB von ${total} MB (RAM ${used}%) | Swap ${swap} MB | /tmp ${tmp} | Last ${load} | Temp $(temp) | enigma2 $(running enigma2) | oscam $(running oscam) | Groesste: $(top5)"
  echo "$line" >> "$LOG"
  if [ "$avail" -lt "$MINFREE" ]; then
    echo "$(date '+%d.%m. %H:%M') | WARNUNG: nur noch ${avail} MB frei (< ${MINFREE} MB) – leere Zwischenspeicher" >> "$LOG"
    sync; echo 3 > /proc/sys/vm/drop_caches 2>/dev/null
    after=$(awk '/^MemAvailable:/{a=$2} /^CmaFree:/{cf=$2} END{a2=a-cf; if(a2<0)a2=0; printf "%d", a2/1024}' /proc/meminfo)
    echo "$(date '+%d.%m. %H:%M') | danach ${after} MB frei" >> "$LOG"
  fi
  sleep $PAUSE
done
EOF
chmod 755 $BIN

cat > $INIT <<'EOF'
#!/bin/sh
PID=/var/run/boxwaechter.pid
case "$1" in
  start)
    [ -f $PID ] && kill -0 "$(cat $PID)" 2>/dev/null && exit 0
    /usr/bin/boxwaechter >/dev/null 2>&1 &
    echo $! > $PID ;;
  stop)
    [ -f $PID ] && kill "$(cat $PID)" 2>/dev/null; rm -f $PID ;;
  restart) $0 stop; sleep 1; $0 start ;;
esac
exit 0
EOF
chmod 755 $INIT
for r in 2 3 4 5; do ln -sf ../init.d/boxwaechter /etc/rc$r.d/S98boxwaechter; done
for r in 0 1 6; do ln -sf ../init.d/boxwaechter /etc/rc$r.d/K98boxwaechter; done
$INIT restart
sleep 2
LOGF=/media/hdd/boxwaechter.log; [ -f $LOGF ] || LOGF=/home/root/boxwaechter.log
echo "Box-Waechter laeuft. Logdatei: $LOGF"
tail -3 $LOGF
