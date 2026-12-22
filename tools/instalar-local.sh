#!/bin/sh
# Copia los mods sin empaquetar a la carpeta donde bg3le carga los mods sueltos
# (~/.local/share/bg3le/mods/Mods/). Se copian, no se enlazan: el juego corre
# dentro del contenedor de Steam y puede no ver esta carpeta.
#
#   instalar-local.sh                    copia todos los mods del repositorio
#   instalar-local.sh BG3ModsItems       copia solo ese
#   instalar-local.sh --quitar [mod]     borra de ahí todos, o solo ese
#
# Antes de quitar BG3DadoTrucado hay que desactivarlo en la partida: sus
# efectos se guardan con ella.
set -eu
raiz=$(cd "$(dirname "$0")/.." && pwd)
destino="${XDG_DATA_HOME:-$HOME/.local/share}/bg3le/mods/Mods"

quitar=no
if [ "${1:-}" = "--quitar" ]; then
    quitar=si
    shift
fi

if [ "$#" -gt 0 ]; then
    mods="$*"
else
    mods=$(cd "$raiz/Mods" && ls)
fi

for mod in $mods; do
    if [ ! -d "$raiz/Mods/$mod" ]; then
        echo "No existe el mod $mod en $raiz/Mods" >&2
        exit 1
    fi
    rm -rf "${destino:?}/$mod"
    if [ "$quitar" = si ]; then
        echo "Quitado: $destino/$mod"
    else
        mkdir -p "$destino"
        cp -r "$raiz/Mods/$mod" "$destino/$mod"
        echo "Instalado en $destino/$mod"
    fi
done
