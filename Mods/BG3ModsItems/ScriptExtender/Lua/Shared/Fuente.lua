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

function Fuente.nombre(plantilla)
    local ok, texto = pcall(function()
        local t = Ext.Template.GetRootTemplate(plantilla)
        if t == nil or t.DisplayName == nil then
            return nil
        end
        local handle = t.DisplayName.Handle.Handle
        if handle == nil or handle == "" then
            return nil
        end
        return Ext.Loca.GetTranslatedString(handle, "")
    end)
    if ok then
        return texto
    end
    return nil
end

return Fuente
