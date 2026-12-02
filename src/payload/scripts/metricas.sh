#!/bin/sh
# Salida estable: exactamente cuatro líneas para shell.qml.
read -r _ u n s i w q r t _ < /proc/stat
idle1=$((i+w))
total1=$((u+n+s+i+w+q+r+t))
sleep 1
read -r _ u n s i w q r t _ < /proc/stat
idle2=$((i+w))
total2=$((u+n+s+i+w+q+r+t))
dt=$((total2-total1))
di=$((idle2-idle1))
if [ "$dt" -gt 0 ]; then
    printf 'CPU %d%%\n' $((100*(dt-di)/dt))
else
    printf 'CPU --\n'
fi

awk '/^MemTotal:/ { t=$2 } /^MemAvailable:/ { a=$2 }
     END { if (t>0) printf "RAM %.0f%%\n", 100*(t-a)/t; else print "RAM --" }' /proc/meminfo

if command -v pactl >/dev/null 2>&1; then
    vol=$(pactl get-sink-volume @DEFAULT_SINK@ 2>/dev/null |
          awk 'match($0, /[0-9]+%/) { print substr($0, RSTART, RLENGTH); exit }')
    mute=$(pactl get-sink-mute @DEFAULT_SINK@ 2>/dev/null | awk '{print $2; exit}')
    if [ "$mute" = "yes" ]; then
        printf 'VOL MUTE\n'
    elif [ -n "$vol" ]; then
        printf 'VOL %s\n' "$vol"
    else
        printf 'VOL N/A\n'
    fi
else
    printf 'VOL N/A\n'
fi

iface=$(awk '$2 == "00000000" { print $1; exit }' /proc/net/route)
if [ -n "$iface" ]; then
    printf 'RED %s\n' "$iface"
else
    printf 'RED N/A\n'
fi
