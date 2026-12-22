-- Recibe los pedidos de la ventana y mete el objeto en el inventario.
-- El servidor no se fía del cliente: solo entrega plantillas y variantes que
-- estén en su propia lista de armas, armaduras y equipo.

local Catalogo = Ext.Require("Shared/Catalogo.lua")
local Fuente = Ext.Require("Shared/Fuente.lua")
local Tesoro = Ext.Require("Shared/Tesoro.lua")
local Canal = Ext.Require("Shared/Canal.lua")

-- Lo que se espera entre quitar la marca de tesoro y mirar si se fue. Medido
-- en el juego: se va uno o dos instantes después de quitarla.
local ESPERA_MS = 100

local permitidas = nil -- plantilla -> true
local variantes = nil -- stat -> plantilla

local function cargarPermitidos()
    if permitidas == nil then
        -- El servidor no necesita los nombres: cualquier texto vale para construir la lista.
        local fuenteSinNombres = {
            objetos = Fuente.objetos,
            stat = Fuente.stat,
            nombre = function(plantilla)
                return plantilla
            end,
        }
        permitidas = {}
        for _, entrada in ipairs(Catalogo.construir(fuenteSinNombres)) do
            permitidas[entrada.plantilla] = true
        end
        -- Vale cualquier variante que sea equipo. La ventana enseña menos (quita
        -- las que son iguales a otra fila), y esa criba depende de los nombres,
        -- que aquí no se leen.
        variantes = {}
        for _, v in ipairs(Fuente.variantes()) do
            local stat = string.sub(v.stat, 1, 1) ~= "_" and Fuente.stat(v.stat)
            if stat and Catalogo.categoria(v.tipo, stat.Slot, stat.ArmorType) then
                variantes[v.stat] = v.plantilla
            end
        end
    end
end

-- El personaje que pidió el objeto, si es del grupo; si no, el anfitrión.
local function destinoValido(destino)
    if type(destino) == "string" and destino ~= "" then
        local ok, enGrupo = pcall(Osi.IsPartyMember, destino, 0)
        if ok and enGrupo == 1 then
            return destino
        end
    end
    return Osi.GetHostCharacter()
end

local function protegido(que, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        Ext.Log.PrintError("BG3ModsItems: fallo al " .. que .. ": " .. tostring(err))
    end
    return ok, err
end

-- Las variantes se entregan por sus stats, con una tabla de tesoro propia.
local tesoro = Tesoro.nuevo({
    definir = function(categoria, tabla)
        Ext.Stats.TreasureCategory.Update(categoria.Category, categoria)
        Ext.Stats.TreasureTable.Update(tabla)
    end,
    marcada = function(destino)
        local entidad = Ext.Entity.Get(destino)
        return entidad ~= nil and entidad.HasGeneratedTreasure ~= nil
    end,
    desmarcar = function(destino)
        Ext.Entity.Get(destino):RemoveComponent("HasGeneratedTreasure")
    end,
    generar = function(destino, tabla)
        Osi.GenerateTreasure(destino, tabla, 1, destino)
    end,
    luego = function(fn)
        Ext.Timer.WaitFor(ESPERA_MS, function()
            protegido("entregar una variante", fn)
        end)
    end,
    avisar = function(texto)
        Ext.Log.PrintError("BG3ModsItems: " .. texto)
    end,
})

Canal.Pedido:SetRequestHandler(function(datos)
    cargarPermitidos()
    local plantilla = datos and datos.plantilla
    local stat = datos and datos.stat
    if type(plantilla) ~= "string" then
        return { ok = false, mensaje = "Ese objeto no está en el catálogo." }
    end
    local cantidad = Catalogo.cantidadValida(datos.cantidad)
    local destino = destinoValido(datos.destino)

    if stat ~= nil then
        if type(stat) ~= "string" or variantes[stat] ~= plantilla then
            return { ok = false, mensaje = "Ese objeto no está en el catálogo." }
        end
        if not protegido("entregar una variante", tesoro.entregar, destino, stat, cantidad) then
            return { ok = false, mensaje = "El juego no pudo crear el objeto." }
        end
        return { ok = true, cantidad = cantidad }
    end

    if not permitidas[plantilla] then
        return { ok = false, mensaje = "Ese objeto no está en el catálogo." }
    end
    if not protegido("crear el objeto", Osi.TemplateAddTo, plantilla, destino, cantidad, 1) then
        return { ok = false, mensaje = "El juego no pudo crear el objeto." }
    end
    return { ok = true, cantidad = cantidad }
end)
