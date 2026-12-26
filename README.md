# BG3 Mods

Siete mods de Script Extender para Baldur's Gate 3: seis que cambian el juego y un menú común para ver y ajustar los otros seis. Son independientes entre sí: instalas solo los que quieras.

| Mod | Qué hace | Atajo | Estado |
| --- | --- | --- | --- |
| **BG3Menu** (menú de mods) | Una ventana con una sección por mod: cómo está cada uno, su atajo y sus ajustes | Ctrl + Shift + la letra «m» | Sin probar en el juego todavía |
| **BG3ModsItems** (objetos a pedido) | Una ventana dentro del juego para buscar cualquier arma, armadura o pieza de equipo que ya exista y añadirla a tu inventario | Ctrl + Shift + la letra «o» | Probado en el juego |
| **BG3DadoTrucado** (dado trucado) | Las tiradas de todo tu grupo salen siempre 20 y los ataques que aciertan son críticos | Ctrl + Shift + la letra «d» | Probado en el juego |
| **BG3PasoLigero** (paso ligero) | Tu grupo corre más rápido fuera de combate: al doble, o a la velocidad que elijas en el menú | Ctrl + Shift + la letra «v» | Probado en el juego |
| **BG3Reunion** (reunión) | Trae a todo tu grupo a tu lado, o te lleva con tu grupo enlazado al punto del cursor | Ctrl + Shift + la letra «r» y Ctrl + Shift + la letra «t» | Sin probar en el juego todavía |
| **BG3BotinSorpresa** (botín sorpresa) | Cada enemigo que mata tu grupo puede soltar un arma, una armadura o una pieza de equipo al azar; cuanto más rara, menos probable | Ctrl + Shift + la letra «b» | Sin probar en el juego todavía |
| **BG3Arena** (arena) | Invoca criaturas hostiles del juego junto a tu grupo, o en el punto del cursor, para pelear cuando quieras; después las retira | Ctrl + Shift + la letra «a» y Ctrl + Shift + la letra «e» | Sin probar en el juego todavía |

Todo se ha hecho y probado en la versión nativa de Linux con bg3le 0.4.8. En Windows no se ha probado.

Los cambios de cada entrega están en [CHANGELOG.md](CHANGELOG.md).

Para jugar no hace falta ninguna consola: todo se maneja con los atajos y con el menú. Los comandos que empiezan por `!` son de la consola de Script Extender, que es una herramienta aparte del juego (en bg3le, el programa de terminal `bg3lua`), y están pensados para desarrollar y diagnosticar.

## Requisitos

