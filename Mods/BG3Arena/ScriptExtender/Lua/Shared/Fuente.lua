-- Lee del juego las criaturas que la arena puede invocar: todas las
-- plantillas de personaje, con su nombre, sus stats y su nivel.
-- Cada lectura va protegida: una plantilla sin el campo esperado se salta en
-- lugar de romper el catálogo entero.

local Fuente = {}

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

-- El nivel que traen unas stats de personaje; nil si no lo dicen.
local niveles = {}

local function nivelDeStat(stat)
    if stat == nil or stat == "" then
        return nil
    end
    if niveles[stat] == nil then
        local ok, nivel = pcall(function()
            return Ext.Stats.Get(stat).Level
        end)
        niveles[stat] = ok and tonumber(nivel) or false
    end
    return niveles[stat] or nil
end

-- Todas las plantillas de personaje del juego.
function Fuente.criaturas()
    local lista = {}
    local ok, plantillas = pcall(Ext.Template.GetAllRootTemplates)
    if not ok or plantillas == nil then
        return lista
    end
    for id, plantilla in pairs(plantillas) do
        local leida, criatura = pcall(function()
            if plantilla.TemplateType ~= "character" then
                return nil
            end
            local stat = plantilla.Stats and tostring(plantilla.Stats) or ""
            -- El nivel propio de la plantilla manda; si no lo trae, el de sus stats.
            local nivel = tonumber(plantilla.LevelOverride)
            if nivel == nil or nivel <= 0 then
                nivel = nivelDeStat(stat)
            end
            return {
                plantilla = tostring(id),
                nombre = traducir(plantilla.DisplayName),
                stat = stat,
                nivel = nivel,
                jugador = plantilla.IsPlayer == true,
            }
        end)
        if leida and criatura ~= nil then
            lista[#lista + 1] = criatura
        end
    end
    return lista
end

-- Si esa plantilla es de un personaje del juego que no es jugable. Es lo que
-- comprueba el servidor antes de crear nada.
function Fuente.esCriatura(plantilla)
    local ok, vale = pcall(function()
        local t = Ext.Template.GetRootTemplate(plantilla)
        return t ~= nil and t.TemplateType == "character" and t.IsPlayer ~= true
    end)
    return ok and vale == true
end

return Fuente
