-- La sección del botín sorpresa en el menú de mods (BG3Menu, Ctrl + Shift +
-- la letra «m»). El menú la encuentra por el nombre «SeccionMenu»; si ese
-- mod no está instalado, esto no hace nada.

local Botin = Ext.Require("Shared/Botin.lua")
local Fuente = Ext.Require("Shared/Fuente.lua")
local Canal = Ext.Require("Shared/Canal.lua")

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

-- Añade a la respuesta del servidor la frase que el menú enseña como estado.
local function conNota(listo)
    return function(estado)
        if type(estado) == "table" then
            estado.nota = string.format("%d objetos del juego pueden caer.", estado.reserva or 0)
        end
        listo(estado)
    end
end

local controles = {
    { tipo = "interruptor", clave = "activo", nombre = "Activo" },
    { tipo = "entero", clave = "probabilidad", nombre = "Probabilidad por enemigo (%)", min = 0, max = 100 },
    { tipo = "texto", nombre = "Peso de cada rareza: cuanto más alto, más veces cae. Con 0, no cae nunca." },
}

local rarezas = {}
for _, rareza in ipairs(Botin.ORDEN) do
    controles[#controles + 1] = {
        tipo = "entero",
        clave = "peso_" .. rareza,
        nombre = Botin.NOMBRE_RAREZA[rareza],
        min = 0,
        max = 100,
    }
    rarezas[#rarezas + 1] = { valor = rareza, nombre = Botin.NOMBRE_RAREZA[rareza] }
end

controles[#controles + 1] = { tipo = "texto", nombre = "Los jefes sueltan siempre, y nunca por debajo de esta rareza:" }
controles[#controles + 1] = { tipo = "opcion", clave = "desdeJefe", nombre = "Rareza mínima de jefe", opciones = rarezas }
controles[#controles + 1] = {
    tipo = "boton",
    nombre = "Dar un botín de prueba",
    pulsar = function(listo)
        Canal.Interruptor:RequestToServer({ accion = "prueba", personaje = personajeControlado() }, function(respuesta)
            local prueba = type(respuesta) == "table" and respuesta.prueba or nil
            if type(prueba) == "table" and prueba.dado then
                listo(Botin.mensajeBotin(Fuente.nombre(prueba.plantilla), prueba.rareza, false))
            else
                listo("No se pudo dar el botín de prueba.")
            end
        end)
    end,
}

SeccionMenu = {
    titulo = "Botín sorpresa",
    orden = 50,
    atajo = "Ctrl + Shift + letra b",
    descripcion = "Cada enemigo que mata tu grupo puede soltar un arma, una armadura o una pieza de equipo al azar, directa al inventario de quien dio el golpe final.",
    controles = controles,
    leer = function(listo)
        Canal.Interruptor:RequestToServer({ accion = "estado" }, conNota(listo))
    end,
    cambiar = function(clave, valor, listo)
        Canal.Interruptor:RequestToServer({ accion = "poner", clave = clave, valor = valor }, conNota(listo))
    end,
}
