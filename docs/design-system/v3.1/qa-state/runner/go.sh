#!/bin/sh
# sh go.sh <workers> data files...  (resumable)
N=$1; shift; i=0
while [ $i -lt $N ]; do ( for k in 1 2 3; do node run.js $i $N "$@" >> logs/w$i.log 2>&1 && break; echo restart >> logs/w$i.log; done ) & i=$((i+1)); done; wait; echo ALL DONE
