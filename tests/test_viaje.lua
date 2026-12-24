-- Pruebas de los viajes (reunir y saltar), sin el juego: luajit tests/test_viaje.lua
-- (desde la raíz del repositorio).

local Viaje = dofile("Mods/BG3Reunion/ScriptExtender/Lua/Shared/Viaje.lua")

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

-- Un juego de mentira: apunta cada teletransporte en `viajes`.
local function juegoFalso(miembros, opciones)
    opciones = opciones or {}
    local j = {
        miembros = miembros,
        combate = opciones.combate or {},
        muertos = opciones.muertos or {},
        host = opciones.anfitrion,
        sinSuelo = opciones.sinSuelo,
        viajes = {},
    }
    j.grupo = function() return j.miembros end
    j.anfitrion = function() return j.host end
    j.enCombate = function(p) return j.combate[p] == true end
    j.muerto = function(p) return j.muertos[p] == true end
    j.suelo = function(x, y, z, p)
        j.sueloPara = p
        if j.sinSuelo then
            return nil
        end
        -- El juego mueve el punto un poco hasta donde cabe el personaje.
        return x + 0.5, y, z - 0.5
    end
    j.llevarA = function(p, otro)
        j.viajes[#j.viajes + 1] = p .. ">" .. otro
    end
    j.llevarAPunto = function(p, x, y, z)
        j.viajes[#j.viajes + 1] = string.format("%s>%.1f,%.1f,%.1f", p, x, y, z)
    end
    return j
end

local function trio(opciones)
    return juegoFalso({ "ana", "eva", "luis" }, opciones)
end

-- El punto del cursor ---------------------------------------------------------

prueba("el punto del cursor sale del primer campo que vale", function()
    local p = Viaje.punto({ Position = { 1, 2, 3 }, WorldPosition = { 7, 8, 9 } })
    igual(p[1], 1)
    igual(p[2], 2)
    igual(p[3], 3)
end)

prueba("si el cursor no toca nada, vale el punto del terreno", function()
    local p = Viaje.punto({ Position = { 0, 0, 0 }, WorldPosition = { 7, 8, 9 } })
    igual(p[1], 7)
    igual(p[3], 9)
end)

prueba("sin datos del cursor no hay punto", function()
    igual(Viaje.punto(nil), nil)
    igual(Viaje.punto({}), nil)
    igual(Viaje.punto({ Position = { 0, 0, 0 }, WorldPosition = { 0, 0, 0 } }), nil)
end)

prueba("unas coordenadas a medias, con texto, infinitas o sin valor no valen", function()
    igual(Viaje.coordenadas({ 1, 2 }), nil, "faltan")
    igual(Viaje.coordenadas({ 1, "2", 3 }), nil, "texto")
    igual(Viaje.coordenadas({ 1, math.huge, 3 }), nil, "infinito")
    igual(Viaje.coordenadas({ 1, -math.huge, 3 }), nil, "menos infinito")
    igual(Viaje.coordenadas({ 1, 2, 0 / 0 }), nil, "sin valor")
    igual(Viaje.coordenadas(nil), nil, "nada")
    igual(Viaje.coordenadas("1,2,3"), nil, "un texto")
    igual(Viaje.coordenadas(7), nil, "un número")
end)

prueba("un punto con algún cero sigue valiendo", function()
    local p = Viaje.coordenadas({ 0, 0, 5 })
    igual(p[3], 5)
    igual(Viaje.coordenadas({ 0, 4, 0 })[2], 4)
    igual(Viaje.coordenadas({ -3, 0, 0 })[1], -3)
end)

-- Quién viaja -----------------------------------------------------------------

prueba("viaja el personaje pedido si es del grupo", function()
    local v = Viaje.nuevo(trio({ anfitrion = "ana" }))
    igual(v.lider("eva"), "eva")
end)

prueba("un personaje ajeno al grupo no se acepta, ni se cambia por el anfitrión", function()
    local v = Viaje.nuevo(trio({ anfitrion = "ana" }))
    igual(v.lider("intruso"), nil)
end)

prueba("si el cliente no dice quién, viaja el anfitrión", function()
    local v = Viaje.nuevo(trio({ anfitrion = "ana" }))
    igual(v.lider(nil), "ana")
end)

prueba("sin pedido y sin anfitrión en el grupo no viaja nadie", function()
    igual(Viaje.nuevo(trio()).lider(nil), nil, "sin anfitrión")
    igual(Viaje.nuevo(trio({ anfitrion = "otro" })).lider(nil), nil, "anfitrión fuera del grupo")
end)

-- Reunir ----------------------------------------------------------------------

prueba("reunir trae a todos menos al líder", function()
    local j = trio()
    local r = Viaje.nuevo(j).reunir("eva")
    igual(r.ok, true)
    igual(r.accion, "reunir")
    igual(r.movidos, 2)
    igual(#j.viajes, 2)
    igual(j.viajes[1], "ana>eva")
    igual(j.viajes[2], "luis>eva")
end)

prueba("reunir deja a los muertos donde están", function()
    local j = trio({ muertos = { luis = true } })
    local r = Viaje.nuevo(j).reunir("eva")
    igual(r.ok, true)
    igual(r.movidos, 1)
    igual(#j.viajes, 1)
    igual(j.viajes[1], "ana>eva")
end)

prueba("reunir no hace nada si alguien del grupo está en combate", function()
    local j = trio({ combate = { luis = true } })
    local r = Viaje.nuevo(j).reunir("eva")
    igual(r.ok, false)
    igual(r.motivo, "combate")
    igual(#j.viajes, 0)
end)

prueba("reunir a solas avisa de que no hay a quién traer", function()
    local j = juegoFalso({ "ana" })
    local r = Viaje.nuevo(j).reunir("ana")
    igual(r.ok, false)
    igual(r.motivo, "solo")
    igual(#j.viajes, 0)
    local muertos = trio({ muertos = { ana = true, luis = true } })
    igual(Viaje.nuevo(muertos).reunir("eva").motivo, "solo", "todos los demás muertos")
end)

prueba("reunir con un personaje ajeno no mueve a nadie", function()
    local j = trio({ anfitrion = "ana" })
    local r = Viaje.nuevo(j).reunir("intruso")
    igual(r.ok, false)
    igual(r.motivo, "personaje")
    igual(#j.viajes, 0)
end)

-- Saltar ----------------------------------------------------------------------

prueba("saltar lleva al líder al sitio que da el juego cerca del punto", function()
    local j = trio()
    local r = Viaje.nuevo(j).saltar("eva", { 10, 2, 30 })
    igual(r.ok, true)
    igual(r.accion, "saltar")
    igual(#j.viajes, 1)
    igual(j.viajes[1], "eva>10.5,2.0,29.5")
    igual(j.sueloPara, "eva", "el sitio se busca para el líder")
    igual(r.punto[1], 10.5)
    igual(r.punto[2], 2)
    igual(r.punto[3], 29.5)
end)

prueba("saltar sin un punto válido no mueve a nadie", function()
    local j = trio()
    local v = Viaje.nuevo(j)
    igual(v.saltar("eva", nil).motivo, "punto")
    igual(v.saltar("eva", { 1, 2 }).motivo, "punto")
    igual(v.saltar("eva", { 0, 0, 0 }).motivo, "punto")
    igual(v.saltar("eva", { 1, 0 / 0, 3 }).ok, false)
    igual(#j.viajes, 0)
end)

prueba("saltar no hace nada si alguien del grupo está en combate", function()
    local j = trio({ combate = { ana = true } })
    local r = Viaje.nuevo(j).saltar("eva", { 10, 2, 30 })
    igual(r.ok, false)
    igual(r.motivo, "combate")
    igual(#j.viajes, 0)
end)

prueba("saltar a donde no cabe el personaje no lo mueve", function()
    local j = trio({ sinSuelo = true })
    local r = Viaje.nuevo(j).saltar("eva", { 10, 2, 30 })
    igual(r.ok, false)
    igual(r.motivo, "suelo")
    igual(#j.viajes, 0)
end)

prueba("saltar con un personaje ajeno no mueve a nadie", function()
    local j = trio({ anfitrion = "ana" })
    local r = Viaje.nuevo(j).saltar("intruso", { 10, 2, 30 })
    igual(r.ok, false)
    igual(r.motivo, "personaje")
    igual(#j.viajes, 0)
end)

-- El pedido del cliente -------------------------------------------------------

prueba("atender reparte cada orden", function()
    local j = trio({ anfitrion = "ana" })
    local v = Viaje.nuevo(j)
    igual(v.atender({ accion = "reunir", lider = "eva" }).movidos, 2)
    igual(v.atender({ accion = "saltar", lider = "eva", punto = { 1, 2, 3 } }).ok, true)
    igual(#j.viajes, 3)
    igual(j.viajes[3], "eva>1.5,2.0,2.5")
end)

prueba("atender sin líder, o con uno que no es un texto, usa al anfitrión", function()
    local j = trio({ anfitrion = "ana" })
    local v = Viaje.nuevo(j)
    igual(v.atender({ accion = "reunir" }).ok, true)
    igual(j.viajes[1], "eva>ana")
    igual(v.atender({ accion = "reunir", lider = "" }).ok, true)
    igual(v.atender({ accion = "reunir", lider = 7 }).ok, true)
    igual(j.viajes[6], "luis>ana")
end)

prueba("atender rechaza lo que no entiende sin mover a nadie", function()
    local j = trio({ anfitrion = "ana" })
    local v = Viaje.nuevo(j)
    igual(v.atender(nil).motivo, "accion")
    igual(v.atender("reunir").motivo, "accion")
    igual(v.atender({}).motivo, "accion")
    igual(v.atender({ accion = "volar" }).ok, false)
    igual(#j.viajes, 0)
end)

-- Los avisos ------------------------------------------------------------------

prueba("cada respuesta tiene su aviso", function()
    igual(Viaje.mensaje(nil), "No hubo respuesta del juego.")
    igual(Viaje.mensaje({ ok = true, accion = "reunir", movidos = 3 }), "Grupo reunido: 3 personaje(s) a tu lado.")
    igual(Viaje.mensaje({ ok = true, accion = "reunir" }), "Grupo reunido: 0 personaje(s) a tu lado.")
    igual(Viaje.mensaje({ ok = true, accion = "saltar" }), "Salto hecho.")
    igual(Viaje.mensaje({ ok = false, motivo = "combate" }), "En combate no se puede: termina la pelea primero.")
    igual(Viaje.mensaje({ ok = false, motivo = "solo" }), "No hay nadie más en el grupo que traer.")
    igual(Viaje.mensaje({ ok = false, motivo = "punto" }), "Apunta con el cursor a un punto del suelo.")
    igual(Viaje.mensaje({ ok = false, motivo = "suelo" }), "Ahí no hay sitio donde ponerse. Prueba un punto cercano.")
    igual(Viaje.mensaje({ ok = false, motivo = "personaje" }), "No encuentro a tu personaje en el grupo.")
    igual(Viaje.mensaje({ ok = false, motivo = "accion" }), "El juego no entendió la orden.")
    igual(Viaje.mensaje({ ok = false, motivo = "error" }), "No se pudo hacer el viaje.")
    igual(Viaje.mensaje({ ok = false }), "No se pudo hacer el viaje.")
end)

prueba("el radio de búsqueda es de tres metros", function()
    igual(Viaje.RADIO, 3)
end)

print(string.format("%d pruebas pasadas, %d fallidas", pasadas, fallos))
if fallos > 0 then
    os.exit(1)
end
