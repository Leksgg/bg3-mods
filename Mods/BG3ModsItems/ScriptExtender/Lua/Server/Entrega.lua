-- Recibe los pedidos de la ventana y mete el objeto en el inventario.
-- El servidor no se fía del cliente: solo entrega plantillas que estén en su
-- propia lista de armas, armaduras y equipo.

local Catalogo = Ext.Require("Shared/Catalogo.lua")
local Fuente = Ext.Require("Shared/Fuente.lua")
local Canal = Ext.Require("Shared/Canal.lua")

local permitidas = nil

local function plantillasPermitidas()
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
    end
    return permitidas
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

Canal.Pedido:SetRequestHandler(function(datos)
    local plantilla = datos and datos.plantilla
    if type(plantilla) ~= "string" or not plantillasPermitidas()[plantilla] then
        return { ok = false, mensaje = "Ese objeto no está en el catálogo." }
    end
    local cantidad = Catalogo.cantidadValida(datos.cantidad)
    local destino = destinoValido(datos.destino)
    local ok, err = pcall(Osi.TemplateAddTo, plantilla, destino, cantidad, 1)
    if not ok then
        Ext.Log.PrintError("BG3ModsItems: TemplateAddTo falló: " .. tostring(err))
        return { ok = false, mensaje = "El juego no pudo crear el objeto." }
    end
    return { ok = true, cantidad = cantidad }
end)
