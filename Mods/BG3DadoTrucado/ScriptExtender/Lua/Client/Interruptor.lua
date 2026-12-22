-- El interruptor del dado: Ctrl + Shift + la letra «d» lo enciende o lo apaga
-- para todo el grupo, y un aviso en pantalla dice cómo ha quedado. El mismo
-- aviso sale al entrar en la partida.

local Canal = Ext.Require("Shared/Canal.lua")

-- Cuánto dura el aviso en pantalla.
local AVISO_MS = 6000

local aviso = nil
local turno = 0

local function avisar(texto)
    if aviso == nil then
        local ventana = Ext.IMGUI.NewWindow("Dado trucado")
        ventana.Closeable = true
        ventana.AlwaysAutoResize = true
        ventana.NoFocusOnAppearing = true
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
        if respuesta == nil then
            avisar("No hubo respuesta del juego.")
        elseif respuesta.activo then
            avisar("ACTIVO: las tiradas de tu grupo salen 20.\nCtrl + Shift + letra d para apagarlo.")
        else
            avisar("DESACTIVADO: las tiradas son normales.\nCtrl + Shift + letra d para encenderlo.")
        end
    end)
end

local function alternar()
    preguntar("alternar")
end

-- Al entrar en la partida, un aviso dice cómo está el dado.
Ext.Events.GameStateChanged:Subscribe(function(e)
    if tostring(e.ToState) == "Running" then
        preguntar("estado")
    end
end)

Ext.Events.KeyInput:Subscribe(function(e)
    if e.Event ~= "KeyDown" or e.Repeat or tostring(e.Key) ~= "D" then
        return
    end
    local m = e.Modifiers
    if (m.LCtrl or m.RCtrl) and (m.LShift or m.RShift) then
        alternar()
    end
end)
