# BG3 Mods Items

Mod de Script Extender para Baldur's Gate 3. Abre una ventana dentro del juego donde buscas cualquier arma, armadura o pieza de equipo que ya exista en el juego y la añades al inventario del personaje que controlas. Los consumibles, la comida y la ropa de campamento no aparecen.

La documentación del proyecto (estado, decisiones, pendientes) está en el vault LksVault, en `02 Proyectos/BG3 Mods Items/`.

## Requisitos

- Script Extender con API v33 o superior:
  - En la versión nativa de Linux: [bg3le](https://github.com/lenonk/bg3le).
  - En Windows o con Proton: [bg3se](https://github.com/Norbyte/bg3se).
- No depende de otros mods.

## Uso

- **Abrir o cerrar la ventana:** `Ctrl+Shift+O`, o el comando `!objetos` en la consola de Script Extender.
- **Filtros:** busca por nombre o por ID interno (`WPN_Longsword_1`), sin importar tildes ni mayúsculas, y filtra por tipo (Armas, Armaduras, Equipo) y por rareza.
- **Cómo reconocer cada objeto:** cada fila lleva el icono del inventario. Al pasar el ratón por el icono o el nombre sale una ficha con la descripción del juego, el ID interno y la plantilla. Las estadísticas de daño o armadura no salen, porque esa ficha la dibuja el propio juego.
- **Pedir un objeto:** elige la cantidad (de 1 a 20) y pulsa «Dar» en la fila del objeto.
- **Qué se cuenta como cada tipo:**
  - Armaduras: las del torso y los escudos.
  - Equipo: casco, capa, guantes, botas, amuleto, anillo e instrumento.

## Estructura

```text
Mods/BG3ModsItems/
  meta.lsx                         identidad del mod (UUID, versión)
  ScriptExtender/Config.json       versión de SE pedida y tabla del mod
  ScriptExtender/Lua/
    BootstrapClient.lua            carga la ventana
    BootstrapServer.lua            carga la entrega
    Client/Ventana.lua             ventana IMGUI, atajo y comando de consola
    Server/Entrega.lua             valida el pedido y llama a TemplateAddTo
    Shared/Catalogo.lua            lógica pura: clasificar, buscar, limpiar descripciones, acotar cantidad
    Shared/Fuente.lua              lee del juego stats, plantillas, textos e iconos
    Shared/Canal.lua               canal de red entre cliente y servidor
tests/test_catalogo.lua            pruebas de Catalogo.lua sin el juego
tools/instalar-local.sh            copia el mod suelto a la carpeta de bg3le
```

La entrega no se fía del cliente: el servidor solo acepta plantillas que estén en su propia lista de armas, armaduras y equipo, y solo entrega a un personaje del grupo. Si el personaje no es del grupo, el objeto va al anfitrión.

## Desarrollo

```sh
luajit tests/test_catalogo.lua     # pruebas unitarias
tools/instalar-local.sh            # copia el mod a ~/.local/share/bg3le/mods/Mods/
tools/instalar-local.sh --quitar   # lo quita
```

bg3le carga los mods sueltos de `~/.local/share/bg3le/mods/Mods/` sin que haga falta añadirlos al orden de carga. El registro de cada partida está en `~/.local/share/bg3le/logs/`.

## Pendiente

Para publicar el mod hay que empaquetarlo en un `.pak` (LSPK). Todavía no está hecho.
