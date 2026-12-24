-- El interruptor del botín sorpresa y sus avisos en pantalla.
--   Ctrl + Shift + la letra «b» lo enciende o lo apaga, y un aviso dice cómo
--   ha quedado. El mismo aviso sale al entrar en la partida.
--   Cada vez que cae un botín, otro aviso dice qué objeto es y su rareza.

local Botin = Ext.Require("Shared/Botin.lua")
local Fuente = Ext.Require("Shared/Fuente.lua")
local Canal = Ext.Require("Shared/Canal.lua")

-- Cuánto dura el aviso en pantalla.
local AVISO_MS = 6000

local aviso = nil
local turno = 0

local function avisar(texto)
    if aviso == nil then
        local ventana = Ext.IMGUI.NewWindow("Botín sorpresa")
        ventana.Closeable = true
        ventana.AlwaysAutoResize = true
        ventana.NoFocusOnAppearing = true
        -- Más abajo que los avisos de los otros mods, para que no se tapen.
        pcall(function()
            ventana:SetPos({ 60, 390 }, "FirstUseEver")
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

-- Pide al servidor que lo cambie («alternar») o solo cómo está («estado»),
-- y enseña la respuesta.
local function preguntar(accion)
    Canal.Interruptor:RequestToServer({ accion = accion }, function(respuesta)
        avisar(Botin.mensajeEstado(respuesta))
    end)
end

-- El servidor cuenta qué ha caído; el nombre se lee aquí, en el idioma del juego.
Canal.Aviso:SetHandler(function(datos)
    if type(datos) ~= "table" or type(datos.plantilla) ~= "string" then
        return
    end
    avisar(Botin.mensajeBotin(Fuente.nombre(datos.plantilla), datos.rareza, datos.jefe))
end)

-- Al entrar en la partida, un aviso dice cómo está el botín sorpresa.
Ext.Events.GameStateChanged:Subscribe(function(e)
    if tostring(e.ToState) == "Running" then
        preguntar("estado")
    end
end)

Ext.Events.KeyInput:Subscribe(function(e)
    if e.Event ~= "KeyDown" or e.Repeat or tostring(e.Key) ~= "B" then
        return
    end
    local m = e.Modifiers
    if (m.LCtrl or m.RCtrl) and (m.LShift or m.RShift) then
        preguntar("alternar")
    end
end)
