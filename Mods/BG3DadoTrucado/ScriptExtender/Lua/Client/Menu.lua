-- La sección del dado trucado en el menú de mods (BG3Menu, Ctrl + Shift +
-- la letra «m»). El menú la encuentra por el nombre «SeccionMenu»; si ese
-- mod no está instalado, esto no hace nada.

local Canal = Ext.Require("Shared/Canal.lua")

-- Añade a la respuesta del servidor la frase que el menú enseña como estado.
local function conNota(listo)
    return function(estado)
        if type(estado) == "table" then
            if estado.activo then
                estado.nota = "Las tiradas de tu grupo salen 20."
            else
                estado.nota = "Las tiradas son normales."
            end
        end
        listo(estado)
    end
end

SeccionMenu = {
    titulo = "Dado trucado",
    orden = 20,
    atajo = "Ctrl + Shift + letra d",
    descripcion = "Las tiradas de habilidad, característica, salvación y ataque de tu grupo salen 20, y los ataques que aciertan son críticos.",
    controles = {
        { tipo = "interruptor", clave = "activo", nombre = "Activo" },
    },
    leer = function(listo)
        Canal.Interruptor:RequestToServer({ accion = "estado" }, conNota(listo))
    end,
    cambiar = function(clave, valor, listo)
        Canal.Interruptor:RequestToServer({ accion = "poner", clave = clave, valor = valor }, conNota(listo))
    end,
}
