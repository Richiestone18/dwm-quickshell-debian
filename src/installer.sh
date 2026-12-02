#!/usr/bin/env bash
# Debian 13 + dwm 6.8 oficial + Quickshell/matugen OBS + X11.
# Ejecutar como usuario normal con sudo; nunca como root.
set -Eeuo pipefail
IFS=$'\n\t'

VERSION="1.0.0"
DWM_VERSION="6.8"
DWM_SHA256="bcf540589ad174d4073f4efa658828411e2f5ba63196cfaf6b71363700f590b7"
DWM_URL="https://dl.suckless.org/dwm/dwm-${DWM_VERSION}.tar.gz"
OBS_REPO="https://download.opensuse.org/repositories/home:/AvengeMedia:/danklinux/Debian_13/"
OBS_KEY="https://download.opensuse.org/repositories/home:AvengeMedia:danklinux/Debian_13/Release.key"
REPO_RAW="${DWMQS_REPO_RAW:-https://raw.githubusercontent.com/Richiestone18/dwm-quickshell-debian/main}"
PAYLOAD_URL="$REPO_RAW/payload.tar.gz"
PAYLOAD_SHA256="${DWMQS_PAYLOAD_SHA256:-@PAYLOAD_SHA256@}"
APT_LIST="/etc/apt/sources.list.d/home:AvengeMedia:danklinux.list"
APT_KEYRING="/etc/apt/keyrings/danklinux-obs.gpg"
APT_PREF="/etc/apt/preferences.d/90-danklinux-quickshell.pref"

CFG="$HOME/.config/dwm-quickshell"
STATE="${XDG_STATE_HOME:-$HOME/.local/state}/dwm-quickshell"
WALLS="${XDG_DATA_HOME:-$HOME/.local/share}/wallpapers"
SCRIPT_PATH=$(readlink -f "${BASH_SOURCE[0]}")
SOURCE_DIR=$(dirname "$SCRIPT_PATH")
AUTO=0
DRY=0
NO_BLUR=0
CHECK_PAYLOAD=0
RESTORE=""
PAYLOAD=""
TMPDIR_OWN=""
DM_NUEVO=0

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32mOK:\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33mAVISO:\033[0m %s\n' "$*" >&2; }
die()  { printf '\033[1;31mERROR:\033[0m %s\n' "$*" >&2; exit 1; }
# Se invoca indirectamente mediante trap.
# shellcheck disable=SC2317
cleanup() { [ -z "$TMPDIR_OWN" ] || rm -rf -- "$TMPDIR_OWN"; }
# shellcheck disable=SC2317
on_error() {
    local rc=$?
    printf '\nERROR: falló en la línea %s (código %s).\n' "$1" "$rc" >&2
    exit "$rc"
}
trap cleanup EXIT
trap 'on_error "$LINENO"' ERR

ayuda() {
    cat <<EOF
instalar-dwm-quickshell $VERSION

Uso: ./instalar-dwm-quickshell.sh [opción]
  --si             No pedir confirmación.
  --seco           Mostrar el plan sin instalar ni modificar nada.
  --sin-blur       Usar xrender y desactivar blur; conserva esquinas redondeadas.
  --comprobar-payload  Bajar o extraer el payload, verificar su sha256 y salir.
  --restaurar DIR  Restaurar un respaldo creado por este instalador.
  --ayuda          Mostrar esta ayuda.

Debe ejecutarse como usuario normal con permisos sudo, no como root.
La restauración recupera configuración y archivos; no desinstala paquetes APT.
EOF
}

while [ "$#" -gt 0 ]; do
    case "$1" in
        --si) AUTO=1 ;;
        --seco) DRY=1 ;;
        --sin-blur) NO_BLUR=1 ;;
        --comprobar-payload) CHECK_PAYLOAD=1 ;;
        --restaurar)
            shift
            [ "$#" -gt 0 ] || die "--restaurar necesita la ruta del respaldo"
            RESTORE=$1
            ;;
        --ayuda|-h) ayuda; exit 0 ;;
        *) die "Opción desconocida: $1 (usa --ayuda)" ;;
    esac
    shift
done

[ "$EUID" -ne 0 ] || die "Ejecuta como usuario normal: ./instalar-dwm-quickshell.sh (sin sudo)"
if [ -z "${HOME:-}" ] || [ "$HOME" = /root ]; then
    die "HOME no válido"
