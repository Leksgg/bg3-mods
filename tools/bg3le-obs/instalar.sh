#!/bin/sh
# Arreglo para usar bg3le cuando el juego se lanza con obs-gamecapture.
# Sin él, el juego se queda colgado al arrancar (ver bg3le-dlfix.c).
#
#   instalar.sh            compila la librería y la añade al lanzador de bg3le
#   instalar.sh --quitar   deja el lanzador de bg3le como venía y borra la librería
#
# Se ejecuta después de instalar bg3le, y otra vez cada vez que se actualice,
# porque su instalador reescribe el lanzador. No toca las opciones de
# lanzamiento de Steam, ni el overlay, ni OBS.
#
# BG3LE_DIR cambia la carpeta de bg3le (por defecto ~/.local/share/bg3le).
set -eu

aqui=$(cd "$(dirname "$0")" && pwd)
bg3le="${BG3LE_DIR:-${XDG_DATA_HOME:-$HOME/.local/share}/bg3le}"
lanzador="$bg3le/bin/bg3le-launch"
libreria="$bg3le/lib/libbg3le-dlfix.so"

if [ ! -f "$lanzador" ]; then
    echo "No encuentro el lanzador de bg3le en $lanzador. Instala bg3le primero." >&2
    exit 1
fi

if [ "${1:-}" = "--quitar" ]; then
    python3 -I - "$lanzador" quitar <<'EOF'
import re, sys
ruta = sys.argv[1]
texto = open(ruta, encoding="utf-8").read()
nuevo = re.sub(r"    # >>> bg3le-dlfix.*?    # <<< bg3le-dlfix\n", "", texto, flags=re.S)
if nuevo != texto:
    open(ruta, "w", encoding="utf-8").write(nuevo)
    print("Lanzador de bg3le restaurado.")
else:
    print("El lanzador de bg3le no tenía el arreglo.")
EOF
    rm -f "$libreria"
    echo "Arreglo quitado."
    exit 0
fi

if ! command -v gcc >/dev/null 2>&1; then
    echo "Hace falta gcc para compilar el arreglo." >&2
    exit 1
fi

# Se compila al lado y se renombra encima, para no dejar una librería a medias.
temporal="$bg3le/lib/.libbg3le-dlfix.$$"
gcc -O2 -fPIC -shared -fno-stack-protector -Wall -Wextra -Werror \
    -o "$temporal" "$aqui/bg3le-dlfix.c"
chmod 755 "$temporal"
mv "$temporal" "$libreria"
echo "Librería: $libreria"

python3 -I - "$lanzador" <<'EOF'
import sys
ruta = sys.argv[1]
texto = open(ruta, encoding="utf-8").read()
if "bg3le-dlfix" in texto:
    print("El lanzador de bg3le ya tenía el arreglo.")
    sys.exit(0)

# La línea del lanzador de bg3le que añade su librería a LD_PRELOAD.
ancla = '    LD_PRELOAD="${LD_PRELOAD:+$LD_PRELOAD:}$root/lib/libbg3le.so"\n'
if texto.count(ancla) != 1:
    sys.exit("El lanzador de bg3le no es como el de la versión 0.4.8: no lo toco. "
             "Revisa si esa versión todavía necesita el arreglo.")

bloque = (
    '    # >>> bg3le-dlfix (bg3-Mods-Items)\n'
    '    # Con la captura de OBS precargada, bg3le se cuelga al arrancar. Esta\n'
    '    # librería, puesta antes que la de OBS, lo evita. Sin OBS no se añade.\n'
    '    case "${LD_PRELOAD:-}" in\n'
    '        *libobs_glcapture*)\n'
    '            if [ -f "$root/lib/libbg3le-dlfix.so" ]; then\n'
    '                LD_PRELOAD="$root/lib/libbg3le-dlfix.so:$LD_PRELOAD"\n'
    '            fi\n'
    '            ;;\n'
    '    esac\n'
    '    # <<< bg3le-dlfix\n'
)
open(ruta, "w", encoding="utf-8").write(texto.replace(ancla, bloque + ancla))
print("Lanzador de bg3le actualizado: " + ruta)
EOF
