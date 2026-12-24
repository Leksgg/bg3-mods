-- Pruebas de la arena, sin el juego: luajit tests/test_arena.lua
-- (desde la raíz del repositorio).
--
-- La primera parte prueba la lógica pura (Shared/Arena.lua). La segunda carga
-- el mod entero en un juego de mentira (tests/juego_falso.lua) y maneja su
-- ventana, sus atajos y su sección del menú de mods.

local Arena = dofile("Mods/BG3Arena/ScriptExtender/Lua/Shared/Arena.lua")
local Falso = dofile("tests/juego_falso.lua")

local fallos, pasadas = 0, 0

local function prueba(nombre, fn)
    local ok, err = pcall(fn)
    if ok then
        pasadas = pasadas + 1
    else
        fallos = fallos + 1
        print("FALLA: " .. nombre .. "\n  " .. tostring(err))
    end
end

local function igual(obtenido, esperado, que)
    if obtenido ~= esperado then
        error(string.format("%s: se esperaba «%s» y salió «%s»", que or "valor", tostring(esperado), tostring(obtenido)), 2)
    end
end

local function cerca(obtenido, esperado, que)
    if type(obtenido) ~= "number" or math.abs(obtenido - esperado) > 0.0001 then
        error(string.format("%s: se esperaba «%s» y salió «%s»", que or "valor", tostring(esperado), tostring(obtenido)), 2)
    end
end

local function fuenteCon(criaturas)
    return { criaturas = function() return criaturas end }
end

