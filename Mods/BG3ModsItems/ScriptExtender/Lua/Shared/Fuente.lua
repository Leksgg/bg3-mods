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

-- Las dos lecturas grandes (todas las stats y todas las plantillas) se hacen
-- una vez: no cambian durante la partida y las usan objetos() y variantes().
local tiposLeidos = nil
local plantillasLeidas = nil

-- Las stats de arma y de armadura: nombre -> "Weapon" o "Armor".
local function tiposDeStat()
    if tiposLeidos ~= nil then
        return tiposLeidos
    end
    local tipoDe = {}
    for _, tipo in ipairs({ "Weapon", "Armor" }) do
        for _, nombre in ipairs(Fuente.listar(tipo)) do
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

-- Las variantes: stats de arma o armadura cuya plantilla trae otras stats.
-- Pedir esa plantilla da las otras; estas solo salen pidiéndolas por sus stats.
function Fuente.variantes()
    local tipoDe = tiposDeStat()
    local dePlantilla = statsDePlantilla()
    local lista = {}
    for nombre, tipo in pairs(tipoDe) do
        local ok, plantilla = pcall(function()
            return Ext.Stats.Get(nombre).RootTemplate
        end)
        local base = ok and plantilla ~= nil and dePlantilla[plantilla]
        if base and base ~= nombre then
            lista[#lista + 1] = { plantilla = plantilla, stat = nombre, tipo = tipo, base = base, tipoBase = tipoDe[base] }
        end
    end
    return lista
end

-- Lo que la ficha enseña de cada tipo de stat. Solo se piden los atributos que
-- existen en ese tipo: pedir uno que no existe llena el registro de avisos.
local ATRIBUTOS_FIRMA = {
    Weapon = {
        "Rarity", "Slot", "Damage", "Damage Type", "VersatileDamage", "Weapon Properties",
        "DefaultBoosts", "Boosts", "BoostsOnEquipMainHand", "BoostsOnEquipOffHand",
        "PassivesOnEquip", "PassivesMainHand", "PassivesOffHand",
    },
    Armor = {
        "Rarity", "Slot", "ArmorClass", "ArmorType", "Armor Class Ability", "Ability Modifier Cap",
        "Boosts", "DefaultBoosts", "PassivesOnEquip",
    },
}

-- Texto con todo lo que la ficha enseña de unas stats. Dos stats con la misma
-- firma son, para quien mira la lista, el mismo objeto.
function Fuente.firma(nombre, tipo)
    local ok, texto = pcall(function()
        local s = Ext.Stats.Get(nombre)
        local partes = { tipo }
        for _, atributo in ipairs(ATRIBUTOS_FIRMA[tipo]) do
            local valor = s[atributo]
            if type(valor) == "table" then
                local trozos = {}
                for _, v in ipairs(valor) do
                    trozos[#trozos + 1] = tostring(v)
                end
                valor = table.concat(trozos, ",")
            end
            partes[#partes + 1] = tostring(valor)
        end
        return table.concat(partes, "|")
    end)
    if ok then
        return texto
    end
    return nil
end

function Fuente.stat(nombre)
    local ok, datos = pcall(function()
        local s = Ext.Stats.Get(nombre)
        if s == nil then
            return nil
        end
        local datos = { Slot = s.Slot, Rarity = s.Rarity, RootTemplate = s.RootTemplate }
        -- Solo las armaduras tienen tipo de armadura; pedirlo a un arma llena el registro de avisos.
        if s.ModifierList == "Armor" then
            datos.ArmorType = tostring(s.ArmorType)
        end
        return datos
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

-- Un atributo de una stat; nil si esa stat no lo tiene.
local function atributo(s, nombre)
    local ok, valor = pcall(function()
        return s[nombre]
    end)
    if ok then
        return valor
    end
    return nil
end

local function lista(tabla)
    local salida = {}
    if type(tabla) == "table" then
        for _, v in ipairs(tabla) do
            salida[#salida + 1] = tostring(v)
        end
    end
    return salida
end

-- Los datos en bruto de lo que hace el objeto, para Efectos.lineas.
-- Solo se piden los atributos que existen en cada tipo de stat: pedir uno
-- que no existe llena el registro de avisos.
function Fuente.detalle(entrada)
    local ok, detalle = pcall(function()
        local s = Ext.Stats.Get(entrada.stat)
        if s == nil then
            return nil
        end
        if entrada.tipo == "Weapon" then
            return {
                dano = s.Damage,
                tipoDano = tostring(s["Damage Type"]),
                versatil = s.VersatileDamage,
                propiedades = lista(s["Weapon Properties"]),
                boosts = { s.DefaultBoosts, s.Boosts, s.BoostsOnEquipMainHand, s.BoostsOnEquipOffHand },
                pasivas = { s.PassivesOnEquip, s.PassivesMainHand, s.PassivesOffHand },
            }
        end
        return {
            claseArmadura = s.ArmorClass,
            caracteristicaCA = tostring(s["Armor Class Ability"]),
            topeCaracteristica = s["Ability Modifier Cap"],
            esEscudo = entrada.esEscudo,
            boosts = { s.DefaultBoosts, s.Boosts },
            pasivas = { s.PassivesOnEquip },
        }
    end)
    if ok then
        return detalle
    end
    return nil
end

-- Todos los efectos de un objeto en bruto: los suyos y los de sus pasivas.
-- Para Efectos.caracteristicas.
function Fuente.efectosEnBruto(entrada)
    local textos = {}
    local detalle = Fuente.detalle(entrada)
    if detalle == nil then
        return textos
    end
    for _, b in ipairs(detalle.boosts or {}) do
        if type(b) == "string" and b ~= "" then
            textos[#textos + 1] = b
        end
    end
    for _, grupo in ipairs(detalle.pasivas or {}) do
        if type(grupo) == "string" then
            for pasiva in string.gmatch(grupo, "[^;]+") do
                local ok, boosts = pcall(function()
                    local s = Ext.Stats.Get(pasiva)
                    return s and s.Boosts or nil
                end)
                if ok and type(boosts) == "string" and boosts ~= "" then
                    textos[#textos + 1] = boosts
                end
            end
        end
    end
    return textos
end

-- Nombre, descripción y parámetros de una pasiva o un conjuro, ya traducidos.
function Fuente.textoDe(nombreStat)
    local ok, texto = pcall(function()
        local s = Ext.Stats.Get(nombreStat)
        if s == nil then
            return nil
        end
        local function traducido(handle)
            if handle == nil or handle == "" then
                return nil
            end
            local t = Ext.Loca.GetTranslatedString(handle, "")
            if t == "" then
                return nil
            end
            return t
        end
        local descripcion = traducido(atributo(s, "Description"))
        local params = atributo(s, "DescriptionParams")
        if descripcion == nil then
            -- Algunas pasivas solo traen la descripción larga.
            descripcion = traducido(atributo(s, "ExtraDescription"))
            params = atributo(s, "ExtraDescriptionParams")
        end
        return { nombre = traducido(atributo(s, "DisplayName")), descripcion = descripcion, params = params }
    end)
    if ok then
        return texto
    end
    return nil
end

return Fuente
