#!/bin/bash
# aflog.sh w h frames - rear focus trace: lens position:contrast. No frames are saved.
export LIBCAMERA_IPA_MODULE_PATH=${LIBCAMERA_IPA_MODULE_PATH:-~/.local/lib/libcamera-ipu3-intel}
c=$(cam -l 2>/dev/null | grep -m1 CAMR | cut -d: -f1); L=$(mktemp)
LIBCAMERA_LOG_LEVELS=IPAIPU3:0 timeout 22 cam -c $c --capture=$3 --stream width=$1,height=$2 2>&1 </dev/null | sed 's/\x1b\[[0-9;]*m//g' > $L
echo "== $1x$2 $(grep -oE '\([0-9.]+ fps\)' $L | tail -1) $(grep -o 'Focused.*' $L | tr '\n' ' ') at frame $(grep -B1 Focused $L | grep -oE 'AFSWEEP [0-9]+' | awk '{print $2}' | tr '\n' ' ')"
grep -o 'AFSWEEP.*' $L | awk '{if($4!=p&&p!=""){printf "%s:%.0f ",p,a} p=$4;a=$6} END{printf "%s:%.0f\n",p,a}'; rm $L
