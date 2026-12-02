# Debian 13: dwm + Quickshell sobre X11

Instalador autocontenido para una PC con Debian 13 puro y un usuario con sudo.
No usa ButterRepo ni instala un dwm precompilado.

## Fuentes

- dwm 6.8: https://dl.suckless.org/dwm/dwm-6.8.tar.gz
  SHA-256 verificado por el instalador:
  bcf540589ad174d4073f4efa658828411e2f5ba63196cfaf6b71363700f590b7
- Quickshell y matugen: el repo OBS `home:AvengeMedia:danklinux` que enlaza
  la documentación oficial de Quickshell para Debian 13.
- La llave se guarda en `/etc/apt/keyrings/danklinux-obs.gpg` y la fuente usa
  `signed-by`: no queda como llave global de APT.
- El pin da prioridad al OBS solo para `quickshell`, `quickshell-git` y
  `matugen`; el resto de ese repo queda a prioridad 100.

## Qué instala

- dwm 6.8 oficial compilado en la máquina, con un parche propio para docks,
  `_NET_WM_STRUT`, `_NET_WM_STRUT_PARTIAL` y tags EWMH.
- Barra Quickshell por monitor: launcher, tags 1-9, tag activo, CPU, RAM,
  volumen, interfaz de red y reloj.
- X11, picom con blur `dual_kawase` y esquinas redondeadas, Kitty, Rofi,
  Dunst, Arc-Dark, Papirus y JetBrains Mono.
- Tokyo Night inicial y matugen para regenerar colores desde cualquier fondo.
- LightDM solo si no había un gestor de sesión activo. Si ya existe uno, no lo
  reemplaza: solo agrega la sesión `dwm + Quickshell (X11)`.
- Fondo SVG propio convertido a PNG local; no depende de fondos externos.

## Uso

Repositorio: https://github.com/Richiestone18/dwm-quickshell-debian

En la PC destino (Debian 13, usuario normal con sudo), dos formas:

    # 1) Descargar, dar permiso y ejecutar
    curl -fsSL https://raw.githubusercontent.com/Richiestone18/dwm-quickshell-debian/main/instalar-dwm-quickshell.sh -o instalar.sh
    chmod +x instalar.sh
    ./instalar.sh

    # 2) Sin guardar archivo: baja el payload del repo y verifica su sha256
    curl -fsSL https://raw.githubusercontent.com/Richiestone18/dwm-quickshell-debian/main/instalar-dwm-quickshell.sh | bash -s -- --si

No lo ejecutes con `sudo ./instalar.sh` ni como root: el script te rechaza y
pide sudo por dentro solo para lo que lo necesita (APT, /usr/local y
/usr/share/xsessions). Tampoco hace falta `sudo bash`.

Opciones:

    ./instalar-dwm-quickshell.sh --seco
    ./instalar-dwm-quickshell.sh --si
    ./instalar-dwm-quickshell.sh --sin-blur

`--sin-blur` selecciona `xrender` y desactiva blur para GPUs viejas o máquinas
virtuales; conserva las esquinas redondeadas.

Al terminar, reinicia si se instaló LightDM. Si ya había gestor de sesión,
cierra sesión y elige `dwm + Quickshell (X11)`.

## Atajos

- Super+Enter: Kitty.
- Super+P: aplicaciones con Rofi.
- Super+Q: cerrar ventana.
- Super+número: cambiar tag; Super+Shift+número: mover ventana al tag.
- Super+Shift+P: elegir fondo y regenerar colores.
- Super+Ctrl+R: reiniciar Quickshell.
- Super+Shift+B: mostrar u ocultar la barra interna de dwm (respaldo si
  Quickshell fallara).
- Super+Shift+Q: salir de dwm.
- F10/F11/F12: mute y volumen.

Desde terminal:

    fondo-tema /ruta/a/imagen.png
    barra restart
    barra log

Los fondos se guardan en `~/.local/share/wallpapers`. Se aceptan PNG, JPG,
JPEG y WEBP.

## Colores dinámicos

Matugen cambia Quickshell, Kitty, Rofi, Dunst y CSS de GTK3/GTK4. El borde de
dwm conserva el azul Tokyo Night compilado; no se recompila dwm al cambiar un
fondo. Matugen usa una configuración privada y no modifica una configuración
matugen ya existente de otro escritorio.

