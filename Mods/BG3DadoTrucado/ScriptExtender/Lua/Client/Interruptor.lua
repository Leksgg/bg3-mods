-- El interruptor del dado: Ctrl + Shift + la letra «d» lo enciende o lo apaga
-- para todo el grupo, y un aviso en pantalla dice cómo ha quedado.

local Canal = Ext.Require("Shared/Canal.lua")

-- Cuánto dura el aviso en pantalla.
local AVISO_MS = 4000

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

local function alternar()
    Canal.Interruptor:RequestToServer({ accion = "alternar" }, function(respuesta)
        if respuesta == nil then
            avisar("No hubo respuesta del juego.")
        elseif respuesta.activo then
            avisar("ACTIVO: las tiradas de tu grupo salen 20.")
        else
            avisar("DESACTIVADO: las tiradas vuelven a ser normales.")
        end
    end)
end

Ext.Events.KeyInput:Subscribe(function(e)
    if e.Event ~= "KeyDown" or e.Repeat or tostring(e.Key) ~= "D" then
        return
    end
    local m = e.Modifiers
    if (m.LCtrl or m.RCtrl) and (m.LShift or m.RShift) then
        alternar()
    end
end)
