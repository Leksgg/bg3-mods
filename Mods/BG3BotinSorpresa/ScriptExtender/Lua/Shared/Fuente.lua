-- Lo que el botín lee del juego: qué plantillas de objeto son armas o
-- armaduras, su rareza y ranura, su nombre y si son objetos de historia.
-- Cada lectura va protegida: si una stat o una plantilla no tiene el campo
-- esperado, ese objeto se salta en lugar de romper la lista entera.

local Fuente = {}

local function listar(tipo)
    local ok, lista = pcall(Ext.Stats.GetStats, tipo)
    if ok and lista then
        return lista
    end
    return {}
end

-- Las dos lecturas grandes (todas las stats y todas las plantillas) se hacen
-- una vez: no cambian durante la partida.
local tiposLeidos = nil
local plantillasLeidas = nil

-- Las stats de arma y de armadura: nombre -> "Weapon" o "Armor".
local function tiposDeStat()
    if tiposLeidos ~= nil then
        return tiposLeidos
    end
    local tipoDe = {}
    for _, tipo in ipairs({ "Weapon", "Armor" }) do
        for _, nombre in ipairs(listar(tipo)) do
            tipoDe[nombre] = tipo
        end
    end
    -- Una lectura vacía (el juego aún no cargó las stats) no se guarda.
    if next(tipoDe) ~= nil then
        tiposLeidos = tipoDe
    end
    return tipoDe
end

-- Las stats que trae cada plantilla de objeto: id de plantilla -> nombre de stat.
local function statsDePlantilla()
    if plantillasLeidas ~= nil then
        return plantillasLeidas
    end
    local mapa = {}
    local ok, plantillas = pcall(Ext.Template.GetAllRootTemplates)
    if not ok or plantillas == nil then
        return mapa
    end
    for id, plantilla in pairs(plantillas) do
        local leida, stat = pcall(function()
            if plantilla.TemplateType == "item" then
                return plantilla.Stats
            end
            return nil
        end)
        if leida and stat ~= nil then
            mapa[tostring(id)] = tostring(stat)
        end
    end
    if next(mapa) ~= nil then
        plantillasLeidas = mapa
    end
    return mapa
end

-- Todas las plantillas de objeto del juego cuyas stats son de arma o de armadura.
function Fuente.objetos()
    local tipoDe = tiposDeStat()
    local lista = {}
    for id, stat in pairs(statsDePlantilla()) do
        if tipoDe[stat] then
            lista[#lista + 1] = { plantilla = id, stat = stat, tipo = tipoDe[stat] }
        end
    end
    return lista
end

-- La ranura y la rareza de unas stats; nil si no se pueden leer.
function Fuente.stat(nombre)
    local ok, datos = pcall(function()
        local s = Ext.Stats.Get(nombre)
        if s == nil then
            return nil
        end
        return { Slot = s.Slot, Rarity = s.Rarity }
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

-- El nombre del objeto en el idioma del juego; nil si no tiene.
function Fuente.nombre(plantilla)
    return deLaPlantilla(plantilla, function(t)
        local handle = t.DisplayName.Handle.Handle
        if handle == nil or handle == "" then
            return nil
        end
        return Ext.Loca.GetTranslatedString(handle, "")
    end)
end

-- Si el juego marca la plantilla como objeto de historia.
function Fuente.historia(plantilla)
    return deLaPlantilla(plantilla, function(t)
        return t.StoryItem == true
    end) == true
end

return Fuente
