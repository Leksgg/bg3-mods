-- Los atajos de los viajes y su aviso en pantalla:
--   Ctrl + Shift + la letra «r»  trae a todo el grupo junto al personaje que controlas.
--   Ctrl + Shift + la letra «t»  lleva a ese personaje, con su grupo enlazado, al punto del cursor.

local Viaje = Ext.Require("Shared/Viaje.lua")
local Canal = Ext.Require("Shared/Canal.lua")

-- Cuánto dura el aviso en pantalla.
local AVISO_MS = 4000

local aviso = nil
local turno = 0

local function avisar(texto)
    if aviso == nil then
        local ventana = Ext.IMGUI.NewWindow("Reunión")
        ventana.Closeable = true
        ventana.AlwaysAutoResize = true
        ventana.NoFocusOnAppearing = true
        -- Más abajo que los avisos del dado trucado y del paso ligero.
        pcall(function()
            ventana:SetPos({ 60, 280 }, "FirstUseEver")
        end)
        aviso = { ventana = ventana, texto = ventana:AddText("") }
    end
    aviso.texto.Label = texto
    aviso.ventana.Open = true
    -- Solo cierra el último aviso: si llega otro antes, este turno ya no vale.
    turno = turno + 1
    local mio = turno
    Ext.Timer.WaitFor(AVISO_MS, function()
        if mio == turno and aviso ~= nil then
            aviso.ventana.Open = false
        end
    end)
end

local function personajeControlado()
    local ok, uuid = pcall(function()
        for _, entidad in ipairs(Ext.Entity.GetAllEntitiesWithComponent("ClientControl")) do
            if entidad.Uuid then
                return entidad.Uuid.EntityUuid
            end
        end
        return nil
    end)
    if ok then
        return uuid
    end
    return nil
end

-- Lo que el juego sabe del cursor; nil si no se puede leer.
local function cursor()
    local ok, datos = pcall(function()
        return Ext.ClientUI.GetPickingHelper(1).Inner
    end)
    if ok then
        return datos
    end
    return nil
end

-- `listo`, si se da, recibe el mismo texto que sale en el aviso.
local function pedir(datos, listo)
    datos.lider = personajeControlado()
    Canal.Viaje:RequestToServer(datos, function(respuesta)
        local texto = Viaje.mensaje(respuesta)
        avisar(texto)
        if listo ~= nil then
            listo(texto)
        end
    end)
end

local function reunir(listo)
    pedir({ accion = "reunir" }, listo)
end

local function saltar()
    local punto = Viaje.punto(cursor())
    if punto == nil then
        avisar(Viaje.mensaje({ ok = false, motivo = "punto" }))
        return
    end
    pedir({ accion = "saltar", punto = punto })
end

Ext.Events.KeyInput:Subscribe(function(e)
    if e.Event ~= "KeyDown" or e.Repeat then
        return
    end
    local m = e.Modifiers
    if not ((m.LCtrl or m.RCtrl) and (m.LShift or m.RShift)) then
        return
    end
    local tecla = tostring(e.Key)
    if tecla == "R" then
        reunir()
    elseif tecla == "T" then
        saltar()
    end
end)

-- «!punto» en la consola del cliente: escribe lo que el juego da para el
-- cursor, para comprobar qué punto usaría el salto.
Ext.RegisterConsoleCommand("punto", function()
    local datos = cursor()
    if datos == nil then
        Ext.Log.Print("BG3Reunion: no se pudo leer el cursor")
        return
    end
    for _, campo in ipairs({ "Position", "WorldPosition", "SceneryPosition", "PlaceablePosition" }) do
        local ok, vector = pcall(function()
            return datos[campo]
        end)
        local punto = ok and Viaje.coordenadas(vector) or nil
        if punto ~= nil then
            Ext.Log.Print(string.format("BG3Reunion: %s = %.2f, %.2f, %.2f", campo, punto[1], punto[2], punto[3]))
        else
            Ext.Log.Print("BG3Reunion: " .. campo .. " = sin punto")
        end
    end
    local elegido = Viaje.punto(datos)
    if elegido ~= nil then
        Ext.Log.Print(string.format("BG3Reunion: el salto usaría %.2f, %.2f, %.2f", elegido[1], elegido[2], elegido[3]))
    else
        Ext.Log.Print("BG3Reunion: el salto no tiene punto")
    end
end)

-- La sección de la reunión en el menú de mods (BG3Menu, Ctrl + Shift + la
-- letra «m»). El menú la encuentra por el nombre «SeccionMenu»; si ese mod no
-- está instalado, esto no hace nada. El salto no tiene botón: necesita el
-- cursor sobre el suelo, y al pulsar un botón el cursor está en la ventana.
SeccionMenu = {
    titulo = "Reunión",
    orden = 40,
    atajo = "Ctrl + Shift + letra r (reunir) y Ctrl + Shift + letra t (saltar al cursor)",
    descripcion = "Trae a todo el grupo junto al personaje que controlas, o lleva a ese personaje y a su grupo enlazado al punto del cursor. En combate no se puede.",
    controles = {
        { tipo = "boton", nombre = "Reunir al grupo aquí", pulsar = reunir },
    },
}