`fondo-tema` llama a matugen con `--source-color-index 0` y un color de
respaldo: sin eso, matugen intenta preguntar en la terminal qué color usar y
falla cuando lo ejecuta un script.

El fondo Tokyo Night va incluido como PNG de 1920x1080 ya renderizado; si
faltara se regenera desde el SVG con `rsvg-convert`.

Archivos principales:

    ~/.config/dwm-quickshell/
    ~/.config/dwm-quickshell/dwm/config.def.h
    ~/.config/dwm-quickshell/quickshell/
    ~/.config/dwm-quickshell/scripts/
    ~/.local/state/dwm-quickshell/

## Respaldo y reversión

Antes de cambiar archivos crea:

    ~/.local/state/dwm-quickshell/respaldos/AAAAMMDD-HHMMSS/

Guarda configuración, archivos de sesión, repo, llave y lista de versiones de
paquetes. Para restaurar:

    ./instalar-dwm-quickshell.sh --restaurar \
      ~/.local/state/dwm-quickshell/respaldos/AAAAMMDD-HHMMSS

La restauración recupera configuración y archivos, pero NO desinstala paquetes
APT ni elimina LightDM. Cierra sesión después de restaurar.

## Seguridad y límites

- Rechaza root, distribuciones que no sean Debian 13 puro y sistemas sin sudo.
- Simula APT antes de instalar y aborta si aparece cualquier `Remv`.
- Usa `apt-get --no-remove`; no hace `dist-upgrade`.
- No cambia NetworkManager, ifupdown, firewall, kernel ni firmware.
- No reinicia el equipo ni el gestor gráfico automáticamente.
- Reejecutar conserva archivos de configuración existentes (`cp -an`); los
  cambios manuales no se sobrescriben. El respaldo queda disponible.
- Los tags combinados se aproximan a EWMH usando el tag seleccionado más alto.
- La validación gráfica final debe hacerse en la PC destino: barra, struts,
  blur y combinaciones de GPU/monitor no se pueden garantizar desde CLI.

## Verificación realizada

Con `./verificar.sh` (opcional: `DWM_TAR=/ruta/dwm-6.8.tar.gz`):

- Sintaxis y ShellCheck limpios en instalador y scripts (ShellCheck 0.10.0).
- El parche aplica sin conflictos sobre el tar oficial de dwm 6.8.
- dwm compilado de verdad en un entorno aislado arm64 con Debian 13:
  `gcc 14.2.0`, 0 avisos y 0 errores, binario ELF AArch64 que reporta
  `dwm-6.8`.
- matugen 4.0.0 extraído del OBS, ejecutado con las plantillas del proyecto:
  generó Theme.qml, colors.rasi, kitty colors, dunstrc y CSS de GTK3/GTK4 sin
  dejar `{{colors}}` pendientes. Probado con una ruta que contiene espacios.
- `fondo-tema` ejecutado de punta a punta con HOME de prueba.
- `qmllint` 6.8.2: la sintaxis QML es válida con los módulos QtQuick reales.
  Quickshell trae sus módulos incrustados en el binario, así que qmllint avisa
  que no puede resolver `Quickshell`/`Quickshell.Io`; no son errores de
  sintaxis.
- Llave y repo del OBS probados en directorios aislados: `Label:
  home:AvengeMedia:danklinux`, candidatos Quickshell 0.3.2 y matugen 4.0.0.
- `metricas.sh` devuelve CPU, RAM, volumen y red reales en 4 líneas.

Aún no verificado, porque requiere una PC destino con sesión gráfica:

- Instalación APT completa en un Debian 13 limpio.
- Apariencia real de la barra, blur de picom y struts con la GPU y monitores
  concretos.
- Que Quickshell 0.3.2 cargue estos QML en ejecución (solo cabe validarlo ya
  instalado con `barra log`).

## Desarrollo

`src/installer.sh` es el instalador legible y `src/payload/` contiene los
archivos. Para regenerar el script autocontenido:

    ./build.sh

El contenido posterior a `__PAYLOAD_BELOW__` es un tar.gz en base64 con todos
los archivos necesarios; no se descargan archivos auxiliares del proyecto.
