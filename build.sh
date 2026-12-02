#!/usr/bin/env bash
# Genera el instalador autocontenido y el payload suelto a partir de src/.
set -euo pipefail
ROOT=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
OUT="$ROOT/instalar-dwm-quickshell.sh"
TARBALL="$ROOT/payload.tar.gz"

# gzip -n evita la fecha en la cabecera: el mismo contenido da el mismo sha256.
tar -cf - -C "$ROOT/src" payload | gzip -n -9 > "$TARBALL"
SHA=$(sha256sum "$TARBALL" | awk '{print $1}')
printf '%s  payload.tar.gz\n' "$SHA" > "$TARBALL.sha256"

sed "s|@PAYLOAD_SHA256@|$SHA|" "$ROOT/src/installer.sh" > "$OUT"
{
    printf '\n__PAYLOAD_BELOW__\n'
    base64 -w0 "$TARBALL"
    printf '\n'
} >> "$OUT"
chmod +x "$OUT"
bash -n "$OUT"
printf 'Generado: %s (%s bytes)\n' "$OUT" "$(stat -c %s "$OUT")"
printf 'Payload:  %s (%s bytes) sha256=%s\n' "$TARBALL" "$(stat -c %s "$TARBALL")" "$SHA"