- Script Extender con API v33 o superior:
  - En la versión nativa de Linux: [bg3le](https://github.com/lenonk/bg3le).
  - En Windows o con Proton: [bg3se](https://github.com/Norbyte/bg3se).
- No dependen de otros mods.

## Instalación

Todavía no hay paquetes `.pak`. De momento los mods se instalan sueltos, en Linux y con bg3le:

```sh
git clone https://github.com/Leksgg/bg3-mods.git
cd bg3-mods
tools/instalar-local.sh                  # copia los siete mods
tools/instalar-local.sh BG3PasoLigero    # o solo el que digas
tools/instalar-local.sh --quitar         # los quita (también vale con un nombre)
```

Después abre el juego y carga una partida. bg3le carga los mods sueltos de `~/.local/share/bg3le/mods/Mods/` sin que haga falta añadirlos al orden de carga.

Antes de quitar el dado trucado, desactívalo en la partida y guarda: sus efectos se guardan con ella.

## Uso del menú de mods

Este mod está escrito y sus pruebas pasan, pero todavía no se ha probado dentro del juego. Lo que sigue es lo que debe hacer.

- **Abrir o cerrar:** Ctrl + Shift + la letra «m».
- **Qué enseña:** una sección por cada mod instalado, que empieza plegada (se abre al pulsar su nombre), con lo que hace, su atajo, cómo está ahora y sus ajustes. Al abrirse pregunta el estado al juego; el botón «Actualizar» lo vuelve a preguntar (por ejemplo, si has usado el atajo de un mod con el menú abierto).
- **Ajustes de cada mod:**

  | Mod | Qué se puede cambiar |
  | --- | --- |
  | Objetos a pedido | Nada: un botón abre su ventana |
  | Dado trucado | Activo o no |
  | Paso ligero | Activo o no, y la velocidad: 1,25, 1,5, 1,75, 2, 2,5 o 3 veces la normal |
  | Reunión | Nada: un botón reúne al grupo. El salto al cursor solo va con su atajo, porque necesita el cursor sobre el suelo |
  | Botín sorpresa | Activo o no, la probabilidad por enemigo (de 0 a 100), el peso de cada rareza (de 0 a 100; con 0 no cae) y la rareza mínima de los jefes. Un botón da un botín de prueba |
  | Arena | La distancia a la que aparecen las criaturas (de 2 a 18 metros). Un botón abre su ventana y otro limpia la arena |

- **Dónde se guarda:** cada cambio se aplica al momento y se guarda con la partida. Otra partida tiene sus propios ajustes.
- **Sin el menú:** los demás mods funcionan igual, con sus atajos y sus valores de partida. Y el menú solo enseña los mods que estén instalados.
- **Desinstalarlo:** no deja rastro en la partida. Los ajustes que cambiaste se quedan guardados en cada mod.

## Uso de los objetos a pedido

- **Qué incluye:** armas, armaduras y piezas de equipo. Los consumibles, la comida y la ropa de campamento no aparecen.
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

- **Qué cambia:** la velocidad a la que corren los personajes del grupo fuera de combate: de 3,75 a 7,5 metros por segundo (el doble). En el menú de mods se puede elegir otra: 1,25, 1,5, 1,75, 2, 2,5 o 3 veces la normal. La velocidad elegida se guarda con la partida.
- **Qué no cambia:** el combate. Ahí el juego mueve a los personajes con otra velocidad, y lo que pueden andar en un turno depende de su movimiento, que el mod no toca. Tampoco cambian andar ni el sigilo.
- **A quién:** a todos los personajes del grupo, también a los que entren después. A quien sale del grupo se le devuelve su velocidad. Las invocaciones y los familiares no están incluidos. Un personaje cuya plantilla no corre a la velocidad normal (una forma animal, por ejemplo) se deja como está.
- **Activar y desactivar:** nace activo. Ctrl + Shift + la letra «v» lo apaga o lo enciende para todo el grupo, y un aviso en pantalla dice cómo ha quedado durante unos segundos. El mismo aviso sale al entrar en la partida. El estado se guarda con la partida. También vale, en la consola del servidor de Script Extender, `!paso off`, `!paso on` y `!paso`.
- **Desinstalarlo:** no deja rastro en la partida. El cambio vive en la memoria del juego: al quitar el mod y reiniciar el juego, todo corre a su velocidad.

## Uso de la reunión

Este mod está escrito y sus pruebas unitarias pasan, pero todavía no se ha probado dentro del juego. Lo que sigue es lo que debe hacer.

- **Reunir al grupo:** Ctrl + Shift + la letra «r». Todos los personajes del grupo aparecen junto al que controlas, con sus invocaciones. Los muertos se quedan donde están.
- **Saltar al cursor:** apunta con el cursor a un punto del suelo y pulsa Ctrl + Shift + la letra «t». Viaja el personaje que controlas con los que lleve enlazados; los que hayas separado del grupo se quedan. El juego elige el sitio libre más cercano al punto, hasta 3 metros.
- **Cuándo no funciona:** si alguien del grupo está en combate, o si cerca del punto no hay sitio donde quepa el personaje. Un aviso en pantalla dice el motivo.
- **Consola:** `!reunir` y `!saltar x y z` en la del servidor; `!punto` en la del cliente escribe en el registro qué punto da el juego para el cursor.
- **Desinstalarlo:** no deja rastro en la partida.

## Uso del botín sorpresa

Este mod está escrito y sus pruebas unitarias pasan, pero todavía no se ha probado dentro del juego. Lo que sigue es lo que debe hacer.

- **Cuándo cae algo:** cada vez que tu grupo mata a un personaje, hay un 25 % de que suelte un objeto. Cuenta el golpe de cualquiera del grupo y el de sus invocaciones. Las invocaciones enemigas y los objetos que se rompen no sueltan nada.
- **Qué cae:** un arma, una armadura o una pieza de equipo de las que ya existen en el juego. De cada 100 objetos, unos 40 son comunes, 30 poco comunes, 18 raros, 9 muy raros y 3 legendarios. La ropa de campamento y los objetos de historia no caen.
- **Ajustes:** en el menú de mods se cambian la probabilidad por enemigo, el peso de cada rareza y la rareza mínima de los jefes, y hay un botón que da un botín de prueba. Se guardan con la partida.
- **Jefes:** un enemigo que el juego marca como jefe suelta siempre, y de rareza «Rara» hacia arriba.
- **A quién:** el objeto va al inventario del personaje que dio el golpe final (si fue una invocación, al de su dueño), con la notificación del juego y un aviso en pantalla que dice qué es y su rareza.
- **Activar y desactivar:** nace activo. Ctrl + Shift + la letra «b» lo apaga o lo enciende, y un aviso en pantalla dice cómo ha quedado. El mismo aviso sale al entrar en la partida. El estado se guarda con la partida.
- **Consola del servidor:** `!botin` dice cómo está; `!botin on` y `!botin off` lo encienden y lo apagan; `!botin 40` pone la probabilidad por enemigo (de 0 a 100) y la guarda con la partida; `!botin prueba` da un botín al anfitrión sin matar a nadie.
- **Desinstalarlo:** los objetos que ya cayeron se quedan en el inventario; no deja nada más en la partida.

## Uso de la arena

Este mod está escrito y sus pruebas pasan, pero todavía no se ha probado dentro del juego. Lo que sigue es lo que debe hacer.

- **Cuidado en modo Honor:** las criaturas que invocas matan de verdad. Si tu grupo cae, la partida de Honor se pierde como con cualquier otro combate.
- **Abrir o cerrar la ventana:** Ctrl + Shift + la letra «a».
- **Qué puedes invocar:** cualquier criatura del juego que tenga nombre: enemigos, animales y personajes. La lista enseña el nombre y el nivel, va por páginas de 100 y se busca por nombre o por ID interno, sin importar tildes ni mayúsculas. Los personajes jugables no salen.
- **Invocar:** elige la cantidad (de 1 a 10) y pulsa «Invocar» en la fila de la criatura. Aparecen a 6 metros de tu personaje, en corro si son varias, y son hostiles a todo tu grupo.
- **En el punto del cursor:** apunta a un punto del suelo y pulsa Ctrl + Shift + la letra «e». Repite ahí la última invocación que hiciste desde la ventana, con la misma cantidad.
- **Tope:** como mucho 30 criaturas de la arena vivas a la vez.
- **Limpiar:** el botón «Limpiar la arena», en la ventana y en el menú de mods, retira del juego todas las criaturas invocadas, vivas o muertas.
- **Ajustes:** en el menú de mods se cambia la distancia a la que aparecen, de 2 a 18 metros. Se guarda con la partida.
- **Con el botín sorpresa:** las criaturas de la arena también pueden soltar botín al morir.
- **Límites conocidos:** la hostilidad es entre cada criatura y los miembros de tu grupo en ese momento; no cambia la facción de nadie. Algunas plantillas del juego son figurantes de escenas y pueden no moverse ni pelear.
- **Desinstalarlo:** limpia antes la arena. Las criaturas se crean como temporales, así que no deberían guardarse con la partida.

## Estructura

```text
Mods/BG3Menu/
  meta.lsx, ScriptExtender/Config.json
  ScriptExtender/Lua/
    BootstrapClient.lua            carga el menú (este mod solo tiene lado de cliente)
    Client/Ventana.lua             la ventana, su atajo y los controles de cada sección
    Shared/Registro.lua            lógica pura: qué secciones hay, si valen y cómo se leen sus controles
Mods/BG3ModsItems/
  meta.lsx                         identidad del mod (UUID, versión)
  ScriptExtender/Config.json       versión de SE pedida y tabla del mod
  ScriptExtender/Lua/
    BootstrapClient.lua            carga la ventana
    BootstrapServer.lua            carga la entrega
    Client/Ventana.lua             ventana IMGUI, atajo, comando de consola y su sección del menú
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
    Client/Menu.lua                su sección del menú de mods
    Server/Trucar.lua              aplica los efectos al grupo y atiende el interruptor
    Shared/Canal.lua               canal de red entre cliente y servidor
    Shared/Dado.lua                lógica pura: qué efectos, a quién y cuándo
Mods/BG3PasoLigero/
  meta.lsx, ScriptExtender/Config.json
  ScriptExtender/Lua/
    BootstrapServer.lua            carga el paso ligero
    BootstrapClient.lua            carga el interruptor
    Client/Interruptor.lua         el atajo de teclado y el aviso en pantalla
    Client/Menu.lua                su sección del menú de mods
    Server/Correr.lua              cambia la velocidad de carrera del grupo y atiende el interruptor y la velocidad elegida
    Shared/Canal.lua               canal de red entre cliente y servidor
    Shared/Paso.lua                lógica pura: a quién se le cambia la carrera y cuándo se devuelve
Mods/BG3Reunion/
  meta.lsx, ScriptExtender/Config.json
  ScriptExtender/Lua/
    BootstrapServer.lua            carga los viajes
    BootstrapClient.lua            carga los atajos
    Client/Atajos.lua              los dos atajos, el punto del cursor, el aviso en pantalla y su sección del menú
    Server/Viajar.lua              teletransporta con las órdenes del juego y atiende la consola
    Shared/Canal.lua               canal de red entre cliente y servidor
    Shared/Viaje.lua               lógica pura: quién viaja, cuándo se puede y a dónde
Mods/BG3BotinSorpresa/
  meta.lsx, ScriptExtender/Config.json
  ScriptExtender/Lua/
    BootstrapServer.lua            carga el botín
    BootstrapClient.lua            carga el interruptor
    Client/Interruptor.lua         el atajo de teclado y los avisos en pantalla
    Client/Menu.lua                su sección del menú de mods
    Server/Soltar.lua              escucha cada muerte, entrega el objeto y atiende el interruptor y los ajustes
    Shared/Canal.lua               canales de red entre cliente y servidor
    Shared/Fuente.lua              lee del juego stats, plantillas y nombres
    Shared/Botin.lua               lógica pura: qué puede caer, a quién, con qué probabilidad y con qué ajustes
Mods/BG3Arena/
  meta.lsx, ScriptExtender/Config.json
  ScriptExtender/Lua/
    BootstrapServer.lua            carga la arena
    BootstrapClient.lua            carga la ventana
    Client/Ventana.lua             la ventana, los dos atajos, el aviso en pantalla y su sección del menú
    Server/Invocar.lua             crea las criaturas, las vuelve hostiles al grupo y las retira
    Shared/Canal.lua               canal de red entre cliente y servidor
    Shared/Fuente.lua              lee del juego las plantillas de personaje, con nombre, stats y nivel
    Shared/Arena.lua               lógica pura: el catálogo, dónde aparecen, cuántas caben y qué se retira
tests/test_catalogo.lua            pruebas de Catalogo.lua sin el juego
tests/test_efectos.lua             pruebas de Efectos.lua sin el juego
tests/test_dado.lua                pruebas de Dado.lua sin el juego
tests/test_tesoro.lua              pruebas de Tesoro.lua sin el juego
tests/test_paso.lua                pruebas de Paso.lua sin el juego
tests/test_viaje.lua               pruebas de Viaje.lua sin el juego
tests/test_botin.lua               pruebas de Botin.lua sin el juego
tests/test_arena.lua               pruebas de Arena.lua, y de la arena entera en un juego de mentira
tests/test_menu.lua                pruebas del menú: el registro, y el menú manejando los siete mods en un juego de mentira
tests/test_sintaxis.lua            revisa que el Lua de los mods valga para el Lua 5.4 del juego
tests/juego_falso.lua              el juego de mentira: carga el Lua de los mods con un Script Extender falso
tools/instalar-local.sh            copia los mods sueltos a la carpeta de bg3le
CHANGELOG.md                       cambios de cada entrega, por fecha
tools/bg3le-obs/                   arreglo para usar bg3le con obs-gamecapture
```

### Cómo sale un mod en el menú

El menú no conoce a los demás mods. Cada mod deja en su lado de cliente una variable global `SeccionMenu` con su título, su atajo, sus controles y dos funciones (`leer` y `cambiar`) que hablan con su propio servidor. Script Extender guarda los globales de cada mod en `Mods.<ModTable>`, y el menú recorre esa tabla la primera vez que se abre. Por eso no importa el orden de carga ni hace falta declarar dependencias. El formato está descrito al principio de `Mods/BG3Menu/ScriptExtender/Lua/Shared/Registro.lua`.

La entrega no se fía del cliente: el servidor solo acepta plantillas y variantes que estén en su propia lista de armas, armaduras y equipo, y solo entrega a un personaje del grupo. Si el personaje no es del grupo, el objeto va al anfitrión.

Una variante no se puede pedir por su plantilla, porque `TemplateAddTo` da las stats que trae la plantilla. Se entrega como lo hace el juego: una tabla de tesoro propia (`BG3MI_<stat>_x<cantidad>`) y `GenerateTreasure`. El juego marca al personaje como «tesoro ya generado» y con esa marca no genera nada más, así que el mod la quita antes y después de cada entrega. Las tablas viven en la memoria del juego y no se guardan con la partida.

## Desarrollo

```sh
luajit tests/test_catalogo.lua     # pruebas unitarias del catálogo
luajit tests/test_efectos.lua      # pruebas unitarias de los efectos
luajit tests/test_dado.lua         # pruebas unitarias del dado trucado
luajit tests/test_tesoro.lua       # pruebas unitarias de la entrega por stats
luajit tests/test_paso.lua         # pruebas unitarias del paso ligero
luajit tests/test_viaje.lua        # pruebas unitarias de la reunión
luajit tests/test_botin.lua        # pruebas unitarias del botín sorpresa
luajit tests/test_arena.lua        # pruebas de la arena, sola y con el mod cargado
luajit tests/test_menu.lua         # pruebas del menú de mods, solo y con los siete mods cargados
luajit tests/test_sintaxis.lua     # que ningún archivo use algo que el Lua del juego no admite
tools/instalar-local.sh            # copia los mods a ~/.local/share/bg3le/mods/Mods/
tools/instalar-local.sh --quitar   # los quita
```

Las pruebas cubren la lógica pura de cada mod (la carpeta `Shared/`) y no necesitan el juego ni conexión. Las del menú y las de la arena cargan además el Lua de cliente y de servidor de los mods en un juego de mentira (`tests/juego_falso.lua`) y manejan el menú de punta a punta; eso comprueba que el menú y cada mod se entienden, no que el Script Extender de verdad dibuje la ventana. Lo que toca el juego se prueba a mano dentro de él.

Las pruebas corren con LuaJIT, pero el Script Extender usa Lua 5.4, que no admite tildes ni «ñ» en los nombres de variables y funciones, ni algunas funciones antiguas. `tests/test_sintaxis.lua` revisa eso en todos los archivos de `Mods/`.

El juego vuelve a leer el Lua de los mods al cargar una partida: tras cambiar un mod, basta con instalarlo de nuevo y cargar, sin reiniciar el juego. El registro de cada partida está en `~/.local/share/bg3le/logs/`.

## Si lanzas el juego con obs-gamecapture

Con bg3le 0.4.8, si el juego se lanza con `obs-gamecapture` y el Steam Overlay está activo, se queda colgado al arrancar: Steam dice «en ejecución» y no aparece ninguna ventana.

- **Causa:** bg3le pregunta a glibc por «el siguiente `dlsym` después de mí». La librería de captura de OBS reemplaza esa pregunta y la hace desde dentro de sí misma, así que glibc contesta «el siguiente después de OBS», que es el propio bg3le. bg3le acaba saltando a sí mismo sin fin.
- **Arreglo:** `tools/bg3le-obs/instalar.sh` compila una librería pequeña (`bg3le-dlfix.c`) y añade once líneas al lanzador de bg3le para cargarla antes que la de OBS. La librería pasa a glibc, sin intermediarios, las búsquedas que vienen de bg3le; todo lo demás sigue su camino de siempre.
- **Qué no toca:** las opciones de lanzamiento de Steam, el Steam Overlay y OBS. Si `obs-gamecapture` no está, la librería ni se carga.
- **Cuándo ejecutarlo:** después de instalar bg3le, y otra vez tras cada actualización de bg3le, porque su instalador reescribe el lanzador. Necesita `gcc`.
- **Quitar:** `tools/bg3le-obs/instalar.sh --quitar` deja el lanzador como venía.
- **Probado:** con un programa de prueba, fuera y dentro del contenedor de Steam y con la misma cadena de lanzamiento. Sin el arreglo se cuelga; con él da los mismos resultados que el Steam Overlay y bg3le solos. También con el juego real: arranca con bg3le 0.4.8, el arreglo, la captura de OBS y el Steam Overlay cargados a la vez.

## Pendiente

- Probar el menú de mods, la reunión, el botín sorpresa y la arena dentro del juego.
- Empaquetar cada mod en un `.pak` (LSPK) y publicarlos como descarga.
- Añadir la licencia.
- Probar en Windows con bg3se.
