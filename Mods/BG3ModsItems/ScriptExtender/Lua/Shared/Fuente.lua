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

-- Todas las plantillas de objeto del juego cuyas stats son de arma o de armadura.
function Fuente.objetos()
    local tipoDe = {}
    for _, tipo in ipairs({ "Weapon", "Armor" }) do
        for _, nombre in ipairs(Fuente.listar(tipo)) do
            tipoDe[nombre] = tipo
        end
    end
    local lista = {}
    local ok, plantillas = pcall(Ext.Template.GetAllRootTemplates)
    if not ok or plantillas == nil then
        return lista
    end
    for id, plantilla in pairs(plantillas) do
        local leida, stat = pcall(function()
            if plantilla.TemplateType == "item" then
                return plantilla.Stats
            end
            return nil
        end)
        if leida and stat ~= nil and tipoDe[stat] then
            lista[#lista + 1] = { plantilla = tostring(id), stat = tostring(stat), tipo = tipoDe[stat] }
        end
    end
    return lista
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
