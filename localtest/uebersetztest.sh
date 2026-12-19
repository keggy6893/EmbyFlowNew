#!/bin/sh
# EmbyFlow: Test, ob die Box den Google-Uebersetzer erreicht (Englisch -> Deutsch)
U="https://translate.googleapis.com/translate_a/single?client=gtx&sl=en&tl=de&dt=t&q=Germany%20took%20the%20lead%20with%20a%20Thomas%20Mueller%20penalty%20kick."
OUT=$(wget --no-check-certificate -qO- -U "Mozilla/5.0" "$U" 2>/dev/null)
if [ -z "$OUT" ]; then echo "FEHLER: keine Antwort vom Uebersetzer"; exit 1; fi
echo "$OUT" | cut -c1-200
echo "TEST FERTIG"
