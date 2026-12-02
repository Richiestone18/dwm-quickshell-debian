#!/bin/sh
# Autostart de la sesión dwm; cada daemon queda protegido contra duplicados.
CFG="$HOME/.config/dwm-quickshell"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/dwm-quickshell"

if command -v lxpolkit >/dev/null 2>&1; then
    pgrep -x lxpolkit >/dev/null 2>&1 || lxpolkit &
fi
if command -v xsettingsd >/dev/null 2>&1; then
    pgrep -x xsettingsd >/dev/null 2>&1 || xsettingsd &
fi

wp=$(cat "$STATE/fondo-actual" 2>/dev/null)
[ -n "$wp" ] && [ -f "$wp" ] || wp="${XDG_DATA_HOME:-$HOME/.local/share}/wallpapers/tokyo-night.png"
[ ! -f "$wp" ] || feh --no-fehbg --bg-fill "$wp" &

pgrep -x dunst >/dev/null 2>&1 || dunst -config "$CFG/dunst/dunstrc" &
pgrep -x picom >/dev/null 2>&1 || picom --config "$CFG/picom.conf" -b &
pgrep -u "$(id -u)" -f "^qs -p $CFG/quickshell -d -n$" >/dev/null 2>&1 ||
    "$CFG/scripts/barra" start >/dev/null 2>&1 &