fi
command -v sudo >/dev/null 2>&1 || die "Falta sudo"
[ -r /etc/os-release ] || die "No se puede identificar la distribución"
# shellcheck disable=SC1091
. /etc/os-release
[ "${ID:-}" = debian ] || die "Solo Debian 13 puro; detectado: ${PRETTY_NAME:-desconocido}"
[ "${VERSION_ID:-}" = 13 ] || die "Se requiere Debian 13; detectado: ${VERSION_ID:-desconocido}"
case "$(uname -m)" in
    x86_64|aarch64|arm64) ;;
    *) die "Arquitectura no admitida: $(uname -m)" ;;
esac
case "${PRETTY_NAME:-}" in
    *Armbian*)
        warn "Este equipo es Armbian, no Debian 13 puro. Suele traer paquetes retenidos (mesa, kernel) que hacen fallar la simulación APT; el instalador se detendrá sin modificar paquetes."
        ;;
esac

ruta_permitida() {
    case "$1" in
        "$CFG"|"$HOME/.config/gtk-3.0/gtk.css"|"$HOME/.config/gtk-3.0/dwm-colors.css"|"$HOME/.config/gtk-3.0/settings.ini"|\
        "$HOME/.config/gtk-4.0/gtk.css"|"$HOME/.config/gtk-4.0/dwm-colors.css"|"$HOME/.config/gtk-4.0/settings.ini"|\
        "$HOME/.local/bin/fondo-tema"|"$HOME/.local/bin/barra"|"$WALLS/tokyo-night.png"|"$STATE/fondo-actual"|\
        /usr/local/bin/dwm|/usr/local/bin/dwm-quickshell-session|/usr/share/xsessions/dwm-quickshell.desktop|\
        "$APT_LIST"|"$APT_KEYRING"|"$APT_PREF"|/etc/lightdm) return 0 ;;
        *) return 1 ;;
    esac
}

