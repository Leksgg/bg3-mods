-- Pruebas del botín sorpresa, sin el juego: luajit tests/test_botin.lua
-- (desde la raíz del repositorio).

local Botin = dofile("Mods/BG3BotinSorpresa/ScriptExtender/Lua/Shared/Botin.lua")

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

-- Un dado de mentira: devuelve estos valores en orden y luego repite el último.
local function dado(...)
    local valores = { ... }
    local i = 0
    return function()
        i = math.min(i + 1, #valores)
        return valores[i]
    end
end

-- Una fuente de mentira. Cada objeto: { plantilla, stat, tipo, ranura, rareza, nombre, historia }.
local function fuenteFalsa(objetos)
    local f = { porStat = {}, porPlantilla = {} }
    for _, o in ipairs(objetos) do
        f.porStat[o.stat] = o
        f.porPlantilla[o.plantilla] = o
    end
    f.objetos = function()
        local lista = {}
        for _, o in ipairs(objetos) do
            lista[#lista + 1] = { plantilla = o.plantilla, stat = o.stat, tipo = o.tipo }
        end
        return lista
    end
    f.stat = function(nombre)
        local o = f.porStat[nombre]
        if o == nil or o.sinStat then
            return nil
        end
        return { Slot = o.ranura, Rarity = o.rareza }
    end
    f.nombre = function(plantilla)
        return f.porPlantilla[plantilla].nombre
    end
    f.historia = function(plantilla)
        return f.porPlantilla[plantilla].historia == true
    end
    return f
end

local function objeto(plantilla, rareza, extra)
    local o = { plantilla = plantilla, stat = "S_" .. plantilla, tipo = "Weapon", ranura = "Melee Main Weapon", rareza = rareza, nombre = "Nombre de " .. plantilla }
    for clave, valor in pairs(extra or {}) do
        o[clave] = valor
    end
    return o
end

-- Una reserva con dos objetos por rareza.
local function reservaCompleta()
    return {
        total = 10,
        Common = { "c1", "c2" },
        Uncommon = { "u1", "u2" },
        Rare = { "r1", "r2" },
        VeryRare = { "v1", "v2" },
        Legendary = { "l1", "l2" },
    }
end

-- Un juego de mentira: apunta cada entrega en `entregas`.
local function juegoFalso(opciones)
    opciones = opciones or {}
    local j = {
        miembros = opciones.grupo or { "ana", "eva" },
        objetos = opciones.objetos or {},
        invocaciones = opciones.invocaciones or {},
        duenos = opciones.duenos or {},
        jefes = opciones.jefes or {},
        laReserva = opciones.reserva or reservaCompleta(),
        azar = opciones.azar or dado(0),
        entregas = {},
    }
    j.grupo = function() return j.miembros end
    j.esPersonaje = function(q) return not j.objetos[q] end
    j.esInvocacion = function(q) return j.invocaciones[q] == true end
    j.dueno = function(q) return j.duenos[q] end
    j.jefe = function(q) return j.jefes[q] == true end
    j.reserva = function() return j.laReserva end
    j.dar = function(p, plantilla)
        j.entregas[#j.entregas + 1] = p .. "<" .. plantilla
    end
    return j
end

-- Los valores -----------------------------------------------------------------

prueba("los valores de partida", function()
    igual(Botin.PROBABILIDAD, 25)
    igual(Botin.DESDE_JEFE, "Rare")
    igual(#Botin.ORDEN, 5)
    igual(Botin.ORDEN[1], "Common")
    igual(Botin.ORDEN[5], "Legendary")
    igual(Botin.PESOS.Common, 40)
    igual(Botin.PESOS.Uncommon, 30)
    igual(Botin.PESOS.Rare, 18)
    igual(Botin.PESOS.VeryRare, 9)
    igual(Botin.PESOS.Legendary, 3)
end)

prueba("una probabilidad es un número de 0 a 100", function()
    igual(Botin.probabilidadValida(0), 0)
    igual(Botin.probabilidadValida(100), 100)
    igual(Botin.probabilidadValida("40"), 40)
    igual(Botin.probabilidadValida(12.5), 12.5)
    igual(Botin.probabilidadValida(-1), nil, "negativa")
    igual(Botin.probabilidadValida(100.5), nil, "más de 100")
    igual(Botin.probabilidadValida("mucho"), nil, "un texto")
    igual(Botin.probabilidadValida(nil), nil, "nada")
    igual(Botin.probabilidadValida(0 / 0), nil, "sin valor")
end)

prueba("la probabilidad se enseña sin decimales si no los tiene", function()
    igual(Botin.textoProbabilidad(25), "25")
    igual(Botin.textoProbabilidad(40.0), "40")
    igual(Botin.textoProbabilidad(12.5), "12.5")
    igual(Botin.textoProbabilidad(0), "0")
    igual(Botin.textoProbabilidad(nil), "25", "sin valor, la de partida")
    igual(Botin.textoProbabilidad(500), "25", "fuera de rango, la de partida")
end)

-- La reserva ------------------------------------------------------------------

prueba("la reserva agrupa los objetos por rareza", function()
    local r = Botin.reserva(fuenteFalsa({
        objeto("b", "Rare"), objeto("a", "Common"), objeto("c", "Rare"), objeto("d", "Legendary"),
        objeto("e", "Uncommon"), objeto("f", "VeryRare"),
    }))
    igual(r.total, 6)
    igual(#r.Common, 1)
    igual(r.Common[1], "a")
    igual(#r.Uncommon, 1)
    igual(#r.Rare, 2)
    igual(r.Rare[1], "b", "en orden fijo")
    igual(r.Rare[2], "c")
    igual(#r.VeryRare, 1)
    igual(r.Legendary[1], "d")
end)

prueba("una rareza desconocida o ausente cuenta como común", function()
    local r = Botin.reserva(fuenteFalsa({ objeto("a", "Unique"), objeto("b", nil) }))
    igual(#r.Common, 2)
    igual(r.total, 2)
end)

prueba("quedan fuera las bases internas, la historia, lo que no tiene nombre y lo ilegible", function()
    local r = Botin.reserva(fuenteFalsa({
        objeto("bien", "Rare"),
        objeto("base", "Rare", { stat = "_BaseWeapon" }),
        objeto("historia", "Rare", { historia = true }),
        objeto("sinNombre", "Rare", { nombre = false }),
        objeto("nombreVacio", "Rare", { nombre = "" }),
        objeto("sinStat", "Rare", { sinStat = true }),
        objeto("", "Rare", { stat = "S_vacia" }),
    }))
    igual(r.total, 1)
    igual(r.Rare[1], "bien")
end)

prueba("la ropa de campamento queda fuera; el resto de armaduras entra", function()
    local r = Botin.reserva(fuenteFalsa({
        objeto("casco", "Common", { tipo = "Armor", ranura = "Helmet" }),
        objeto("interior", "Common", { tipo = "Armor", ranura = "Underwear" }),
        objeto("campamento", "Common", { tipo = "Armor", ranura = "VanityBody" }),
        objeto("zapatillas", "Common", { tipo = "Armor", ranura = "VanityBoots" }),
        objeto("sinRanura", "Common", { tipo = "Armor", ranura = false }),
    }))
    igual(r.total, 2)
    igual(r.Common[1], "casco")
    igual(r.Common[2], "sinRanura")
end)

prueba("una plantilla repetida entra una sola vez", function()
    local f = fuenteFalsa({ objeto("a", "Common") })
    local base = f.objetos
    f.objetos = function()
        local lista = base()
        lista[2] = { plantilla = "a", stat = "S_a", tipo = "Weapon" }
        return lista
    end
    igual(Botin.reserva(f).total, 1)
end)

prueba("sin objetos la reserva queda vacía", function()
    local r = Botin.reserva(fuenteFalsa({}))
    igual(r.total, 0)
    igual(#r.Common, 0)
    igual(#r.Legendary, 0)
    local nada = fuenteFalsa({})
    nada.objetos = function() return nil end
    igual(Botin.reserva(nada).total, 0, "la fuente no da lista")
end)

-- Elegir ----------------------------------------------------------------------

prueba("la rareza se elige por pesos", function()
    local r = reservaCompleta()
    -- Con todas las rarezas el peso total es 100: 0-40 común, 40-70 poco común,
    -- 70-88 rara, 88-97 muy rara, 97-100 legendaria.
    igual(Botin.elegir(r, dado(0, 0)).rareza, "Common")
    igual(Botin.elegir(r, dado(0.399, 0)).rareza, "Common")
    igual(Botin.elegir(r, dado(0.40, 0)).rareza, "Uncommon")
    igual(Botin.elegir(r, dado(0.699, 0)).rareza, "Uncommon")
    igual(Botin.elegir(r, dado(0.70, 0)).rareza, "Rare")
    igual(Botin.elegir(r, dado(0.879, 0)).rareza, "Rare")
    igual(Botin.elegir(r, dado(0.88, 0)).rareza, "VeryRare")
    igual(Botin.elegir(r, dado(0.969, 0)).rareza, "VeryRare")
    igual(Botin.elegir(r, dado(0.97, 0)).rareza, "Legendary")
    igual(Botin.elegir(r, dado(0.999, 0)).rareza, "Legendary")
end)

prueba("dentro de la rareza sale un objeto cualquiera", function()
    local r = reservaCompleta()
    igual(Botin.elegir(r, dado(0, 0)).plantilla, "c1")
    igual(Botin.elegir(r, dado(0, 0.49)).plantilla, "c1")
    igual(Botin.elegir(r, dado(0, 0.5)).plantilla, "c2")
    igual(Botin.elegir(r, dado(0, 0.999)).plantilla, "c2")
    igual(Botin.elegir(r, dado(0.97, 0.5)).plantilla, "l2")
end)

prueba("un dado que se sale por arriba no rompe la elección", function()
    local e = Botin.elegir(reservaCompleta(), dado(1, 1))
    igual(e.rareza, "Legendary")
    igual(e.plantilla, "l2")
end)

prueba("las rarezas sin objetos no cuentan", function()
    local r = { Common = {}, Uncommon = { "u1" }, Rare = {}, VeryRare = {}, Legendary = { "l1" } }
    -- Quedan poco común (30) y legendaria (3): total 33.
    igual(Botin.elegir(r, dado(0, 0)).rareza, "Uncommon")
    igual(Botin.elegir(r, dado(0.9, 0)).rareza, "Uncommon")
    igual(Botin.elegir(r, dado(0.92, 0)).rareza, "Legendary")
end)

prueba("con «desde» no cae nada por debajo de esa rareza", function()
    local r = reservaCompleta()
    -- Rara (18), muy rara (9) y legendaria (3): total 30.
    igual(Botin.elegir(r, dado(0, 0), "Rare").rareza, "Rare")
    igual(Botin.elegir(r, dado(0.59, 0), "Rare").rareza, "Rare")
    igual(Botin.elegir(r, dado(0.6, 0), "Rare").rareza, "VeryRare")
    igual(Botin.elegir(r, dado(0.9, 0), "Rare").rareza, "Legendary")
    igual(Botin.elegir(r, dado(0, 0), "Legendary").plantilla, "l1")
end)

prueba("sin nada que dar no se elige nada", function()
    igual(Botin.elegir(nil, dado(0)), nil)
    igual(Botin.elegir({}, dado(0)), nil)
    igual(Botin.elegir({ Common = {}, Rare = {} }, dado(0)), nil)
    igual(Botin.elegir({ Common = { "c1" } }, dado(0), "Rare"), nil, "solo hay por debajo")
end)

-- Quién se lo lleva -----------------------------------------------------------

prueba("se lo lleva quien atacó, si es del grupo", function()
    local b = Botin.nuevo(juegoFalso())
    igual(b.asesino(nil, "eva"), "eva")
    igual(b.asesino("ana", "eva"), "eva", "antes el atacante que el dueño del ataque")
end)

prueba("si no, quien mandaba el ataque", function()
    local b = Botin.nuevo(juegoFalso())
    igual(b.asesino("ana", "trampa"), "ana")
    igual(b.asesino("ana", nil), "ana")
end)

prueba("si mató una invocación, su dueño", function()
    local b = Botin.nuevo(juegoFalso({ duenos = { lobo = "eva", cuervo = "extraño" } }))
    igual(b.asesino(nil, "lobo"), "eva")
    igual(b.asesino("lobo", nil), "eva")
    igual(b.asesino(nil, "cuervo"), nil, "el dueño no es del grupo")
end)

prueba("si no fue el grupo, nadie", function()
    local b = Botin.nuevo(juegoFalso())
    igual(b.asesino(nil, nil), nil)
    igual(b.asesino("guardia", "goblin"), nil)
end)

-- Una muerte ------------------------------------------------------------------

prueba("un enemigo con suerte suelta un objeto para quien lo mató", function()
    -- Tirada de suerte 0.1 (10 < 25), rareza 0.75 (rara), objeto 0.6 (el segundo).
    local j = juegoFalso({ azar = dado(0.1, 0.75, 0.6) })
    local r = Botin.nuevo(j).muerte("goblin", nil, "eva")
    igual(r.dado, true)
    igual(r.a, "eva")
    igual(r.rareza, "Rare")
    igual(r.plantilla, "r2")
    igual(r.jefe, false)
    igual(#j.entregas, 1)
    igual(j.entregas[1], "eva<r2")
end)

prueba("sin suerte no cae nada", function()
    local j = juegoFalso({ azar = dado(0.25) })
    local r = Botin.nuevo(j).muerte("goblin", nil, "eva")
    igual(r.dado, false)
    igual(r.motivo, "suerte")
    igual(#j.entregas, 0)
    local casi = juegoFalso({ azar = dado(0.2499, 0, 0) })
    igual(Botin.nuevo(casi).muerte("goblin", nil, "eva").dado, true, "justo por debajo sí")
end)

prueba("la probabilidad se puede cambiar", function()
    local j = juegoFalso({ azar = dado(0.5, 0, 0) })
    local b = Botin.nuevo(j)
    b.probabilidad = 60
    igual(b.muerte("goblin", nil, "eva").dado, true)
    b.probabilidad = 0
    igual(b.muerte("orco", nil, "eva").motivo, "suerte", "con cero nunca")
    local siempre = juegoFalso({ azar = dado(0.999, 0, 0) })
    local c = Botin.nuevo(siempre)
    c.probabilidad = 100
    igual(c.muerte("goblin", nil, "eva").dado, true, "con cien siempre")
end)

prueba("un jefe suelta siempre, y de rara hacia arriba", function()
    -- Sin tirada de suerte: el primer valor ya es la rareza.
    local j = juegoFalso({ jefes = { dragon = true }, azar = dado(0, 0) })
    local r = Botin.nuevo(j).muerte("dragon", nil, "ana")
    igual(r.dado, true)
    igual(r.jefe, true)
    igual(r.rareza, "Rare")
    igual(j.entregas[1], "ana<r1")
    local alto = juegoFalso({ jefes = { dragon = true }, azar = dado(0.95, 0) })
    igual(Botin.nuevo(alto).muerte("dragon", nil, "ana").rareza, "Legendary")
end)

prueba("apagado no cae nada ni se gasta la tirada", function()
    local j = juegoFalso({ azar = dado(0, 0, 0) })
    local b = Botin.nuevo(j)
    b.activo = false
    igual(b.muerte("goblin", nil, "eva").motivo, "apagado")
    igual(#j.entregas, 0)
    b.activo = true
    igual(b.muerte("goblin", nil, "eva").dado, true, "al encenderlo, ese enemigo aún cuenta")
end)

prueba("cada muerte tira una sola vez", function()
    local j = juegoFalso({ azar = dado(0, 0, 0) })
    local b = Botin.nuevo(j)
    igual(b.muerte("goblin", nil, "eva").dado, true)
    igual(b.muerte("goblin", nil, "eva").motivo, "repetido")
    igual(#j.entregas, 1)
    local sinSuerte = juegoFalso({ azar = dado(0.9) })
    local c = Botin.nuevo(sinSuerte)
    igual(c.muerte("goblin", nil, "eva").motivo, "suerte")
    igual(c.muerte("goblin", nil, "eva").motivo, "repetido", "tampoco se repite la tirada fallida")
    igual(b.muerte(nil, nil, "eva").motivo, "repetido", "sin víctima")
end)

prueba("no sueltan nada los objetos, el grupo ni las invocaciones", function()
    local j = juegoFalso({ objetos = { barril = true }, invocaciones = { esqueleto = true }, azar = dado(0, 0, 0) })
    local b = Botin.nuevo(j)
    igual(b.muerte("barril", nil, "eva").motivo, "objeto")
    igual(b.muerte("ana", nil, "eva").motivo, "grupo")
    igual(b.muerte("esqueleto", nil, "eva").motivo, "invocacion")
    igual(#j.entregas, 0)
end)

prueba("si no lo mató el grupo no cae nada, y sigue contando si luego sí", function()
    local j = juegoFalso({ azar = dado(0, 0, 0) })
    local b = Botin.nuevo(j)
    igual(b.muerte("goblin", "guardia", "guardia").motivo, "ajeno")
    igual(b.muerte("goblin", nil, nil).motivo, "ajeno")
    igual(#j.entregas, 0)
    igual(b.muerte("goblin", nil, "eva").dado, true)
end)

prueba("con la reserva vacía no se entrega nada", function()
    local j = juegoFalso({ reserva = { total = 0, Common = {} }, azar = dado(0, 0, 0) })
    local r = Botin.nuevo(j).muerte("goblin", nil, "eva")
    igual(r.dado, false)
    igual(r.motivo, "vacio")
    igual(#j.entregas, 0)
end)

prueba("el botín de prueba cae sin tirar la suerte", function()
    local j = juegoFalso({ azar = dado(0.99, 0) })
    local b = Botin.nuevo(j)
    local r = b.prueba("ana")
    igual(r.dado, true)
    igual(r.rareza, "Legendary")
    igual(r.jefe, false)
    igual(j.entregas[1], "ana<l1")
    igual(b.prueba(nil).motivo, "ajeno")
    igual(#j.entregas, 1)
end)

-- Los avisos ------------------------------------------------------------------

prueba("el aviso del botín dice el objeto y la rareza", function()
    igual(Botin.mensajeBotin("Espada", "Rare", false), "Botín sorpresa: Espada (Rara)")
    igual(Botin.mensajeBotin("Espada", "Common"), "Botín sorpresa: Espada (Común)")
    igual(Botin.mensajeBotin("Yelmo", "Uncommon", false), "Botín sorpresa: Yelmo (Poco común)")
    igual(Botin.mensajeBotin("Yelmo", "VeryRare", false), "Botín sorpresa: Yelmo (Muy rara)")
    igual(Botin.mensajeBotin("Maza", "Legendary", true), "Botín de jefe: Maza (Legendaria)")
    igual(Botin.mensajeBotin(nil, "Rare", false), "Botín sorpresa: un objeto (Rara)")
    igual(Botin.mensajeBotin("", nil, false), "Botín sorpresa: un objeto")
    igual(Botin.mensajeBotin("Espada", "Otra", false), "Botín sorpresa: Espada")
end)

prueba("el aviso del interruptor dice cómo ha quedado", function()
    igual(Botin.mensajeEstado(nil), "No hubo respuesta del juego.")
    igual(Botin.mensajeEstado({ activo = true, probabilidad = 40 }),
        "ACTIVO: cada enemigo que mate tu grupo tiene un 40 % de soltar un objeto.\nCtrl + Shift + letra b para apagarlo.")
    igual(Botin.mensajeEstado({ activo = true }),
        "ACTIVO: cada enemigo que mate tu grupo tiene un 25 % de soltar un objeto.\nCtrl + Shift + letra b para apagarlo.")
    igual(Botin.mensajeEstado({ activo = false, probabilidad = 40 }),
        "DESACTIVADO: los enemigos no sueltan botín sorpresa.\nCtrl + Shift + letra b para encenderlo.")
end)

prueba("nace activo y con la probabilidad de partida", function()
    local b = Botin.nuevo(juegoFalso())
    igual(b.activo, true)
    igual(b.probabilidad, 25)
end)

prueba("un peso es un entero de 0 a 100", function()
    igual(Botin.pesoValido(0), 0)
    igual(Botin.pesoValido(40), 40)
    igual(Botin.pesoValido(100), 100)
    igual(Botin.pesoValido("18"), 18)
    igual(Botin.pesoValido(-1), nil)
    igual(Botin.pesoValido(101), nil)
    igual(Botin.pesoValido(2.5), nil, "sin decimales")
    igual(Botin.pesoValido(nil), nil)
    igual(Botin.pesoValido("mucho"), nil)
    igual(Botin.pesoValido(0 / 0), nil)
end)

prueba("una rareza es una de las cinco", function()
    igual(Botin.rarezaValida("Common"), "Common")
    igual(Botin.rarezaValida("Legendary"), "Legendary")
    igual(Botin.rarezaValida("Rara"), nil, "el nombre visible no vale")
    igual(Botin.rarezaValida(nil), nil)
    igual(Botin.rarezaValida(3), nil)
end)

prueba("sin nada guardado, los ajustes son los de partida", function()
    for _, guardado in ipairs({ {}, false, "nada" }) do
        local a = Botin.ajustes(guardado)
        igual(a.activo, true)
        igual(a.probabilidad, 25)
        igual(a.desdeJefe, "Rare")
        igual(a.pesos.Common, 40)
        igual(a.pesos.Uncommon, 30)
        igual(a.pesos.Rare, 18)
        igual(a.pesos.VeryRare, 9)
        igual(a.pesos.Legendary, 3)
    end
    igual(Botin.ajustes(nil).activo, true)
end)

prueba("los ajustes guardados se respetan y lo que no vale vuelve al valor de partida", function()
    local a = Botin.ajustes({
        activo = false,
        probabilidad = 60,
        desdeJefe = "Legendary",
        pesos = { Common = 0, Rare = 50, VeryRare = "muchos", Legendary = 500 },
    })
    igual(a.activo, false)
    igual(a.probabilidad, 60)
    igual(a.desdeJefe, "Legendary")
    igual(a.pesos.Common, 0, "el cero vale")
    igual(a.pesos.Uncommon, 30, "el que falta")
    igual(a.pesos.Rare, 50)
    igual(a.pesos.VeryRare, 9, "el que no es un número")
    igual(a.pesos.Legendary, 3, "el que se pasa")
    local b = Botin.ajustes({ probabilidad = 300, desdeJefe = "Mítica", pesos = "ninguno" })
    igual(b.probabilidad, 25)
    igual(b.desdeJefe, "Rare")
    igual(b.pesos.Common, 40)
end)

prueba("los ajustes no tocan los valores de partida", function()
    local a = Botin.ajustes({})
    a.pesos.Common = 99
    igual(Botin.PESOS.Common, 40)
    igual(Botin.ajustes({}).pesos.Common, 40)
end)

prueba("poner cambia un ajuste en lo guardado", function()
    local g = {}
    igual(Botin.poner(g, "activo", false), true)
    igual(g.activo, false)
    igual(Botin.poner(g, "probabilidad", 80), true)
    igual(g.probabilidad, 80)
    igual(Botin.poner(g, "desdeJefe", "VeryRare"), true)
    igual(g.desdeJefe, "VeryRare")
    igual(Botin.poner(g, "peso_Legendary", 50), true)
    igual(g.pesos.Legendary, 50)
    igual(g.pesos.Common, 40, "se guardan los cinco")
    igual(g.pesos.VeryRare, 9)
    igual(Botin.poner(g, "peso_Common", 0), true)
    igual(g.pesos.Common, 0)
    igual(g.pesos.Legendary, 50, "sin perder el anterior")
end)

prueba("poner no acepta valores ni claves que no valen", function()
    local g = { activo = true, probabilidad = 25 }
    igual(Botin.poner(g, "activo", "no"), false)
    igual(Botin.poner(g, "activo", nil), false)
    igual(g.activo, true)
    igual(Botin.poner(g, "probabilidad", 101), false)
    igual(Botin.poner(g, "probabilidad", "mucha"), false)
    igual(g.probabilidad, 25)
    igual(Botin.poner(g, "desdeJefe", "Mítica"), false)
    igual(g.desdeJefe, nil)
    igual(Botin.poner(g, "peso_Common", 2.5), false)
    igual(Botin.poner(g, "peso_Common", 101), false)
    igual(Botin.poner(g, "peso_Mitica", 10), false)
    igual(Botin.poner(g, "peso_", 10), false)
    igual(Botin.poner(g, "xpeso_Common", 10), false, "la clave entera, no un trozo")
    igual(g.pesos, nil, "nada guardado")
    igual(Botin.poner(g, "otraCosa", 1), false)
    igual(Botin.poner(g, nil, 1), false)
    igual(Botin.poner(g, 7, 1), false)
    igual(Botin.poner(nil, "activo", true), false)
end)

prueba("el estado que recibe el menú es plano y usa las claves de poner", function()
    local e = Botin.estado(Botin.ajustes({ activo = false, probabilidad = 60, pesos = { Rare = 50 }, desdeJefe = "VeryRare" }))
    igual(e.activo, false)
    igual(e.probabilidad, 60)
    igual(e.desdeJefe, "VeryRare")
    igual(e.peso_Common, 40)
    igual(e.peso_Uncommon, 30)
    igual(e.peso_Rare, 50)
    igual(e.peso_VeryRare, 9)
    igual(e.peso_Legendary, 3)
    igual(e.pesos, nil, "sin tablas dentro")
    -- Lo que sale del estado vuelve a entrar por poner.
    local g = {}
    for clave, valor in pairs(e) do
        igual(Botin.poner(g, clave, valor), true, clave)
    end
    igual(Botin.estado(Botin.ajustes(g)).peso_Rare, 50)
end)

prueba("con pesos propios, la rareza se elige con ellos", function()
    local soloLegendarias = { Common = 0, Uncommon = 0, Rare = 0, VeryRare = 0, Legendary = 1 }
    igual(Botin.elegir(reservaCompleta(), dado(0, 0), nil, soloLegendarias).rareza, "Legendary")
    igual(Botin.elegir(reservaCompleta(), dado(0.99, 0), nil, soloLegendarias).rareza, "Legendary")
    -- Mitad y mitad entre la más común y la más rara.
    local mitades = { Common = 50, Uncommon = 0, Rare = 0, VeryRare = 0, Legendary = 50 }
    igual(Botin.elegir(reservaCompleta(), dado(0.49, 0), nil, mitades).rareza, "Common")
    igual(Botin.elegir(reservaCompleta(), dado(0.5, 0), nil, mitades).rareza, "Legendary")
end)

prueba("una rareza con peso cero no cae; con todos a cero no cae nada", function()
    local sinComunes = { Common = 0, Uncommon = 30, Rare = 18, VeryRare = 9, Legendary = 3 }
    igual(Botin.elegir(reservaCompleta(), dado(0, 0), nil, sinComunes).rareza, "Uncommon")
    local ceros = { Common = 0, Uncommon = 0, Rare = 0, VeryRare = 0, Legendary = 0 }
    igual(Botin.elegir(reservaCompleta(), dado(0, 0), nil, ceros), nil)
    -- Un peso que falta o no vale cuenta como cero.
    igual(Botin.elegir(reservaCompleta(), dado(0, 0), nil, { Rare = 5, Common = "mucho" }).rareza, "Rare")
    -- Para un jefe solo cuentan los pesos desde su rareza.
    local soloComunes = { Common = 100, Uncommon = 0, Rare = 0, VeryRare = 0, Legendary = 0 }
    igual(Botin.elegir(reservaCompleta(), dado(0, 0), "Rare", soloComunes), nil)
end)

prueba("el mod configurado usa sus pesos y la rareza mínima de jefe", function()
    local j = juegoFalso({ jefes = { ogro = true }, azar = dado(0, 0) })
    local b = Botin.nuevo(j)
    b.configurar(Botin.ajustes({ desdeJefe = "Legendary" }))
    local r = b.muerte("ogro", nil, "ana")
    igual(r.dado, true)
    igual(r.rareza, "Legendary", "el jefe, desde legendaria")

    local k = juegoFalso({ azar = dado(0, 0, 0) })
    local c = Botin.nuevo(k)
    c.configurar(Botin.ajustes({ probabilidad = 100, pesos = { Common = 0, Uncommon = 0 } }))
    igual(c.probabilidad, 100)
    igual(c.muerte("goblin", nil, "ana").rareza, "Rare", "sin comunes ni poco comunes")
    c.configurar(Botin.ajustes({ activo = false }))
    igual(c.muerte("goblin2", nil, "ana").motivo, "apagado")
end)

prueba("sin configurar, el mod usa los valores de partida", function()
    local b = Botin.nuevo(juegoFalso())
    igual(b.desdeJefe, "Rare")
    igual(b.pesos.Common, 40)
    igual(b.pesos.Legendary, 3)
    b.pesos.Common = 1
    igual(Botin.PESOS.Common, 40, "sus pesos son una copia")
end)

print(string.format("%d pruebas pasadas, %d fallidas", pasadas, fallos))
if fallos > 0 then
    os.exit(1)
end
