-- Fuente real del catálogo: lee stats, plantillas y textos del juego.
-- Cada lectura va protegida: si una stat o una plantilla no tiene el campo
-- esperado, ese objeto se salta en lugar de romper el catálogo entero.

local Fuente = {}

function Fuente.listar(tipo)
    local ok, lista = pcall(Ext.Stats.GetStats, tipo)
    if ok and lista then
        return lista
    end
    return {}
end

function Fuente.stat(nombre)
    local ok, datos = pcall(function()
        local s = Ext.Stats.Get(nombre)
        if s == nil then
            return nil
        end
        return { Slot = s.Slot, Rarity = s.Rarity, RootTemplate = s.RootTemplate }
    end)
    if ok then
        return datos
    end
    return nil
end

-- Lee un campo de la plantilla raíz; nil si la plantilla o el campo no existen.
local function deLaPlantilla(plantilla, leer)
    local ok, valor = pcall(function()
        local t = Ext.Template.GetRootTemplate(plantilla)
        if t == nil then
            return nil
        end
        return leer(t)
    end)
    if ok then
        return valor
    end
    return nil
end

-- Texto en el idioma del juego de un TranslatedString de la plantilla.
local function traducir(cadena)
    if cadena == nil then
        return nil
    end
    local handle = cadena.Handle.Handle
    if handle == nil or handle == "" then
        return nil
    end
    return Ext.Loca.GetTranslatedString(handle, "")
end

function Fuente.nombre(plantilla)
    return deLaPlantilla(plantilla, function(t)
        return traducir(t.DisplayName)
    end)
end

-- Descripción tal como la trae el juego, con sus marcas (se limpian en Catalogo).
function Fuente.descripcion(plantilla)
    return deLaPlantilla(plantilla, function(t)
        return traducir(t.Description)
    end)
end

-- Nombre del icono del inventario, para Ext.IMGUI (AddIcon).
function Fuente.icono(plantilla)
    return deLaPlantilla(plantilla, function(t)
        local icono = t.Icon
        if icono == nil or icono == "" then
            return nil
        end
        return icono
    end)
end

return Fuente
