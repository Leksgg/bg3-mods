-- Conecta los viajes con el juego: atiende lo que pide el cliente (reunir al
-- grupo o saltar al punto del cursor) y los comandos de consola.
--
-- No se fía del cliente: el personaje tiene que ser del grupo, el punto tienen
-- que ser tres números y el juego decide dónde cabe el personaje.

local Viaje = Ext.Require("Shared/Viaje.lua")
local Canal = Ext.Require("Shared/Canal.lua")

-- El juego nombra a un personaje unas veces con su identificador solo y otras
-- con el nombre delante («S_Player_Astarion_c7c1…»). Se usa siempre el
-- identificador, que son los últimos 36 caracteres, para poder compararlos.
local function id(personaje)
    return string.sub(tostring(personaje), -36)
end

local viaje = Viaje.nuevo({
    grupo = function()
        local lista = {}
        for _, fila in pairs(Osi.DB_Players:Get(nil)) do
            lista[#lista + 1] = id(fila[1])
        end
        return lista
    end,
    anfitrion = function()
        local anfitrion = Osi.GetHostCharacter()
        return anfitrion and id(anfitrion) or nil
    end,
    enCombate = function(personaje)
        return Osi.IsInCombat(personaje) == 1
    end,
    muerto = function(personaje)
        return Osi.IsDead(personaje) == 1
    end,
    suelo = function(x, y, z, personaje)
        return Osi.FindValidPosition(x, y, z, Viaje.RADIO, personaje, 0)
    end,
    -- Cada uno viaja solo (sin arrastrar a sus enlazados, que ya van por su
    -- cuenta), con sus invocaciones, sin salir de combate y pegado al suelo.
    llevarA = function(personaje, otro)
        Osi.TeleportTo(personaje, otro, "", 0, 0, 1, 0, 1)
    end,
    -- Con el grupo enlazado, los seguidores y las invocaciones.
    llevarAPunto = function(personaje, x, y, z)
        Osi.TeleportToPosition(personaje, x, y, z, "", 1, 1, 1, 0, 1)
    end,
})

local function atender(datos)
    local ok, respuesta = pcall(viaje.atender, datos)
    if not ok then
        Ext.Log.PrintError("BG3Reunion: fallo al viajar: " .. tostring(respuesta))
        return { ok = false, motivo = "error" }
    end
    if respuesta.ok and respuesta.accion == "reunir" then
        Ext.Log.Print(string.format("BG3Reunion: grupo reunido, %d personaje(s) movido(s)", respuesta.movidos))
    elseif respuesta.ok then
        Ext.Log.Print(string.format("BG3Reunion: salto a %.1f, %.1f, %.1f",
            respuesta.punto[1], respuesta.punto[2], respuesta.punto[3]))
    else
        Ext.Log.Print("BG3Reunion: viaje rechazado (" .. tostring(respuesta.motivo) .. ")")
    end
    return respuesta
end

Canal.Viaje:SetRequestHandler(atender)

-- «!reunir» en la consola del servidor: trae al grupo junto al anfitrión.
Ext.RegisterConsoleCommand("reunir", function()
    atender({ accion = "reunir" })
end)

-- «!saltar x y z» en la consola del servidor: lleva al anfitrión a ese punto.
Ext.RegisterConsoleCommand("saltar", function(_, x, y, z)
    atender({ accion = "saltar", punto = { tonumber(x), tonumber(y), tonumber(z) } })
end)
