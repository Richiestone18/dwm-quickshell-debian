#!/usr/bin/env bash
# Verificaciones locales del proyecto. No instala ni modifica el sistema.
set -uo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
PAYLOAD="$ROOT/src/payload"
DWM_TAR="${DWM_TAR:-}"
fails=0
pasa() { printf 'OK   %s\n' "$*"; }
falla() { printf 'FALLA %s\n' "$*"; fails=$((fails + 1)); }

bash -n "$ROOT/src/installer.sh" && pasa "sintaxis installer.sh" || falla "sintaxis installer.sh"
bash -n "$ROOT/build.sh" && pasa "sintaxis build.sh" || falla "sintaxis build.sh"
for f in "$PAYLOAD/scripts/fondo-tema" "$PAYLOAD/scripts/elegir-fondo" "$PAYLOAD/scripts/barra"; do
    bash -n "$f" && pasa "sintaxis $(basename "$f")" || falla "sintaxis $(basename "$f")"
done
for f in "$PAYLOAD/scripts/metricas.sh" "$PAYLOAD/scripts/autostart.sh" "$PAYLOAD/scripts/dwm-session"; do
    sh -n "$f" && pasa "sintaxis $(basename "$f")" || falla "sintaxis $(basename "$f")"
done

if command -v shellcheck >/dev/null 2>&1; then
    shellcheck -x "$ROOT/src/installer.sh" "$ROOT/build.sh" &&
        shellcheck -s bash "$PAYLOAD/scripts/fondo-tema" "$PAYLOAD/scripts/elegir-fondo" "$PAYLOAD/scripts/barra" &&
        shellcheck -s sh "$PAYLOAD/scripts/metricas.sh" "$PAYLOAD/scripts/autostart.sh" "$PAYLOAD/scripts/dwm-session" &&
        pasa "shellcheck sin avisos" || falla "shellcheck"
else
    printf 'AVISO shellcheck no instalado; se omite\n'
fi

salida=$(sh "$PAYLOAD/scripts/metricas.sh")
if [ "$(printf '%s\n' "$salida" | wc -l)" -eq 4 ]; then
    pasa "metricas.sh devuelve 4 líneas: $(printf '%s' "$salida" | tr '\n' ' ')"
else
    falla "metricas.sh no devuelve 4 líneas"
fi

python3 - "$PAYLOAD/assets/tokyo-night.svg" <<'PY' && pasa "SVG válido" || falla "SVG inválido"
import sys, xml.etree.ElementTree as ET
ET.parse(sys.argv[1])
PY
python3 - "$PAYLOAD/assets/tokyo-night.png" <<'PY' && pasa "PNG 1920x1080" || falla "PNG"
import struct, sys
d = open(sys.argv[1], 'rb').read()
assert d[:8] == b'\x89PNG\r\n\x1a\n', 'no es PNG'
w, h = struct.unpack('>II', d[16:24])
assert (w, h) == (1920, 1080), (w, h)
PY

if [ -n "$DWM_TAR" ] && [ -f "$DWM_TAR" ]; then
    tmp=$(mktemp -d)
    tar -xzf "$DWM_TAR" -C "$tmp"
    if git -C "$tmp/dwm-6.8" apply --check "$PAYLOAD/dwm/x11-quickshell-ewmh.diff" 2>/dev/null; then
        pasa "el parche aplica limpio sobre dwm oficial"
    else
        falla "el parche no aplica"
    fi
    cp "$PAYLOAD/dwm/config.def.h" "$tmp/dwm-6.8/config.def.h"
    if grep -q 'showbar            = 0' "$tmp/dwm-6.8/config.def.h"; then
        pasa "config.def.h desactiva la barra interna de dwm"
    else
        falla "config.def.h inesperado"
    fi
    rm -rf "$tmp"
else
    printf 'AVISO define DWM_TAR=/ruta/dwm-6.8.tar.gz para probar el parche\n'
fi

if [ -x "$ROOT/instalar-dwm-quickshell.sh" ]; then
    lista=$(awk '/^__PAYLOAD_BELOW__$/{f=1;next} f' "$ROOT/instalar-dwm-quickshell.sh" |
        base64 -d | tar -tzf - | grep -v '/$' | sort)
    esperado=$(cd "$ROOT/src" && find payload -type f | sort)
    if [ "$lista" = "$esperado" ]; then
        pasa "el script autocontenido lleva el mismo payload ($(printf '%s\n' "$lista" | wc -l) archivos)"
    else
        falla "el payload del script autocontenido no coincide; ejecuta ./build.sh"
    fi

    if [ -f "$ROOT/payload.tar.gz" ]; then
        sha_real=$(sha256sum "$ROOT/payload.tar.gz" | awk '{print $1}')
        sha_script=$(awk '/^__PAYLOAD_BELOW__$/{f=1;next} f' "$ROOT/instalar-dwm-quickshell.sh" |
            base64 -d | sha256sum | awk '{print $1}')
        sha_const=$(grep -m1 '^PAYLOAD_SHA256=' "$ROOT/instalar-dwm-quickshell.sh" |
            grep -oE '[0-9a-f]{64}')
        if [ "$sha_real" = "$sha_script" ]; then
            pasa "el payload embebido es idéntico a payload.tar.gz"
        else
            falla "el payload embebido no coincide con payload.tar.gz"
        fi
        if [ "$sha_const" = "$sha_real" ]; then
            pasa "la constante PAYLOAD_SHA256 apunta al tarball publicado"
        else
            falla "PAYLOAD_SHA256 desactualizado (esperado $sha_real, script $sha_const)"
        fi
    fi
fi

if grep -R -n -E 'butterrepo|apt\.justaguy\.dev|apt\.justaguy' "$ROOT/src" >/dev/null 2>&1; then
    falla "hay referencias a ButterRepo"
else
    pasa "sin referencias a ButterRepo"
fi

printf '\n%s\n' "----------------------------------------"
if [ "$fails" -eq 0 ]; then
    printf 'Todas las verificaciones pasaron.\n'
else
    printf 'Verificaciones fallidas: %s\n' "$fails"
fi
exit "$fails"