restaurar() {
    local dir meta_user meta_home status path src
    dir=$(readlink -f -- "$RESTORE")
    [ -f "$dir/manifest.tsv" ] || die "No hay manifest.tsv en $dir"
    [ -f "$dir/metadata" ] || die "No hay metadata en $dir"
    meta_user=$(sed -n 's/^usuario=//p' "$dir/metadata")
    meta_home=$(sed -n 's/^home=//p' "$dir/metadata")
    if [ "$meta_user" != "$USER" ] || [ "$meta_home" != "$HOME" ]; then
        die "El respaldo pertenece a $meta_user ($meta_home), no a $USER ($HOME)"
    fi
    if [ "$AUTO" -ne 1 ]; then
        printf 'Se restaurará %s. No se desinstalarán paquetes. ¿Continuar? [s/N] ' "$dir"
        read -r resp
        case "$resp" in s|S|si|SI|sí|SÍ) ;; *) exit 0 ;; esac
    fi
    sudo -v
    while IFS=$'\t' read -r status path; do
        case "$status" in presente|ausente) ;; *) die "Estado inválido en manifest: $status" ;; esac
        ruta_permitida "$path" || die "Ruta no permitida en manifest: $path"
        if [ "$status" = presente ]; then
            src="$dir/archivos$path"
            sudo test -e "$src" || sudo test -L "$src" || die "Falta en el respaldo: $src"
            sudo mkdir -p "$(dirname "$path")"
            sudo rm -rf -- "$path"
            sudo cp -a "$src" "$path"
        else
            sudo rm -rf -- "$path"
        fi
        case "$path" in
            "$HOME"/*) [ ! -e "$path" ] || sudo chown -R "$USER:$(id -gn)" "$path" ;;
        esac
    done < "$dir/manifest.tsv"
    ok "Configuración restaurada desde $dir"
    warn "Los paquetes instalados no se quitaron. Cierra sesión para volver al entorno anterior."
}

[ -z "$RESTORE" ] || { restaurar; exit 0; }

cat <<EOF
Debian 13 + dwm $DWM_VERSION + Quickshell sobre X11
- Fuente dwm: $DWM_URL
- Quickshell y matugen: OBS home:AvengeMedia:danklinux
- Tokyo Night, picom, Kitty, Rofi, Dunst y colores desde el fondo
- Configuración: $CFG
- Respaldo previo y simulación APT sin eliminaciones
EOF

[ "$DRY" -eq 0 ] || { ok "Modo --seco: no se hicieron cambios"; exit 0; }
if [ "$AUTO" -ne 1 ]; then
    printf '¿Instalar ahora? [s/N] '
    read -r resp
    case "$resp" in s|S|si|SI|sí|SÍ) ;; *) exit 0 ;; esac
fi
# El payload se obtiene antes de tocar el sistema: no necesita sudo y así
# `--comprobar-payload` puede verificarlo sin instalar nada.
# Con `curl | bash` no hay archivo que leer: se baja payload.tar.gz del repo.
if [ -d "$SOURCE_DIR/payload" ]; then
    PAYLOAD="$SOURCE_DIR/payload"
elif [ -n "${SCRIPT_PATH:-}" ] && [ -f "$SCRIPT_PATH" ] && [ -r "$SCRIPT_PATH" ] &&
     grep -q '^__PAYLOAD_BELOW__$' "$SCRIPT_PATH"; then
    TMPDIR_OWN=$(mktemp -d)
    awk '/^__PAYLOAD_BELOW__$/{found=1;next} found' "$SCRIPT_PATH" |
        base64 -d | tar -xz -C "$TMPDIR_OWN"
    PAYLOAD="$TMPDIR_OWN/payload"
else
    [ -n "${PAYLOAD_URL:-}" ] || die "Ejecución por tubería sin PAYLOAD_URL"
    log "Descargando payload desde $PAYLOAD_URL"
    TMPDIR_OWN=$(mktemp -d)
    curl -fL --retry 3 -o "$TMPDIR_OWN/payload.tar.gz" "$PAYLOAD_URL"
    printf '%s  %s\n' "$PAYLOAD_SHA256" "$TMPDIR_OWN/payload.tar.gz" | sha256sum -c -
    tar -xzf "$TMPDIR_OWN/payload.tar.gz" -C "$TMPDIR_OWN"
    PAYLOAD="$TMPDIR_OWN/payload"
fi
[ -f "$PAYLOAD/dwm/x11-quickshell-ewmh.diff" ] || die "Payload incompleto"
[ -f "$PAYLOAD/dwm/config.def.h" ] || die "Falta config.def.h en el payload"
if [ "$CHECK_PAYLOAD" -eq 1 ]; then
    ok "Payload verificado: $(find "$PAYLOAD" -type f | wc -l) archivos en $PAYLOAD"
    exit 0
fi
sudo -v
mkdir -p "$STATE/respaldos"
LOG="$STATE/instalacion.log"
exec > >(tee -a "$LOG") 2>&1
log "Registro: $LOG"

BACKUP="$STATE/respaldos/$(date +%Y%m%d-%H%M%S)"
mkdir -p "$BACKUP/archivos"
printf 'usuario=%s\nhome=%s\nversion=%s\nfecha=%s\n' \
    "$USER" "$HOME" "$VERSION" "$(date --iso-8601=seconds)" > "$BACKUP/metadata"
: > "$BACKUP/manifest.tsv"
respalda() {
    local path=$1
    if sudo test -e "$path" || sudo test -L "$path"; then
        sudo mkdir -p "$BACKUP/archivos$(dirname "$path")"
        sudo cp -a "$path" "$BACKUP/archivos$path"
        printf 'presente\t%s\n' "$path" >> "$BACKUP/manifest.tsv"
    else
        printf 'ausente\t%s\n' "$path" >> "$BACKUP/manifest.tsv"
    fi
}
RUTAS=(
    "$CFG"
    "$HOME/.config/gtk-3.0/gtk.css" "$HOME/.config/gtk-3.0/dwm-colors.css" "$HOME/.config/gtk-3.0/settings.ini"
    "$HOME/.config/gtk-4.0/gtk.css" "$HOME/.config/gtk-4.0/dwm-colors.css" "$HOME/.config/gtk-4.0/settings.ini"
    "$HOME/.local/bin/fondo-tema" "$HOME/.local/bin/barra"
    "$WALLS/tokyo-night.png" "$STATE/fondo-actual"
    /usr/local/bin/dwm /usr/local/bin/dwm-quickshell-session
    /usr/share/xsessions/dwm-quickshell.desktop
    "$APT_LIST" "$APT_KEYRING" "$APT_PREF" /etc/lightdm
)
for ruta in "${RUTAS[@]}"; do respalda "$ruta"; done
dpkg-query -W -f='${binary:Package}\t${Version}\n' > "$BACKUP/paquetes-antes.tsv" 2>/dev/null || true
sudo chown -R "$USER:$(id -gn)" "$BACKUP"
printf '%s\n' "$BACKUP" > "$STATE/ultimo-respaldo"
ok "Respaldo: $BACKUP"

apt_run() { sudo env DEBIAN_FRONTEND=noninteractive apt-get "$@"; }
log "Preparando herramientas básicas"
apt_run update
apt_run install -y --no-remove ca-certificates curl wget gnupg git patch

log "Agregando el repo OBS oficial de Quickshell"
sudo install -d -m 0755 /etc/apt/keyrings /etc/apt/preferences.d
curl -fsSL --retry 3 "$OBS_KEY" | sudo gpg --dearmor --yes -o "$APT_KEYRING"
sudo chmod 0644 "$APT_KEYRING"
printf 'deb [signed-by=%s] %s /\n' "$APT_KEYRING" "$OBS_REPO" |
    sudo tee "$APT_LIST" >/dev/null
sudo tee "$APT_PREF" >/dev/null <<'EOF'
Package: quickshell quickshell-git matugen
Pin: release l=home:AvengeMedia:danklinux
Pin-Priority: 600

Package: *
Pin: release l=home:AvengeMedia:danklinux
Pin-Priority: 100
EOF
apt_run update

PAQUETES=(
    build-essential make gcc pkg-config python3
    libx11-dev libxft-dev libxinerama-dev
    xorg xinit x11-utils x11-xserver-utils xdotool wmctrl
    picom feh rofi dunst kitty
    quickshell matugen
    fonts-jetbrains-mono fonts-font-awesome arc-theme papirus-icon-theme
    pipewire-audio pulseaudio-utils lxpolkit xsettingsd
    librsvg2-bin xdg-user-dirs
)
if ! systemctl is-active --quiet display-manager 2>/dev/null; then
    PAQUETES+=(lightdm lightdm-gtk-greeter)
    DM_NUEVO=1
fi

log "Simulando la instalación de ${#PAQUETES[@]} paquetes"
apt-get -s install "${PAQUETES[@]}" > "$STATE/apt-simulacion.log" 2>&1 ||
    die "APT no pudo resolver paquetes; revisa $STATE/apt-simulacion.log"
if grep -q '^Remv ' "$STATE/apt-simulacion.log"; then
    grep '^Remv ' "$STATE/apt-simulacion.log" >&2
    die "La instalación eliminaría paquetes; no se instaló el escritorio"
fi
apt_run install -y --no-remove "${PAQUETES[@]}"
apt-cache policy quickshell matugen | tee "$STATE/versiones-apt.log"
ok "Paquetes instalados"

log "Instalando configuración privada"
mkdir -p "$CFG"/{dwm,quickshell,scripts,rofi,kitty,dunst,matugen/templates,xdg/matugen}
mkdir -p "$HOME/.config/gtk-3.0" "$HOME/.config/gtk-4.0" "$HOME/.local/bin" "$WALLS"
cp -an "$PAYLOAD/dwm/config.def.h" "$CFG/dwm/config.def.h"
cp -an "$PAYLOAD/quickshell/." "$CFG/quickshell/"
cp -an "$PAYLOAD/scripts/." "$CFG/scripts/"
cp -an "$PAYLOAD/rofi/." "$CFG/rofi/"
cp -an "$PAYLOAD/kitty/." "$CFG/kitty/"
cp -an "$PAYLOAD/dunst/." "$CFG/dunst/"
cp -an "$PAYLOAD/picom.conf" "$CFG/picom.conf"
cp -an "$PAYLOAD/matugen/templates/." "$CFG/matugen/templates/"
sed "s|@HOME@|$HOME|g" "$PAYLOAD/matugen/config.toml.in" > "$CFG/xdg/matugen/config.toml"
chmod +x "$CFG/scripts/"*
if [ "$NO_BLUR" -eq 1 ]; then
    sed -i 's/^backend = "glx";/backend = "xrender";/' "$CFG/picom.conf"
    sed -i 's/^blur-background = true;/blur-background = false;/' "$CFG/picom.conf"
fi

for gtkver in 3.0 4.0; do
    gtkdir="$HOME/.config/gtk-$gtkver"
    [ -f "$gtkdir/settings.ini" ] || cp "$PAYLOAD/gtk-settings.ini" "$gtkdir/settings.ini"
    if [ ! -f "$gtkdir/gtk.css" ]; then
        cp "$PAYLOAD/gtk.css" "$gtkdir/gtk.css"
    elif ! grep -q 'dwm-colors.css' "$gtkdir/gtk.css"; then
        printf '\n@import url("dwm-colors.css");\n' >> "$gtkdir/gtk.css"
    fi
done

enlace() {
    local nombre=$1 destino="$HOME/.local/bin/$1"
    if [ -L "$destino" ] || [ ! -e "$destino" ]; then
        ln -sfn "$CFG/scripts/$nombre" "$destino"
    else
        warn "No reemplazo $destino porque ya existe y no es un enlace"
    fi
}
enlace fondo-tema
enlace barra

log "Instalando la sesión X11"
sudo install -m 0755 "$CFG/scripts/dwm-session" /usr/local/bin/dwm-quickshell-session
sudo install -d -m 0755 /usr/share/xsessions
sudo tee /usr/share/xsessions/dwm-quickshell.desktop >/dev/null <<'EOF'
[Desktop Entry]
Name=dwm + Quickshell (X11)
Comment=dwm 6.8 oficial con barra Quickshell
Exec=/usr/local/bin/dwm-quickshell-session
Type=XSession
EOF

log "Descargando y verificando dwm $DWM_VERSION oficial"
mkdir -p "$STATE/src"
TAR="$STATE/src/dwm-$DWM_VERSION.tar.gz"
if [ ! -f "$TAR" ] || ! printf '%s  %s\n' "$DWM_SHA256" "$TAR" | sha256sum -c - >/dev/null 2>&1; then
    curl -fL --retry 3 -o "$TAR.tmp" "$DWM_URL"
    printf '%s  %s\n' "$DWM_SHA256" "$TAR.tmp" | sha256sum -c -
    mv "$TAR.tmp" "$TAR"
fi
BUILD="$STATE/build"
rm -rf -- "$BUILD"
mkdir -p "$BUILD"
tar -xzf "$TAR" -C "$BUILD"
cd "$BUILD/dwm-$DWM_VERSION"
git apply --check "$PAYLOAD/dwm/x11-quickshell-ewmh.diff"
git apply "$PAYLOAD/dwm/x11-quickshell-ewmh.diff"
cp "$CFG/dwm/config.def.h" config.def.h
make -j "$(nproc)"
sudo make install
cd "$HOME"
rm -rf -- "$BUILD"
dwm -v 2>&1 | grep -F "$DWM_VERSION" || die "dwm no reporta la versión $DWM_VERSION"
qs --version | tee "$STATE/quickshell-version.log"
ok "dwm compilado e instalado"

log "Creando fondo Tokyo Night y paleta matugen"
if [ ! -s "$WALLS/tokyo-night.png" ]; then
    if [ -f "$PAYLOAD/assets/tokyo-night.png" ]; then
        cp "$PAYLOAD/assets/tokyo-night.png" "$WALLS/tokyo-night.png"
    else
        rsvg-convert -w 1920 -h 1080 "$PAYLOAD/assets/tokyo-night.svg" -o "$WALLS/tokyo-night.png"
    fi
fi
FONDO=$(cat "$STATE/fondo-actual" 2>/dev/null || true)
[ -n "$FONDO" ] && [ -f "$FONDO" ] || FONDO="$WALLS/tokyo-night.png"
"$CFG/scripts/fondo-tema" "$FONDO"
for generado in "$CFG/quickshell/Theme.qml" "$CFG/rofi/colors.rasi" "$CFG/kitty/colors.conf" "$CFG/dunst/dunstrc" "$HOME/.config/gtk-3.0/dwm-colors.css"; do
    [ -s "$generado" ] || die "Matugen no generó $generado"
done
if grep -R -n '{{colors' "$CFG/quickshell/Theme.qml" "$CFG/rofi/colors.rasi" "$CFG/kitty/colors.conf" "$CFG/dunst/dunstrc"; then
    die "Quedaron variables de matugen sin procesar"
fi

if [ "$DM_NUEVO" -eq 1 ]; then
    sudo systemctl enable lightdm
    sudo systemctl set-default graphical.target
fi
printf '%s\n' "$VERSION" > "$STATE/version"
cat <<EOF

Instalación terminada.
  Respaldo: $BACKUP
  Registro: $LOG
  Sesión: dwm + Quickshell (X11)
  Atajos: Super+Enter terminal, Super+P aplicaciones, Super+Q cerrar,
          Super+Shift+P elegir fondo, Super+Ctrl+R reiniciar barra.

$( [ "$DM_NUEVO" -eq 1 ] && printf 'Reinicia para entrar por LightDM.' || printf 'Cierra sesión y elige dwm + Quickshell (X11) en tu gestor actual.' )

Restaurar configuración después:
  $SCRIPT_PATH --restaurar '$BACKUP'
No se desinstalan paquetes al restaurar.
EOF
exit 0