-- Un juego de mentira: el grupo está en (100, 5, 200) y todo el suelo vale,
-- salvo los puntos que se marquen como ocupados.
local function juegoFalso(opciones)
    opciones = opciones or {}
    local j = {
        miembros = opciones.grupo or { "ana", "eva" },
        elAnfitrion = opciones.anfitrion == nil and "ana" or opciones.anfitrion,
        plantillas = opciones.plantillas or { goblin = true, oso = true },
        donde = opciones.posicion == nil and { 100, 5, 200 } or opciones.posicion,
        ocupado = opciones.ocupado or function() return false end,
        fallaAlCrear = opciones.fallaAlCrear or function() return false end,
        elRegistro = opciones.registro or {},
        vivas = {},      -- identificador -> { plantilla, x, y, z, muerta }
        enemistades = {},
        borradas = {},
        creadas = 0,
    }
    j.grupo = function() return j.miembros end
    j.anfitrion = function() return j.elAnfitrion or nil end
    j.esCriatura = function(p) return j.plantillas[p] == true end
    j.posicion = function()
        if not j.donde then
            return nil
        end
        return j.donde[1], j.donde[2], j.donde[3]
    end
    j.suelo = function(x, y, z)
        if j.ocupado(x, y, z) then
            return nil
        end
        return x, y, z
    end
    j.crear = function(plantilla, x, y, z)
        j.creadas = j.creadas + 1
        if j.fallaAlCrear(j.creadas) then
            return nil
        end
        local id = "c" .. j.creadas
        j.vivas[id] = { plantilla = plantilla, x = x, y = y, z = z }
        return id
    end
    j.enemistar = function(criatura, personaje)
        j.enemistades[#j.enemistades + 1] = criatura .. ">" .. personaje
    end
    j.existe = function(c) return j.vivas[c] ~= nil end
    j.muerto = function(c) return j.vivas[c] ~= nil and j.vivas[c].muerta == true end
    j.borrar = function(c)
        j.borradas[#j.borradas + 1] = c
        j.vivas[c] = nil
    end
    j.registro = function() return j.elRegistro end
    return j
end

-- ------------------------------------------------------------- los valores

prueba("los valores de partida", function()
    igual(Arena.MAX_POR_VEZ, 10)
    igual(Arena.MAX_EN_PIE, 30)
    igual(Arena.DISTANCIA, 6)
    igual(Arena.DISTANCIA_MIN, 2)
    igual(Arena.DISTANCIA_MAX, 18)
    igual(Arena.SEPARACION, 1.5)
end)

prueba("la cantidad es un entero de 1 a 10; lo que se sale, se acota", function()
    igual(Arena.cantidadValida(1), 1)
    igual(Arena.cantidadValida(4), 4)
    igual(Arena.cantidadValida(10), 10)
    igual(Arena.cantidadValida(11), 10)
    igual(Arena.cantidadValida(500), 10)
    igual(Arena.cantidadValida(0), 1)
    igual(Arena.cantidadValida(-3), 1)
    igual(Arena.cantidadValida(3.9), 3)
    igual(Arena.cantidadValida("5"), 5)
    igual(Arena.cantidadValida(nil), 1)
    igual(Arena.cantidadValida("muchas"), 1)
    igual(Arena.cantidadValida(0 / 0), 1)
end)

prueba("la distancia es un entero de 2 a 18", function()
    igual(Arena.distanciaValida(2), 2)
    igual(Arena.distanciaValida(6), 6)
    igual(Arena.distanciaValida(18), 18)
    igual(Arena.distanciaValida("9"), 9)
    igual(Arena.distanciaValida(1), nil)
    igual(Arena.distanciaValida(19), nil)
    igual(Arena.distanciaValida(6.5), nil)
    igual(Arena.distanciaValida(nil), nil)
    igual(Arena.distanciaValida("lejos"), nil)
    igual(Arena.distanciaValida(0 / 0), nil)
end)

prueba("las coordenadas son tres números de verdad, y no el origen", function()
    local p = Arena.coordenadas({ 1.5, 2, -3 })
    igual(p[1], 1.5)
    igual(p[2], 2)
    igual(p[3], -3)
    igual(Arena.coordenadas({ 0, 0, 0 }), nil, "el origen es «sin punto»")
    igual(Arena.coordenadas({ 0, 0, 1 }) ~= nil, true)
    igual(Arena.coordenadas({ 1, 2 }), nil)
    igual(Arena.coordenadas({ 1, "dos", 3 }), nil)
    igual(Arena.coordenadas({ 1, 0 / 0, 3 }), nil)
    igual(Arena.coordenadas({ 1, math.huge, 3 }), nil)
    igual(Arena.coordenadas({ 1, 2, -math.huge }), nil)
    igual(Arena.coordenadas(nil), nil)
    igual(Arena.coordenadas(7), nil)
end)

prueba("el punto del cursor: el que toca, y si no vale, el del terreno", function()
    igual(Arena.punto({ Position = { 1, 2, 3 }, WorldPosition = { 4, 5, 6 } })[1], 1)
    igual(Arena.punto({ Position = { 0, 0, 0 }, WorldPosition = { 4, 5, 6 } })[1], 4)
    igual(Arena.punto({ WorldPosition = { 4, 5, 6 } })[3], 6)
    igual(Arena.punto({ Position = { 0, 0, 0 } }), nil)
    igual(Arena.punto({}), nil)
    igual(Arena.punto(nil), nil)
    -- Un cursor que falla al leerse no rompe nada.
    local roto = setmetatable({}, { __index = function() error("no se puede leer") end })
    igual(Arena.punto(roto), nil)
end)

-- ------------------------------------------------------------- el catálogo

prueba("el catálogo ordena por nombre, sin tildes ni mayúsculas, y luego por nivel", function()
    local lista = Arena.catalogo(fuenteCon({
        { plantilla = "t3", nombre = "Oso", stat = "Bear", nivel = 3 },
        { plantilla = "t1", nombre = "araña", stat = "Spider", nivel = 2 },
        { plantilla = "t4", nombre = "Árbol", stat = "Tree", nivel = 9 },
        { plantilla = "t5", nombre = "Oso", stat = "Bear_Big", nivel = 1 },
        { plantilla = "t2", nombre = "Ñu", stat = "Gnu", nivel = 1 },
    }))
    igual(#lista, 5)
    igual(lista[1].nombre, "araña")
    igual(lista[2].nombre, "Árbol")
    igual(lista[3].nombre, "Ñu", "la ñ cuenta como n")
    igual(lista[4].plantilla, "t5", "el oso de nivel 1, antes")
    igual(lista[5].plantilla, "t3")
    igual(lista[1].stat, "Spider")
    igual(lista[1].nivel, 2)
end)

prueba("quedan fuera las que no tienen nombre, las jugables y lo ilegible", function()
    local lista = Arena.catalogo(fuenteCon({
        { plantilla = "t1", nombre = "Goblin", stat = "Goblin", nivel = 1 },
        { plantilla = "t2", nombre = "", stat = "X", nivel = 1 },
        { plantilla = "t3", stat = "X", nivel = 1 },
        { plantilla = "t4", nombre = "Heroína", stat = "Hero", nivel = 1, jugador = true },
        { plantilla = "", nombre = "Sin plantilla", stat = "X", nivel = 1 },
        { nombre = "Sin plantilla", stat = "X", nivel = 1 },
        "no es una tabla",
        { plantilla = "t5", nombre = 7, stat = "X" },
    }))
    igual(#lista, 1)
    igual(lista[1].plantilla, "t1")
end)

prueba("dos plantillas iguales en nombre, stats y nivel se quedan en una, siempre la misma", function()
    local criaturas = {
        { plantilla = "t9", nombre = "Goblin", stat = "Goblin", nivel = 1 },
        { plantilla = "t2", nombre = "Goblin", stat = "Goblin", nivel = 1 },
        { plantilla = "t5", nombre = "Goblin", stat = "Goblin", nivel = 3 },
        { plantilla = "t6", nombre = "Goblin", stat = "Goblin_Caster", nivel = 1 },
    }
    local lista = Arena.catalogo(fuenteCon(criaturas))
    igual(#lista, 3)
    igual(lista[1].plantilla, "t2", "de las dos iguales, la primera por orden")
    igual(lista[2].plantilla, "t6", "otras stats, otra fila")
    igual(lista[3].plantilla, "t5", "otro nivel, otra fila")
    -- El orden de llegada no cambia el resultado.
    criaturas[1], criaturas[2] = criaturas[2], criaturas[1]
    igual(Arena.catalogo(fuenteCon(criaturas))[1].plantilla, "t2")
end)

prueba("un nivel que no vale queda sin nivel; sin stats, vacías", function()
    local lista = Arena.catalogo(fuenteCon({
        { plantilla = "t1", nombre = "A", nivel = 0 },
        { plantilla = "t2", nombre = "B", stat = "S", nivel = -2 },
        { plantilla = "t3", nombre = "C", stat = "S", nivel = "alto" },
        { plantilla = "t4", nombre = "D", stat = "S", nivel = 4.7 },
        { plantilla = "t5", nombre = "E", stat = "S" },
    }))
    igual(lista[1].nivel, nil)
    igual(lista[1].stat, "")
    igual(lista[2].nivel, nil)
    igual(lista[3].nivel, nil)
    igual(lista[4].nivel, 4, "sin decimales")
    igual(lista[5].nivel, nil)
    igual(Arena.textoNivel(4), "4")
    igual(Arena.textoNivel(nil), "-")
end)

prueba("sin criaturas el catálogo queda vacío", function()
    igual(#Arena.catalogo(fuenteCon({})), 0)
    igual(#Arena.catalogo({ criaturas = function() return nil end }), 0)
end)

local function catalogoDePrueba()
    return Arena.catalogo(fuenteCon({
        { plantilla = "t1", nombre = "Araña de fase", stat = "Spider_Phase", nivel = 5 },
        { plantilla = "t2", nombre = "Araña gigante", stat = "Spider_Giant", nivel = 3 },
        { plantilla = "t3", nombre = "Goblin guerrero", stat = "Goblin_Melee", nivel = 1 },
        { plantilla = "t4", nombre = "Oso lechuza", stat = "Owlbear", nivel = 7 },
    }))
end

prueba("se busca por nombre o por ID, sin tildes ni mayúsculas, con todas las palabras", function()
    local c = catalogoDePrueba()
    local r, total = Arena.buscar(c, "arana")
    igual(total, 2)
    igual(r[1].plantilla, "t1")
    igual(select(2, Arena.buscar(c, "ARAÑA")), 2)
    igual(select(2, Arena.buscar(c, "araña gigante")), 1)
    igual(select(2, Arena.buscar(c, "gigante araña")), 1, "en cualquier orden")
    igual(select(2, Arena.buscar(c, "owlbear")), 1, "por el ID de sus stats")
    igual(select(2, Arena.buscar(c, "goblin_melee")), 1)
    igual(select(2, Arena.buscar(c, "dragón")), 0)
    igual(select(2, Arena.buscar(c, "")), 4, "sin texto, todo")
    igual(select(2, Arena.buscar(c, nil)), 4)
    igual(select(2, Arena.buscar(c, "   ")), 4)
end)

prueba("la búsqueda va por páginas", function()
    local c = catalogoDePrueba()
    local r, total = Arena.buscar(c, "", 2, 0)
    igual(total, 4)
    igual(#r, 2)
    igual(r[1].plantilla, "t1")
    r = Arena.buscar(c, "", 2, 2)
    igual(#r, 2)
    igual(r[1].plantilla, "t3")
    r = Arena.buscar(c, "", 2, 3)
    igual(#r, 1)
    igual(r[1].plantilla, "t4")
    igual(#Arena.buscar(c, "", 2, 4), 0)
    igual(Arena.paginas(0, 100), 1)
    igual(Arena.paginas(1, 100), 1)
    igual(Arena.paginas(100, 100), 1)
    igual(Arena.paginas(101, 100), 2)
    igual(Arena.paginas(-5, 100), 1)
end)

-- --------------------------------------------------------------- invocar

prueba("una criatura aparece a la distancia elegida y hostil a todo el grupo", function()
    local j = juegoFalso()
    local a = Arena.nuevo(j)
    igual(a.distancia, 6, "nace con la distancia de partida")
    local r = a.invocar({ plantilla = "goblin", cantidad = 1, lider = "ana" })
    igual(r.ok, true)
    igual(r.accion, "invocar")
    igual(r.creadas, 1)
    igual(r.pedidas, 1)
    igual(r.enPie, 1)
    igual(j.vivas.c1.plantilla, "goblin")
    igual(j.vivas.c1.x, 106, "seis metros hacia el este")
    igual(j.vivas.c1.y, 5)
    igual(j.vivas.c1.z, 200)
    igual(#j.enemistades, 2)
    igual(j.enemistades[1], "c1>ana")
    igual(j.enemistades[2], "c1>eva")
    igual(j.elRegistro[1], "c1", "queda apuntada para poder retirarla")
end)

prueba("con otra distancia, aparece a esa", function()
    local j = juegoFalso()
    local a = Arena.nuevo(j)
    a.distancia = 12
    a.invocar({ plantilla = "goblin", lider = "ana" })
    igual(j.vivas.c1.x, 112)
end)

prueba("varias aparecen en corro alrededor del centro", function()
    local j = juegoFalso()
    local r = Arena.nuevo(j).invocar({ plantilla = "oso", cantidad = 4, lider = "ana" })
    igual(r.creadas, 4)
    igual(r.enPie, 4)
    cerca(j.vivas.c1.x, 107.5, "la primera, al este del centro")
    cerca(j.vivas.c1.z, 200)
    cerca(j.vivas.c2.x, 106, "la segunda, al sur")
    cerca(j.vivas.c2.z, 201.5)
    cerca(j.vivas.c3.x, 104.5)
    cerca(j.vivas.c3.z, 200)
    cerca(j.vivas.c4.x, 106)
    cerca(j.vivas.c4.z, 198.5)
    igual(#j.enemistades, 8, "cada una contra cada miembro")
    igual(#j.elRegistro, 4)
end)

prueba("si un hueco del corro no vale, esa aparece en el centro", function()
    local j = juegoFalso({ ocupado = function(x) return x > 107 end })
    local r = Arena.nuevo(j).invocar({ plantilla = "oso", cantidad = 2, lider = "ana" })
    igual(r.creadas, 2)
    cerca(j.vivas.c1.x, 106, "el hueco del este no valía")
    cerca(j.vivas.c2.x, 104.5)
end)

prueba("si al este no hay sitio, prueba al oeste, al sur y al norte", function()
    local oeste = juegoFalso({ ocupado = function(x) return x > 100 end })
    Arena.nuevo(oeste).invocar({ plantilla = "goblin", lider = "ana" })
    igual(oeste.vivas.c1.x, 94)
    igual(oeste.vivas.c1.z, 200)
    local sur = juegoFalso({ ocupado = function(x) return x ~= 100 end })
    Arena.nuevo(sur).invocar({ plantilla = "goblin", lider = "ana" })
    igual(sur.vivas.c1.x, 100)
    igual(sur.vivas.c1.z, 206)
    local norte = juegoFalso({ ocupado = function(x, _, z) return x ~= 100 or z > 200 end })
    Arena.nuevo(norte).invocar({ plantilla = "goblin", lider = "ana" })
    igual(norte.vivas.c1.z, 194)
end)

prueba("sin sitio en ninguna dirección no se invoca nada", function()
    local j = juegoFalso({ ocupado = function() return true end })
    local r = Arena.nuevo(j).invocar({ plantilla = "goblin", lider = "ana" })
    igual(r.ok, false)
    igual(r.motivo, "suelo")
    igual(j.creadas, 0)
end)

prueba("con un punto, aparecen ahí y no junto al personaje", function()
    local j = juegoFalso()
    local r = Arena.nuevo(j).invocar({ plantilla = "goblin", lider = "ana", punto = { 50, 2, 60 } })
    igual(r.ok, true)
    igual(j.vivas.c1.x, 50)
    igual(j.vivas.c1.y, 2)
    igual(j.vivas.c1.z, 60)
end)

prueba("un punto que no vale o sin sitio se rechaza con su motivo", function()
    local j = juegoFalso()
    local a = Arena.nuevo(j)
    igual(a.invocar({ plantilla = "goblin", lider = "ana", punto = { 0, 0, 0 } }).motivo, "punto")
    igual(a.invocar({ plantilla = "goblin", lider = "ana", punto = { 1, 2 } }).motivo, "punto")
    igual(a.invocar({ plantilla = "goblin", lider = "ana", punto = "ahí" }).motivo, "punto")
    igual(j.creadas, 0)
    local lleno = juegoFalso({ ocupado = function() return true end })
    igual(Arena.nuevo(lleno).invocar({ plantilla = "goblin", lider = "ana", punto = { 50, 2, 60 } }).motivo, "suelo")
end)

prueba("solo se invoca una plantilla de criatura del juego", function()
    local j = juegoFalso()
    local a = Arena.nuevo(j)
    igual(a.invocar({ plantilla = "espada", lider = "ana" }).motivo, "criatura")
    igual(a.invocar({ plantilla = nil, lider = "ana" }).motivo, "criatura")
    igual(a.invocar({ plantilla = 7, lider = "ana" }).motivo, "criatura")
    igual(a.invocar(nil).motivo, "criatura")
    igual(a.invocar("goblin").motivo, "criatura")
    igual(j.creadas, 0)
end)

prueba("se invoca junto a un personaje del grupo; sin decir cuál, junto al anfitrión", function()
    local j = juegoFalso()
    local a = Arena.nuevo(j)
    igual(a.lider("eva"), "eva")
    igual(a.lider("intruso"), nil, "uno de fuera no vale")
    igual(a.lider(nil), "ana", "el anfitrión")
    igual(a.invocar({ plantilla = "goblin", lider = "intruso" }).motivo, "personaje")
    igual(a.invocar({ plantilla = "goblin" }).ok, true)
    local sinAnfitrion = Arena.nuevo(juegoFalso({ anfitrion = false }))
    igual(sinAnfitrion.lider(nil), nil)
    igual(sinAnfitrion.invocar({ plantilla = "goblin" }).motivo, "personaje")
    local anfitrionFuera = Arena.nuevo(juegoFalso({ anfitrion = "otro" }))
    igual(anfitrionFuera.lider(nil), nil, "un anfitrión que no está en el grupo")
end)

prueba("si no se sabe dónde está el personaje no se invoca", function()
    local j = juegoFalso({ posicion = false })
    local r = Arena.nuevo(j).invocar({ plantilla = "goblin", lider = "ana" })
    igual(r.motivo, "personaje")
    igual(j.creadas, 0)
end)

prueba("la cantidad pedida se acota a diez", function()
    local j = juegoFalso()
    local r = Arena.nuevo(j).invocar({ plantilla = "goblin", cantidad = 50, lider = "ana" })
    igual(r.pedidas, 10)
    igual(r.creadas, 10)
    local uno = Arena.nuevo(juegoFalso()).invocar({ plantilla = "goblin", cantidad = "muchas", lider = "ana" })
    igual(uno.pedidas, 1)
end)

prueba("si el juego no crea alguna, se dice cuántas salieron", function()
    local j = juegoFalso({ fallaAlCrear = function(n) return n == 2 end })
    local r = Arena.nuevo(j).invocar({ plantilla = "goblin", cantidad = 3, lider = "ana" })
    igual(r.ok, true)
    igual(r.creadas, 2)
    igual(r.pedidas, 3)
    igual(#j.elRegistro, 2)
    igual(#j.enemistades, 4, "solo las que existen")
    local ninguna = juegoFalso({ fallaAlCrear = function() return true end })
    local s = Arena.nuevo(ninguna).invocar({ plantilla = "goblin", cantidad = 3, lider = "ana" })
    igual(s.ok, false)
    igual(s.motivo, "crear")
    igual(#ninguna.elRegistro, 0)
end)

prueba("no se pasa del tope de criaturas en pie", function()
    local j = juegoFalso()
    local a = Arena.nuevo(j)
    for _ = 1, 3 do
        igual(a.invocar({ plantilla = "goblin", cantidad = 10, lider = "ana" }).ok, true)
    end
    local r = a.invocar({ plantilla = "goblin", cantidad = 1, lider = "ana" })
    igual(r.ok, false)
    igual(r.motivo, "tope")
    igual(r.enPie, 30)
    igual(j.creadas, 30, "no se creó ninguna más")
    -- Al morir algunas, vuelve a haber sitio para esas, y no para más.
    j.vivas.c1.muerta = true
    j.vivas.c2.muerta = true
    igual(a.invocar({ plantilla = "goblin", cantidad = 3, lider = "ana" }).motivo, "tope")
    local s = a.invocar({ plantilla = "goblin", cantidad = 2, lider = "ana" })
    igual(s.ok, true)
    igual(s.enPie, 30)
end)

-- ------------------------------------------------------- contar y limpiar

prueba("en pie cuenta las vivas y olvida las que ya no existen", function()
    local j = juegoFalso()
    local a = Arena.nuevo(j)
    a.invocar({ plantilla = "goblin", cantidad = 4, lider = "ana" })
    igual(a.enPie(), 4)
    j.vivas.c2.muerta = true
    igual(a.enPie(), 3, "una muerta no está en pie")
    igual(#j.elRegistro, 4, "pero sigue apuntada: queda el cadáver")
    j.vivas.c3 = nil
    igual(a.enPie(), 2)
    igual(#j.elRegistro, 3, "la que ya no existe se olvida")
    igual(j.elRegistro[1], "c1")
    igual(j.elRegistro[2], "c2")
    igual(j.elRegistro[3], "c4")
end)

prueba("el registro es el de la partida: lo que ya había se cuenta", function()
    local j = juegoFalso({ registro = { "vieja", "fantasma" } })
    j.vivas.vieja = { plantilla = "oso" }
    local a = Arena.nuevo(j)
    igual(a.enPie(), 1, "la que sigue en el juego")
    igual(#j.elRegistro, 1)
    a.invocar({ plantilla = "goblin", lider = "ana" })
    igual(#j.elRegistro, 2)
    igual(a.enPie(), 2)
end)

prueba("limpiar retira todas, vivas y muertas, y vacía el registro", function()
    local j = juegoFalso()
    local a = Arena.nuevo(j)
    a.invocar({ plantilla = "goblin", cantidad = 3, lider = "ana" })
    j.vivas.c2.muerta = true
    local r = a.limpiar()
    igual(r.ok, true)
    igual(r.accion, "limpiar")
    igual(r.retiradas, 3)
    igual(#j.borradas, 3)
    igual(#j.elRegistro, 0)
    igual(a.enPie(), 0)
    igual(a.limpiar().retiradas, 0, "y otra vez no hay nada")
end)

prueba("limpiar no intenta borrar lo que ya no existe", function()
    -- Recién cargada la partida: el registro trae una que el juego no guardó.
    local j = juegoFalso({ registro = { "fantasma", "real" } })
    j.vivas.real = { plantilla = "oso" }
    local r = Arena.nuevo(j).limpiar()
    igual(r.retiradas, 1)
    igual(#j.borradas, 1)
    igual(j.borradas[1], "real")
    igual(#j.elRegistro, 0)
end)

prueba("atender reparte los pedidos y rechaza lo que no entiende", function()
    local j = juegoFalso()
    local a = Arena.nuevo(j)
    igual(a.atender({ accion = "invocar", plantilla = "goblin", lider = "ana" }).creadas, 1)
    igual(a.atender({ accion = "limpiar" }).retiradas, 1)
    igual(a.atender({ accion = "bailar" }).motivo, "accion")
    igual(a.atender(nil).motivo, "accion")
    igual(a.atender("limpiar").ok, false)
end)

-- --------------------------------------------------------------- los avisos

prueba("cada respuesta tiene su aviso", function()
    igual(Arena.mensaje(nil), "No hubo respuesta del juego.")
    igual(Arena.mensaje({ ok = true, accion = "invocar", creadas = 3, pedidas = 3 }, "Goblin"), "Invocadas: 3 x Goblin. Son hostiles.")
    igual(Arena.mensaje({ ok = true, accion = "invocar", creadas = 2, pedidas = 3 }, "Goblin"), "Invocadas 2 de 3: Goblin. El juego no pudo crear las demás.")
    igual(Arena.mensaje({ ok = true, accion = "invocar", creadas = 1, pedidas = 1 }), "Invocadas: 1 x criatura. Son hostiles.")
    igual(Arena.mensaje({ ok = true, accion = "invocar", creadas = 1, pedidas = 1 }, ""), "Invocadas: 1 x criatura. Son hostiles.")
    igual(Arena.mensaje({ ok = true, accion = "limpiar", retiradas = 4 }), "Arena limpia: 4 criatura(s) retirada(s).")
    igual(Arena.mensaje({ ok = true, accion = "limpiar", retiradas = 0 }), "No había nada que limpiar.")
    igual(Arena.mensaje({ ok = true, accion = "limpiar" }), "No había nada que limpiar.")
    igual(Arena.mensaje({ ok = false, motivo = "tope", enPie = 30 }), "Ya hay 30 criaturas de la arena en pie y el tope es 30. Acaba con ellas o limpia la arena.")
    igual(Arena.mensaje({ ok = false, motivo = "criatura" }), "Esa criatura no existe en el juego.")
    igual(Arena.mensaje({ ok = false, motivo = "personaje" }), "No encuentro a tu personaje en el grupo.")
    igual(Arena.mensaje({ ok = false, motivo = "punto" }), "Apunta con el cursor a un punto del suelo.")
    igual(Arena.mensaje({ ok = false, motivo = "suelo" }), "No hay sitio cerca donde ponerlas. Prueba en otro lugar.")
    igual(Arena.mensaje({ ok = false, motivo = "crear" }), "El juego no pudo crear esa criatura. Prueba con otra.")
    igual(Arena.mensaje({ ok = false, motivo = "elegir" }), "Elige antes una criatura en la ventana de la arena.")
    igual(Arena.mensaje({ ok = false, motivo = "accion" }), "El juego no entendió la orden.")
    igual(Arena.mensaje({ ok = false, motivo = "error" }), "No se pudo invocar.")
    igual(Arena.mensaje({ ok = false }), "No se pudo invocar.")
end)

-- ------------------------------------------- el mod entero en un juego falso

local ANA = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
local LUIS = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"

-- Lo que la arena leería del juego: 130 criaturas, para tener dos páginas.
local function fuenteDeArena()
    local criaturas = {
        { plantilla = "p-oso", nombre = "Oso lechuza", stat = "Owlbear", nivel = 7 },
        { plantilla = "p-goblin", nombre = "Goblin guerrero", stat = "Goblin_Melee", nivel = 1 },
    }
    for n = 1, 128 do
        criaturas[#criaturas + 1] = { plantilla = string.format("p-rata-%03d", n), nombre = string.format("Rata %03d", n), stat = "Rat", nivel = 1 }
    end
    local validas = {}
    for _, c in ipairs(criaturas) do
        validas[c.plantilla] = true
    end
    return {
        criaturas = function() return criaturas end,
        esCriatura = function(plantilla) return validas[plantilla] == true end,
    }
end

local function juego()
    local mundo = Falso.nuevo({
        grupo = { ANA, LUIS },
        sustitutos = { ["BG3Arena/Shared/Fuente.lua"] = fuenteDeArena() },
    })
    mundo.cargar("BG3Arena")
    mundo.cargar("BG3Menu")
    return mundo
end

local function abrirArena(mundo)
    mundo.atajo("A")
    local ventana = mundo.ventanas["Arena"]
    assert(ventana ~= nil, "el atajo no abrió la ventana de la arena")
    return ventana
end

local function cuantas(mundo)
    local n = 0
    for _ in pairs(mundo.criaturas) do
        n = n + 1
    end
    return n
end

local function sinErrores(mundo)
    igual(table.concat(mundo.errores, " | "), "", "errores en el registro")
    igual(table.concat(mundo.avisos, " | "), "", "avisos en el registro")
end

prueba("el atajo abre la ventana con el catálogo por páginas", function()
    local mundo = juego()
    local ventana = abrirArena(mundo)
    igual(ventana.Open, true)
    assert(string.find(Falso.textos(ventana), "130 criaturas. Página 1 de 2.", 1, true), Falso.textos(ventana))
    assert(string.find(Falso.textos(ventana), "0 criatura(s) de la arena en pie.", 1, true))
    assert(string.find(Falso.textos(ventana), "cuidado en modo Honor", 1, true), "avisa del modo Honor")
    igual(Falso.buscar(ventana, "boton", "< Anterior").Disabled, true)
    igual(Falso.buscar(ventana, "boton", "Siguiente >").Disabled, false)
    assert(Falso.buscar(ventana, "boton", "Invocar##p-goblin") ~= nil, "el goblin sale en la primera página")
    Falso.buscar(ventana, "boton", "Siguiente >").OnClick()
    assert(string.find(Falso.textos(ventana), "Página 2 de 2.", 1, true))
    igual(Falso.buscar(ventana, "boton", "Siguiente >").Disabled, true)
    igual(Falso.buscar(ventana, "boton", "Invocar##p-goblin"), nil)
    mundo.atajo("A")
    igual(ventana.Open, false)
    sinErrores(mundo)
end)

prueba("el buscador filtra la lista y vuelve a la primera página", function()
    local mundo = juego()
    local ventana = abrirArena(mundo)
    Falso.buscar(ventana, "boton", "Siguiente >").OnClick()
    local campo = Falso.buscar(ventana, "campo", "Buscar")
    campo.Text = "oso"
    campo.OnChange(campo, "oso")
    assert(string.find(Falso.textos(ventana), "1 criaturas. Página 1 de 1.", 1, true), Falso.textos(ventana))
    assert(string.find(Falso.textos(ventana), "Oso lechuza", 1, true))
    assert(string.find(Falso.textos(ventana), "Nivel 7", 1, true))
    campo.Text = "dragón"
    campo.OnChange(campo, "dragón")
    assert(string.find(Falso.textos(ventana), "Nada coincide con esa búsqueda.", 1, true))
    -- Una búsqueda con dos páginas, hecha desde la segunda, enseña la primera.
    campo.Text = ""
    campo.OnChange(campo, "")
    Falso.buscar(ventana, "boton", "Siguiente >").OnClick()
    campo.Text = "rata"
    campo.OnChange(campo, "rata")
    assert(string.find(Falso.textos(ventana), "128 criaturas. Página 1 de 2.", 1, true), Falso.textos(ventana))
end)

prueba("al volver a abrir la ventana, la cuenta de criaturas se pone al día", function()
    local mundo = juego()
    local ventana = abrirArena(mundo)
    Falso.buscar(ventana, "boton", "Invocar##p-oso").OnClick()
    assert(string.find(Falso.textos(ventana), "1 criatura(s) de la arena en pie.", 1, true))
    mundo.atajo("A")
    -- Con la ventana cerrada, la criatura muere.
    for _, criatura in pairs(mundo.criaturas) do
        criatura.muerta = true
    end
    mundo.atajo("A")
    igual(ventana.Open, true)
    assert(string.find(Falso.textos(ventana), "0 criatura(s) de la arena en pie.", 1, true), Falso.textos(ventana))
end)

prueba("el botón «Invocar» crea las criaturas junto a tu personaje, hostiles y temporales", function()
    local mundo = juego()
    local ventana = abrirArena(mundo)
    Falso.buscar(ventana, "numero", "Cantidad").Value = { 3, 0, 0, 0 }
    Falso.buscar(ventana, "boton", "Invocar##p-goblin").OnClick()
    igual(cuantas(mundo), 3)
    for _, criatura in pairs(mundo.criaturas) do
        igual(criatura.plantilla, "p-goblin")
        igual(criatura.temporal, 1)
        assert(math.abs(criatura.x - 106) <= 1.5001 and math.abs(criatura.z - 200) <= 1.5001, "a seis metros, en corro")
    end
    local enemistades = mundo.ordenesDe("SetRelationTemporaryHostile")
    igual(#enemistades, 6, "tres criaturas contra dos del grupo")
    local contra = { [ANA] = 0, [LUIS] = 0 }
    for _, orden in ipairs(enemistades) do
        assert(mundo.criaturas[orden[1]] ~= nil, "primero va la criatura: " .. tostring(orden[1]))
        contra[orden[2]] = contra[orden[2]] + 1
    end
    igual(contra[ANA], 3)
    igual(contra[LUIS], 3)
    igual(#mundo.servidor.BG3Arena.PersistentVars.criaturas, 3, "guardadas con la partida")
    assert(string.find(Falso.textos(ventana), "Invocadas: 3 x Goblin guerrero. Son hostiles.", 1, true), Falso.textos(ventana))
    assert(string.find(Falso.textos(ventana), "3 criatura(s) de la arena en pie.", 1, true))
    sinErrores(mundo)
end)

prueba("el servidor no crea una plantilla que no sea una criatura", function()
    local mundo = juego()
    abrirArena(mundo)
    local respuesta
    mundo.mods.BG3Arena.Ext.Require("Shared/Canal.lua").Arena:RequestToServer(
        { accion = "invocar", plantilla = "p-espada", cantidad = 5, lider = ANA },
        function(r) respuesta = r end)
    igual(respuesta.resultado.ok, false)
    igual(respuesta.resultado.motivo, "criatura")
    igual(cuantas(mundo), 0)
end)

prueba("«Limpiar la arena» las retira y vacía lo guardado", function()
    local mundo = juego()
    local ventana = abrirArena(mundo)
    Falso.buscar(ventana, "numero", "Cantidad").Value = { 4, 0, 0, 0 }
    Falso.buscar(ventana, "boton", "Invocar##p-oso").OnClick()
    igual(cuantas(mundo), 4)
    Falso.buscar(ventana, "boton", "Limpiar la arena").OnClick()
    igual(cuantas(mundo), 0)
    igual(#mundo.ordenesDe("SetOnStage"), 4, "antes de borrarlas, fuera de escena")
    igual(#mundo.servidor.BG3Arena.PersistentVars.criaturas, 0)
    assert(string.find(Falso.textos(ventana), "Arena limpia: 4 criatura(s) retirada(s).", 1, true))
    assert(string.find(Falso.textos(ventana), "0 criatura(s) de la arena en pie.", 1, true))
    sinErrores(mundo)
end)

prueba("el atajo del cursor repite la última invocación donde apuntas", function()
    local mundo = juego()
    local ventana = abrirArena(mundo)
    Falso.buscar(ventana, "numero", "Cantidad").Value = { 1, 0, 0, 0 }
    Falso.buscar(ventana, "boton", "Invocar##p-oso").OnClick()
    mundo.atajo("A")
    mundo.cursor = { Position = { 40, 3, 70 } }
    mundo.atajo("E")
    igual(cuantas(mundo), 2)
    local enElCursor = 0
    for _, criatura in pairs(mundo.criaturas) do
        if criatura.x == 40 and criatura.y == 3 and criatura.z == 70 then
            enElCursor = enElCursor + 1
            igual(criatura.plantilla, "p-oso")
        end
    end
    igual(enElCursor, 1)
    -- Con la ventana cerrada, el resultado sale en un aviso aparte.
    local aviso = mundo.ventanas["Aviso de la arena"]
    assert(aviso ~= nil and aviso.Open, "sale el aviso")
    assert(string.find(Falso.textos(aviso), "Invocadas: 1 x Oso lechuza. Son hostiles.", 1, true), Falso.textos(aviso))
    mundo.esperar()
    igual(aviso.Open, false, "y se quita solo")
    sinErrores(mundo)
end)

prueba("el atajo del cursor avisa si no hay nada elegido o no apuntas al suelo", function()
    local mundo = juego()
    mundo.atajo("E")
    local aviso = mundo.ventanas["Aviso de la arena"]
    assert(string.find(Falso.textos(aviso), "Elige antes una criatura en la ventana de la arena.", 1, true))
    local ventana = abrirArena(mundo)
    Falso.buscar(ventana, "boton", "Invocar##p-oso").OnClick()
    mundo.atajo("A")
    mundo.cursor = { Position = { 0, 0, 0 } }
    mundo.atajo("E")
    assert(string.find(Falso.textos(aviso), "Apunta con el cursor a un punto del suelo.", 1, true), Falso.textos(aviso))
    igual(cuantas(mundo), 1, "solo la primera")
end)

prueba("sin sitio alrededor, la ventana lo dice y no crea nada", function()
    local mundo = juego()
    local ventana = abrirArena(mundo)
    mundo.sinSuelo = true
    Falso.buscar(ventana, "boton", "Invocar##p-oso").OnClick()
    igual(cuantas(mundo), 0)
    assert(string.find(Falso.textos(ventana), "No hay sitio cerca donde ponerlas.", 1, true), Falso.textos(ventana))
end)

prueba("la arena sale en el menú de mods con su distancia y sus botones", function()
    local mundo = juego()
    mundo.atajo("M")
    local menu = mundo.ventanas["Menú de mods"]
    local seccion = Falso.buscar(menu, "cabecera", "Arena")
    assert(seccion ~= nil, "la arena tiene sección")
    assert(string.find(Falso.textos(seccion), "cuidado en modo Honor", 1, true))
    assert(string.find(Falso.textos(seccion), "0 criatura(s) de la arena en pie.", 1, true))
    local distancia = Falso.buscar(seccion, "deslizador", "Distancia a la que aparecen")
    igual(distancia.Value[1], 6)
    igual(distancia.Min[1], 2)
    igual(distancia.Max[1], 18)

    distancia.Value = { 12, 0, 0, 0 }
    distancia.OnChange(distancia, distancia.Value)
    mundo.esperar()
    igual(mundo.servidor.BG3Arena.PersistentVars.distancia, 12, "guardada con la partida")

    Falso.buscar(seccion, "boton", "Abrir o cerrar la ventana de la arena").OnClick()
    local ventana = mundo.ventanas["Arena"]
    assert(ventana ~= nil and ventana.Open, "el botón abre la ventana")
    Falso.buscar(ventana, "boton", "Invocar##p-goblin").OnClick()
    for _, criatura in pairs(mundo.criaturas) do
        igual(criatura.x, 112, "aparece a la distancia nueva")
    end
    Falso.buscar(menu, "boton", "Actualizar").OnClick()
    assert(string.find(Falso.textos(seccion), "1 criatura(s) de la arena en pie.", 1, true))

    Falso.buscar(seccion, "boton", "Limpiar la arena").OnClick()
    igual(cuantas(mundo), 0)
    assert(string.find(Falso.textos(seccion), "Arena limpia: 1 criatura(s) retirada(s).", 1, true), Falso.textos(seccion))
    assert(string.find(Falso.textos(seccion), "0 criatura(s) de la arena en pie.", 1, true))
    sinErrores(mundo)
end)

prueba("una distancia que no vale no se guarda", function()
    local mundo = juego()
    local canal = mundo.mods.BG3Arena.Ext.Require("Shared/Canal.lua").Arena
    local respuesta
    for _, valor in ipairs({ 1, 19, 6.5, "lejos" }) do
        canal:RequestToServer({ accion = "poner", clave = "distancia", valor = valor }, function(r) respuesta = r end)
        igual(respuesta.distancia, 6)
    end
    canal:RequestToServer({ accion = "poner", clave = "otraCosa", valor = 9 }, function(r) respuesta = r end)
    igual(respuesta.distancia, 6)
    igual(mundo.servidor.BG3Arena.PersistentVars.distancia, nil)
end)

print(string.format("%d pruebas pasadas, %d fallidas", pasadas, fallos))
if fallos > 0 then
    os.exit(1)
end
