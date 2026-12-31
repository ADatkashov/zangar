#!/bin/sh
# One queue for all four apps, 3 workers. Resumable. Order: Client overlays, RU Light, other variants, Control last.
# Loops until logs/stop_all exists, picking up newly exported data files.
cd "$(dirname "$0")"; N=3
have(){ for f in "$@"; do [ -f "$f" ] && printf '%s ' "$f"; done; }
phase(){ name=$1; files=$2; [ -z "$files" ] && return; [ -f logs/stop_all ] && return
 sed -i '/script error/d' results/*.jsonl 2>/dev/null
 echo "start $name $(date -u +%T)" >> logs/all.log
 i=0; while [ $i -lt $N ]; do ( for k in 1 2 3 4 5 6 7 8; do node run_all.js $i $N $files >> logs/all$i.log 2>&1 && break; echo restart >> logs/all$i.log; done ) & i=$((i+1)); done; wait
 echo "end $name $(date -u +%T)" >> logs/all.log; bash /home/user/zangar/docs/design-system/v3.1/qa-state/checkpoint.sh; }
d=data
while [ ! -f logs/stop_all ]; do
 before=$(cat results/*.jsonl 2>/dev/null | wc -l)
 export OVERLAYS=1; phase client-overlays "$(have $d/127-102716_R.json $d/127-102716_D.json $d/127-102716_K.json $d/127-102716_KD.json $d/127-102716_E.json $d/127-102716_ED.json)"; unset OVERLAYS
 phase ru-light "$(have $d/127-102716_R.json $d/127-140442_R.json $d/127-202323_R.json $d/127-245566_R.json)"
 rest=""; for v in D K KD E ED; do rest="$rest$(have $d/127-102716_$v.json $d/127-140442_$v.json $d/127-202323_$v.json)"; done
 phase other-variants "$rest"
  [ -f logs/control_ready ] && phase control "$(have $d/127-245566_R.json $d/127-245566_D.json $d/127-245566_K.json $d/127-245566_KD.json $d/127-245566_E.json $d/127-245566_ED.json)"
 [ "$(cat results/*.jsonl 2>/dev/null | wc -l)" = "$before" ] && break
done
echo ALL DONE >> logs/all.log
