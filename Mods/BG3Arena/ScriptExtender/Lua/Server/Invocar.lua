-- Conecta la arena con el juego: crea las criaturas, las vuelve hostiles al
-- grupo, las retira y atiende lo que pide el cliente (la ventana, el atajo y
-- el menú de mods) y el comando «arena».
--
-- No se fía del cliente: la plantilla tiene que ser de un personaje del juego,
-- el personaje del grupo, y el juego decide dónde caben.

local Arena = Ext.Require("Shared/Arena.lua")
local Fuente = Ext.Require("Shared/Fuente.lua")
local Canal = Ext.Require("Shared/Canal.lua")

-- Hasta cuántos metros del punto pedido busca el juego un sitio libre.
local RADIO = 3

-- El juego nombra a un personaje unas veces con su identificador solo y otras
-- con el nombre delante («S_Player_Astarion_c7c1…»). Se usa siempre el
-- identificador, que son los últimos 36 caracteres, para poder compararlos.
local function id(personaje)
    return string.sub(tostring(personaje), -36)
end

-- Una consulta al juego que puede fallar si se le pregunta por algo que ya
-- no existe: entonces la respuesta es «no».
local function es(consulta, quien)
    local ok, valor = pcall(consulta, quien)
    return ok and valor == 1
end

-- Las criaturas invocadas se guardan con la partida, para poder retirarlas
-- después de cargar.
local function registro()
    PersistentVars = PersistentVars or {}
    if type(PersistentVars.criaturas) ~= "table" then
        PersistentVars.criaturas = {}
    end
    return PersistentVars.criaturas
end

local arena = Arena.nuevo({
    grupo = function()
        local lista = {}
        for _, fila in pairs(Osi.DB_Players:Get(nil)) do
            lista[#lista + 1] = id(fila[1])
        end
        return lista
    end,
    anfitrion = function()
        local anfitrion = Osi.GetHostCharacter()
        return anfitrion and id(anfitrion) or nil
    end,
    esCriatura = Fuente.esCriatura,
    posicion = function(personaje)
        return Osi.GetPosition(personaje)
    end,
    suelo = function(x, y, z, personaje)
        return Osi.FindValidPosition(x, y, z, RADIO, personaje, 0)
    end,
    -- Temporal: el juego la trata como una criatura de paso. Con la
    -- animación de aparición y sin evento al terminar.
    crear = function(plantilla, x, y, z)
        local criatura = Osi.CreateAt(plantilla, x, y, z, 1, 1, "")
        if criatura == nil or criatura == "" then
            return nil
        end
        return tostring(criatura)
    end,
    -- Hostilidad entre dos personajes, sin tocar la facción de nadie.
    enemistar = function(criatura, personaje)
        Osi.SetRelationTemporaryHostile(criatura, personaje)
    end,
    existe = function(criatura)
        return es(Osi.Exists, criatura)
    end,
    muerto = function(criatura)
        return es(Osi.IsDead, criatura)
    end,
    -- Primero fuera de escena, por si el juego tarda en borrarla.
    borrar = function(criatura)
        pcall(Osi.SetOnStage, criatura, 0)
        Osi.RequestDeleteTemporary(criatura)
    end,
    registro = registro,
})

-- La distancia de aparición se guarda con la partida.
local function leerAjustes()
    PersistentVars = PersistentVars or {}
    arena.distancia = Arena.distanciaValida(PersistentVars.distancia) or Arena.DISTANCIA
end

local function enPie()
    local ok, vivas = pcall(arena.enPie)
    if not ok then
        Ext.Log.PrintError("BG3Arena: fallo al contar las criaturas: " .. tostring(vivas))
        return 0
    end
    return vivas
end

local function atender(datos)
    leerAjustes()
    local ok, respuesta = pcall(arena.atender, datos)
    if not ok then
        Ext.Log.PrintError("BG3Arena: fallo en la arena: " .. tostring(respuesta))
        return { ok = false, motivo = "error" }
    end
    if respuesta.ok and respuesta.accion == "invocar" then
        Ext.Log.Print(string.format("BG3Arena: %d de %d criatura(s) invocada(s) de la plantilla %s",
            respuesta.creadas, respuesta.pedidas, tostring(datos.plantilla)))
    elseif respuesta.ok then
        Ext.Log.Print(string.format("BG3Arena: arena limpia, %d criatura(s) retirada(s)", respuesta.retiradas))
    else
        Ext.Log.Print("BG3Arena: pedido rechazado (" .. tostring(respuesta.motivo) .. ")")
    end
    return respuesta
end

-- La ventana, el atajo y el menú: «invocar» y «limpiar» actúan, «poner» fija
-- la distancia; cualquier otra cosa solo pregunta. La respuesta lleva siempre
-- el estado, y el resultado de la orden si hubo alguna.
Canal.Arena:SetRequestHandler(function(datos)
    leerAjustes()
    local resultado = nil
    if type(datos) == "table" and datos.accion == "poner" then
        if datos.clave == "distancia" and Arena.distanciaValida(datos.valor) ~= nil then
            PersistentVars.distancia = Arena.distanciaValida(datos.valor)
            leerAjustes()
        end
    elseif type(datos) == "table" and (datos.accion == "invocar" or datos.accion == "limpiar") then
        resultado = atender(datos)
    end
    return { distancia = arena.distancia, enPie = enPie(), resultado = resultado }
end)

-- «!arena» dice cuántas criaturas hay en pie y «!arena limpiar» las retira,
-- en la consola del servidor.
Ext.RegisterConsoleCommand("arena", function(_, valor)
    if valor == "limpiar" then
        atender({ accion = "limpiar" })
    end
    leerAjustes()
    Ext.Log.Print(string.format("BG3Arena: %d criatura(s) en pie; aparecen a %d m", enPie(), arena.distancia))
end)
