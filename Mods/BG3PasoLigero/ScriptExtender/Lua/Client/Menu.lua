-- La sección del paso ligero en el menú de mods (BG3Menu, Ctrl + Shift +
-- la letra «m»). El menú la encuentra por el nombre «SeccionMenu»; si ese
-- mod no está instalado, esto no hace nada.

local Paso = Ext.Require("Shared/Paso.lua")
local Canal = Ext.Require("Shared/Canal.lua")

local velocidades = {}
for _, factor in ipairs(Paso.FACTORES) do
    velocidades[#velocidades + 1] = { valor = factor, nombre = Paso.textoFactor(factor) }
end

-- Añade a la respuesta del servidor la frase que el menú enseña como estado.
local function conNota(listo)
    return function(estado)
        if type(estado) == "table" then
            if estado.activo then
                estado.nota = string.format("%d personaje(s) del grupo a paso ligero.", estado.rapidos or 0)
            else
                estado.nota = "El grupo corre a la velocidad normal."
            end
        end
        listo(estado)
    end
end

SeccionMenu = {
    titulo = "Paso ligero",
    orden = 30,
    atajo = "Ctrl + Shift + letra v",
    descripcion = "Tu grupo corre más rápido fuera de combate. La carrera normal del juego es de 3,75 m/s.",
    controles = {
        { tipo = "interruptor", clave = "activo", nombre = "Activo" },
        { tipo = "opcion", clave = "factor", nombre = "Velocidad", opciones = velocidades },
    },
    leer = function(listo)
        Canal.Interruptor:RequestToServer({ accion = "estado" }, conNota(listo))
    end,
    cambiar = function(clave, valor, listo)
        Canal.Interruptor:RequestToServer({ accion = "poner", clave = clave, valor = valor }, conNota(listo))
    end,
}
