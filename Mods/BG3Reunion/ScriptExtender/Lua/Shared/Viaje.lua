-- Reunión: dos viajes para el grupo, fuera de combate.
--
--   reunir  trae a todos los personajes del grupo junto al que controlas.
--   saltar  lleva al que controlas, con su grupo enlazado, al punto del cursor.
--
-- Lógica pura, sin llamadas al juego: recibe un «juego» con estas funciones y
-- así se prueba fuera (tests/test_viaje.lua).
--
-- juego.grupo()                    -> lista de personajes del grupo
-- juego.anfitrion()                -> el personaje del anfitrión, o nil
-- juego.enCombate(personaje)       -> si está en combate
-- juego.muerto(personaje)          -> si está muerto
-- juego.suelo(x, y, z, personaje)  -> un punto donde cabe, cerca de ese; nil si no hay
-- juego.llevarA(personaje, otro)   -> lo teletransporta junto a otro
-- juego.llevarAPunto(personaje, x, y, z) -> lo teletransporta, con su grupo enlazado

local Viaje = {}

-- Cuántos metros alrededor del cursor se busca un sitio donde quepa el personaje.
Viaje.RADIO = 3

local function numero(n)
    -- Descarta nil, NaN (distinto de sí mismo) e infinitos.
    return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

-- Tres coordenadas válidas a partir de un vector del juego; nil si no lo es.
-- El origen exacto (0, 0, 0) es lo que deja el juego cuando no apunta a nada.
local function coordenadas(vector)
    local ok, x, y, z = pcall(function()
        return vector[1], vector[2], vector[3]
    end)
    if not ok or not (numero(x) and numero(y) and numero(z)) then
        return nil
    end
    if x == 0 and y == 0 and z == 0 then
        return nil
    end
    return { x, y, z }
end

Viaje.coordenadas = coordenadas

-- El punto del mundo bajo el cursor, a partir de lo que da el juego
-- (`Ext.ClientUI.GetPickingHelper(1).Inner`). Primero el punto que toca el
-- cursor; si no vale, el del terreno.
function Viaje.punto(cursor)
    if cursor == nil then
        return nil
    end
    for _, campo in ipairs({ "Position", "WorldPosition" }) do
        local ok, vector = pcall(function()
            return cursor[campo]
        end)
        local punto = ok and coordenadas(vector) or nil
        if punto ~= nil then
            return punto
        end
    end
    return nil
end

-- El texto del aviso para cada respuesta del servidor.
function Viaje.mensaje(respuesta)
    if respuesta == nil then
        return "No hubo respuesta del juego."
    end
    if respuesta.ok then
        if respuesta.accion == "reunir" then
            return string.format("Grupo reunido: %d personaje(s) a tu lado.", respuesta.movidos or 0)
        end
        return "Salto hecho."
    end
    local motivos = {
        combate = "En combate no se puede: termina la pelea primero.",
        solo = "No hay nadie más en el grupo que traer.",
        punto = "Apunta con el cursor a un punto del suelo.",
        suelo = "Ahí no hay sitio donde ponerse. Prueba un punto cercano.",
        personaje = "No encuentro a tu personaje en el grupo.",
        accion = "El juego no entendió la orden.",
    }
    return motivos[respuesta.motivo] or "No se pudo hacer el viaje."
end

function Viaje.nuevo(juego)
    local v = {}

    local function enGrupo(personaje)
        for _, miembro in ipairs(juego.grupo()) do
            if miembro == personaje then
                return true
            end
        end
        return false
    end

    -- Quién viaja: el personaje que pide el cliente, si es del grupo. Si el
    -- cliente no supo decir cuál controla, el anfitrión. Un personaje ajeno
    -- al grupo no se acepta nunca.
    function v.lider(pedido)
        if pedido ~= nil then
            return enGrupo(pedido) and pedido or nil
        end
        local anfitrion = juego.anfitrion()
        if anfitrion ~= nil and enGrupo(anfitrion) then
            return anfitrion
        end
        return nil
    end

    local function alguienEnCombate()
        for _, miembro in ipairs(juego.grupo()) do
            if juego.enCombate(miembro) then
                return true
            end
        end
        return false
    end

    -- Trae a todo el grupo junto al líder. Los muertos se quedan donde están.
    function v.reunir(pedido)
        local lider = v.lider(pedido)
        if lider == nil then
            return { ok = false, accion = "reunir", motivo = "personaje" }
        end
        if alguienEnCombate() then
            return { ok = false, accion = "reunir", motivo = "combate" }
        end
        local movidos = 0
        for _, miembro in ipairs(juego.grupo()) do
            if miembro ~= lider and not juego.muerto(miembro) then
                juego.llevarA(miembro, lider)
                movidos = movidos + 1
            end
        end
        if movidos == 0 then
            return { ok = false, accion = "reunir", motivo = "solo" }
        end
        return { ok = true, accion = "reunir", movidos = movidos }
    end

    -- Lleva al líder, con su grupo enlazado, al punto pedido.
    function v.saltar(pedido, punto)
        local lider = v.lider(pedido)
        if lider == nil then
            return { ok = false, accion = "saltar", motivo = "personaje" }
        end
        local destino = coordenadas(punto)
        if destino == nil then
            return { ok = false, accion = "saltar", motivo = "punto" }
        end
        if alguienEnCombate() then
            return { ok = false, accion = "saltar", motivo = "combate" }
        end
        local x, y, z = juego.suelo(destino[1], destino[2], destino[3], lider)
        if not (numero(x) and numero(y) and numero(z)) then
            return { ok = false, accion = "saltar", motivo = "suelo" }
        end
        juego.llevarAPunto(lider, x, y, z)
        return { ok = true, accion = "saltar", punto = { x, y, z } }
    end

    -- Atiende un pedido del cliente: { accion, lider, punto }.
    function v.atender(datos)
        if type(datos) ~= "table" then
            return { ok = false, motivo = "accion" }
        end
        local lider = datos.lider
        if lider ~= nil and (type(lider) ~= "string" or lider == "") then
            lider = nil
        end
        if datos.accion == "reunir" then
            return v.reunir(lider)
        elseif datos.accion == "saltar" then
            return v.saltar(lider, datos.punto)
        end
        return { ok = false, motivo = "accion" }
    end

    return v
end

return Viaje
