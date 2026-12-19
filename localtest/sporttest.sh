#!/bin/sh
# EmbyFlow: Test, ob die Box TheSportsDB erreicht (WM 2014 Deutschland - Portugal)
U="https://www.thesportsdb.com/api/v1/json/123/searchevents.php?e=Germany_vs_Portugal&s=2014"
OUT=$(wget --no-check-certificate -qO- "$U" 2>/dev/null)
if [ -z "$OUT" ]; then echo "FEHLER: keine Antwort von TheSportsDB"; exit 1; fi
echo "$OUT" | tr ',' '\n' | grep -E '"(strEvent|dateEvent|intHomeScore|intAwayScore|strVenue|strPoster|strThumb)"' | head -7
echo "TEST FERTIG"
