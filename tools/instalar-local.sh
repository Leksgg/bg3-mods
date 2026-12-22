#!/bin/sh
# Copia el mod sin empaquetar a la carpeta donde bg3le carga los mods sueltos
# (~/.local/share/bg3le/mods/Mods/BG3ModsItems). Se copia, no se enlaza:
# el juego corre dentro del contenedor de Steam y puede no ver esta carpeta.
# Con --quitar, lo borra de ahí.
set -eu
raiz=$(cd "$(dirname "$0")/.." && pwd)
destino="${XDG_DATA_HOME:-$HOME/.local/share}/bg3le/mods/Mods/BG3ModsItems"

if [ "${1:-}" = "--quitar" ]; then
    rm -rf "$destino"
    echo "Quitado: $destino"
    exit 0
fi

mkdir -p "$(dirname "$destino")"
rm -rf "$destino"
cp -r "$raiz/Mods/BG3ModsItems" "$destino"
echo "Instalado en $destino"
