# BG3 Mods Items

Tres mods de Script Extender para Baldur's Gate 3, independientes entre sí:

- **BG3ModsItems (objetos a pedido):** una ventana dentro del juego donde buscas cualquier arma, armadura o pieza de equipo que ya exista en el juego y la añades al inventario del personaje que controlas. Los consumibles, la comida y la ropa de campamento no aparecen.
- **BG3DadoTrucado (dado trucado):** mientras está activo, las tiradas de todo tu grupo salen siempre 20 y los ataques que aciertan son críticos.
- **BG3PasoLigero (paso ligero):** mientras está activo, tu grupo corre más rápido fuera de combate. El movimiento en combate no cambia.

La documentación del proyecto (estado, decisiones, pendientes) está en el vault LksVault, en `02 Proyectos/BG3 Mods Items/`.

## Requisitos

- Script Extender con API v33 o superior:
  - En la versión nativa de Linux: [bg3le](https://github.com/lenonk/bg3le).
  - En Windows o con Proton: [bg3se](https://github.com/Norbyte/bg3se).
- No depende de otros mods.

## Uso de los objetos a pedido

- **Abrir o cerrar la ventana:** Ctrl + Shift + la letra «o». También vale Ctrl + Shift + el número cero, porque la letra y el número se confunden al leerlos. Otra forma: el comando `!objetos` en la consola de Script Extender.
- **Filtros:** busca por nombre, por lo que hace el objeto («fuerza», «sigilo», «+2») o por ID interno (`WPN_Longsword_1`), sin importar tildes ni mayúsculas, y filtra por tipo de pieza, por rareza y por característica (Fuerza, Destreza, Constitución, Inteligencia, Sabiduría o Carisma). Un objeto entra en una característica si la sube o si da bonificador o ventaja en sus tiradas de salvación o pruebas; un requisito («si tu Fuerza es menor de 13») no cuenta.
- **Cómo reconocer cada objeto:** cada fila lleva el icono del inventario. Al pasar el ratón por el icono o el nombre sale una ficha con lo que hace el objeto al equiparlo (daño o clase de armadura, efectos, pasivas y conjuros), la leyenda del juego, el ID interno y la plantilla. Un efecto que el mod no sabe traducir sale tal cual lo guarda el juego, detrás de «Efecto:».
- **Páginas:** la lista enseña 100 objetos por página, con los botones «Anterior» y «Siguiente».
- **Pedir un objeto:** elige la cantidad (de 1 a 20) y pulsa «Dar» en la fila del objeto.
- **Variantes:** algunos objetos tienen otra versión con el mismo nombre y aspecto, pero con otras estadísticas (una versión mejorada, por ejemplo). Salen en la lista con «(variante)» detrás del nombre; la ficha dice qué hace cada una. Escribe «variante» en el buscador para verlas todas.
- **Tipos del filtro:** armas cuerpo a cuerpo, armas a distancia, armaduras, ropa y atuendos (piezas de torso sin tipo de armadura), escudos, cascos, capas, guantes, botas, amuletos, anillos e instrumentos. El desplegable solo ofrece los tipos que tienen algún objeto.

## Uso del dado trucado

- **Qué cubre:** pruebas de habilidad (también las de diálogo y las pasivas), pruebas de característica, tiradas de salvación y tiradas de ataque. Los ataques que aciertan son críticos. La iniciativa y el daño no cambian.
- **A quién:** a todos los personajes del grupo, también a los que entren después. A quien sale del grupo se le quita.
- **Activar y desactivar:** nace activo. Ctrl + Shift + la letra «d» lo apaga o lo enciende para todo el grupo, y un aviso en pantalla dice cómo ha quedado durante unos segundos. El mismo aviso sale al entrar en la partida. El estado se guarda con la partida. También vale, en la consola del servidor de Script Extender, `!dado off`, `!dado on` y `!dado`.
- **Antes de desinstalarlo:** desactívalo y guarda. Los efectos se guardan con la partida, así que quitar el mod sin desactivarlo los deja puestos para siempre.

## Uso del paso ligero

- **Qué cambia:** la velocidad a la que corren los personajes del grupo fuera de combate: de 3,75 a 5,625 metros por segundo (una vez y media).
- **Qué no cambia:** el combate. Ahí el juego mueve a los personajes con otra velocidad, y lo que pueden andar en un turno depende de su movimiento, que el mod no toca. Tampoco cambian andar ni el sigilo.
- **A quién:** a todos los personajes del grupo, también a los que entren después. A quien sale del grupo se le devuelve su velocidad. Las invocaciones y los familiares no están incluidos. Un personaje cuya plantilla no corre a la velocidad normal (una forma animal, por ejemplo) se deja como está.
- **Activar y desactivar:** nace activo. Ctrl + Shift + la letra «v» lo apaga o lo enciende para todo el grupo, y un aviso en pantalla dice cómo ha quedado durante unos segundos. El mismo aviso sale al entrar en la partida. El estado se guarda con la partida. También vale, en la consola del servidor de Script Extender, `!paso off`, `!paso on` y `!paso`.
- **Desinstalarlo:** no deja rastro en la partida. El cambio vive en la memoria del juego: al quitar el mod y reiniciar el juego, todo corre a su velocidad.

## Estructura

```text
Mods/BG3ModsItems/
  meta.lsx                         identidad del mod (UUID, versión)
  ScriptExtender/Config.json       versión de SE pedida y tabla del mod
  ScriptExtender/Lua/
    BootstrapClient.lua            carga la ventana
    BootstrapServer.lua            carga la entrega
    Client/Ventana.lua             ventana IMGUI, atajo y comando de consola
    Server/Entrega.lua             valida el pedido y entrega: TemplateAddTo, o tabla de tesoro si es una variante
    Shared/Catalogo.lua            lógica pura: clasificar, buscar, limpiar descripciones, acotar cantidad
    Shared/Fuente.lua              lee del juego stats, plantillas, textos e iconos
    Shared/Efectos.lua             lógica pura: convierte los datos del objeto en las líneas de la ficha
    Shared/Tesoro.lua              lógica pura: entrega de una variante por sus stats, con una tabla de tesoro propia
    Shared/Canal.lua               canal de red entre cliente y servidor
Mods/BG3DadoTrucado/
  meta.lsx, ScriptExtender/Config.json
  ScriptExtender/Lua/
    BootstrapServer.lua            carga el dado
    BootstrapClient.lua            carga el interruptor
    Client/Interruptor.lua         el atajo de teclado y el aviso en pantalla
    Server/Trucar.lua              aplica los efectos al grupo y atiende el interruptor
    Shared/Canal.lua               canal de red entre cliente y servidor
    Shared/Dado.lua                lógica pura: qué efectos, a quién y cuándo
Mods/BG3PasoLigero/
  meta.lsx, ScriptExtender/Config.json
  ScriptExtender/Lua/
    BootstrapServer.lua            carga el paso ligero
    BootstrapClient.lua            carga el interruptor
    Client/Interruptor.lua         el atajo de teclado y el aviso en pantalla
    Server/Correr.lua              cambia la velocidad de carrera del grupo y atiende el interruptor
    Shared/Canal.lua               canal de red entre cliente y servidor
    Shared/Paso.lua                lógica pura: a quién se le cambia la carrera y cuándo se devuelve
tests/test_catalogo.lua            pruebas de Catalogo.lua sin el juego
tests/test_efectos.lua             pruebas de Efectos.lua sin el juego
tests/test_dado.lua                pruebas de Dado.lua sin el juego
tests/test_tesoro.lua              pruebas de Tesoro.lua sin el juego
tests/test_paso.lua                pruebas de Paso.lua sin el juego
tools/instalar-local.sh            copia los mods sueltos a la carpeta de bg3le
tools/bg3le-obs/                   arreglo para usar bg3le con obs-gamecapture
```

La entrega no se fía del cliente: el servidor solo acepta plantillas y variantes que estén en su propia lista de armas, armaduras y equipo, y solo entrega a un personaje del grupo. Si el personaje no es del grupo, el objeto va al anfitrión.

Una variante no se puede pedir por su plantilla, porque `TemplateAddTo` da las stats que trae la plantilla. Se entrega como lo hace el juego: una tabla de tesoro propia (`BG3MI_<stat>_x<cantidad>`) y `GenerateTreasure`. El juego marca al personaje como «tesoro ya generado» y con esa marca no genera nada más, así que el mod la quita antes y después de cada entrega. Las tablas viven en la memoria del juego y no se guardan con la partida.

## Desarrollo

```sh
luajit tests/test_catalogo.lua     # pruebas unitarias del catálogo
luajit tests/test_efectos.lua      # pruebas unitarias de los efectos
luajit tests/test_dado.lua         # pruebas unitarias del dado trucado
luajit tests/test_tesoro.lua       # pruebas unitarias de la entrega por stats
luajit tests/test_paso.lua         # pruebas unitarias del paso ligero
tools/instalar-local.sh            # copia el mod a ~/.local/share/bg3le/mods/Mods/
tools/instalar-local.sh --quitar   # lo quita
```

bg3le carga los mods sueltos de `~/.local/share/bg3le/mods/Mods/` sin que haga falta añadirlos al orden de carga. El registro de cada partida está en `~/.local/share/bg3le/logs/`.

## Si lanzas el juego con obs-gamecapture

Con bg3le 0.4.8, si el juego se lanza con `obs-gamecapture` y el Steam Overlay está activo, se queda colgado al arrancar: Steam dice «en ejecución» y no aparece ninguna ventana.

- **Causa:** bg3le pregunta a glibc por «el siguiente `dlsym` después de mí». La librería de captura de OBS reemplaza esa pregunta y la hace desde dentro de sí misma, así que glibc contesta «el siguiente después de OBS», que es el propio bg3le. bg3le acaba saltando a sí mismo sin fin.
- **Arreglo:** `tools/bg3le-obs/instalar.sh` compila una librería pequeña (`bg3le-dlfix.c`) y añade once líneas al lanzador de bg3le para cargarla antes que la de OBS. La librería pasa a glibc, sin intermediarios, las búsquedas que vienen de bg3le; todo lo demás sigue su camino de siempre.
- **Qué no toca:** las opciones de lanzamiento de Steam, el Steam Overlay y OBS. Si `obs-gamecapture` no está, la librería ni se carga.
- **Cuándo ejecutarlo:** después de instalar bg3le, y otra vez tras cada actualización de bg3le, porque su instalador reescribe el lanzador. Necesita `gcc`.
- **Quitar:** `tools/bg3le-obs/instalar.sh --quitar` deja el lanzador como venía.
- **Probado:** con un programa de prueba, fuera y dentro del contenedor de Steam y con la misma cadena de lanzamiento. Sin el arreglo se cuelga; con él da los mismos resultados que el Steam Overlay y bg3le solos. Con el juego real todavía no está probado.

## Pendiente

Para publicar el mod hay que empaquetarlo en un `.pak` (LSPK). Todavía no está hecho.
