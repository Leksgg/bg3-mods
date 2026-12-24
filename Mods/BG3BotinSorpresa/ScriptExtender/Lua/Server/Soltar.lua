-- Conecta el botín sorpresa con el juego: escucha cada muerte, decide si cae
-- algo, lo mete en el inventario de quien mató y avisa a los clientes. También
-- atiende el interruptor y los ajustes (el atajo de teclado y el menú del
-- cliente, y el comando «botin»).

local Botin = Ext.Require("Shared/Botin.lua")
local Fuente = Ext.Require("Shared/Fuente.lua")
local Canal = Ext.Require("Shared/Canal.lua")

local SIN_NADIE = "00000000-0000-0000-0000-000000000000"

-- El juego nombra a un personaje unas veces con su identificador solo y otras
-- con el nombre delante («S_Player_Astarion_c7c1…»). Se usa siempre el
-- identificador, que son los últimos 36 caracteres, para poder compararlos.
-- nil si no hay nadie (una muerte por caída, por ejemplo).
local function id(quien)
    if quien == nil then
        return nil
    end
    local texto = string.sub(tostring(quien), -36)
    if #texto < 36 or texto == SIN_NADIE then
        return nil
    end
    return texto
end

-- Una consulta al juego que puede fallar si se le pregunta por algo que no
-- es un personaje: entonces la respuesta es «no».
local function es(consulta, quien)
    local ok, valor = pcall(consulta, quien)
    return ok and valor == 1
end

-- La reserva se arma una vez, la primera vez que hace falta. Una reserva
-- vacía (el juego aún no cargó las stats) no se guarda.
local reserva = nil

local function leerReserva()
    if reserva == nil then
        local leida = Botin.reserva(Fuente)
        if leida.total > 0 then
            reserva = leida
            Ext.Log.Print(string.format(
                "BG3BotinSorpresa: %d objetos en la reserva (%d comunes, %d poco comunes, %d raros, %d muy raros, %d legendarios)",
                leida.total, #leida.Common, #leida.Uncommon, #leida.Rare, #leida.VeryRare, #leida.Legendary))
        end
        return leida
    end
    return reserva
end

local function grupo()
    local lista = {}
    for _, fila in pairs(Osi.DB_Players:Get(nil)) do
        lista[#lista + 1] = id(fila[1])
    end
    return lista
end

local botin = Botin.nuevo({
    grupo = grupo,
    esPersonaje = function(quien)
        return es(Osi.IsCharacter, quien)
    end,
    esInvocacion = function(quien)
        return es(Osi.IsSummon, quien)
    end,
    dueno = function(quien)
        local ok, dueno = pcall(Osi.CharacterGetOwner, quien)
        if ok then
            return id(dueno)
        end
        return nil
    end,
    jefe = function(quien)
        return es(Osi.IsBoss, quien)
    end,
    azar = function()
        if Ext.Math ~= nil and Ext.Math.Random ~= nil then
            return Ext.Math.Random()
        end
        return math.random()
    end,
    reserva = leerReserva,
    dar = function(personaje, plantilla)
        Osi.TemplateAddTo(plantilla, personaje, 1, 1)
    end,
})

local function protegido(que, fn, ...)
    local ok, a = pcall(fn, ...)
    if not ok then
        Ext.Log.PrintError("BG3BotinSorpresa: fallo al " .. que .. ": " .. tostring(a))
        return false, nil
    end
    return true, a
end

-- Los ajustes (interruptor, probabilidad, pesos por rareza y rareza mínima
-- de los jefes) se guardan con la partida.
local function leerAjustes()
    PersistentVars = PersistentVars or {}
    botin.configurar(Botin.ajustes(PersistentVars))
end

-- Lo que recibe el cliente: los ajustes y cuántos objetos pueden caer.
local function estado()
    local respuesta = Botin.estado(Botin.ajustes(PersistentVars))
    local ok, leida = protegido("leer la reserva", leerReserva)
    respuesta.reserva = ok and leida and leida.total or 0
    return respuesta
end

-- A quién se le da el botín de prueba: al personaje que pide el cliente, si
-- es del grupo; si no, al anfitrión.
local function destinoDePrueba(pedido)
    local quien = id(pedido)
    if quien ~= nil then
        for _, miembro in ipairs(grupo()) do
            if miembro == quien then
                return quien
            end
        end
    end
    return id(Osi.GetHostCharacter())
end

local function describir()
    return string.format("%s, %s %% por enemigo",
        botin.activo and "activo" or "desactivado", Botin.textoProbabilidad(botin.probabilidad))
end

-- Cuenta el botín a los clientes y lo deja en el registro.
local function contar(resultado)
    Ext.Log.Print(string.format("BG3BotinSorpresa: cae %s (%s) para %s%s",
        resultado.plantilla, tostring(resultado.rareza), tostring(resultado.a), resultado.jefe and ", de jefe" or ""))
    protegido("avisar del botín", function()
        Canal.Aviso:Broadcast({ plantilla = resultado.plantilla, rareza = resultado.rareza, jefe = resultado.jefe })
    end)
end

Ext.Osiris.RegisterListener("KilledBy", 4, "after", function(victima, duenoAtaque, atacante)
    leerAjustes()
    local ok, resultado = protegido("repartir el botín", botin.muerte, id(victima), id(duenoAtaque), id(atacante))
    if ok and resultado ~= nil and resultado.dado then
        contar(resultado)
    end
end)

Ext.Osiris.RegisterListener("LevelGameplayStarted", 2, "after", function()
    leerAjustes()
    Ext.Log.Print("BG3BotinSorpresa: " .. describir())
end)

-- El atajo de teclado y el menú: «alternar» lo enciende o lo apaga, «poner»
-- fija un ajuste, «prueba» da un botín sin matar a nadie; cualquier otra cosa
-- solo pregunta.
Canal.Interruptor:SetRequestHandler(function(datos)
    leerAjustes()
    local prueba = nil
    if type(datos) == "table" and datos.accion == "alternar" then
        PersistentVars.activo = not botin.activo
        leerAjustes()
        Ext.Log.Print("BG3BotinSorpresa: " .. describir())
    elseif type(datos) == "table" and datos.accion == "poner" then
        if Botin.poner(PersistentVars, datos.clave, datos.valor) then
            leerAjustes()
            Ext.Log.Print(string.format("BG3BotinSorpresa: %s = %s", tostring(datos.clave), tostring(datos.valor)))
        end
    elseif type(datos) == "table" and datos.accion == "prueba" then
        local ok, resultado = protegido("dar un botín de prueba", botin.prueba, destinoDePrueba(datos.personaje))
        prueba = { dado = false }
        if ok and resultado ~= nil and resultado.dado then
            contar(resultado)
            prueba = { dado = true, plantilla = resultado.plantilla, rareza = resultado.rareza }
        end
    end
    local respuesta = estado()
    respuesta.prueba = prueba
    return respuesta
end)

-- En la consola del servidor:
--   !botin           dice cómo está
--   !botin on|off    lo enciende o lo apaga
--   !botin 40        pone la probabilidad por enemigo, de 0 a 100
--   !botin prueba    da un botín al anfitrión, sin matar a nadie
Ext.RegisterConsoleCommand("botin", function(_, valor)
    leerAjustes()
    if valor == "on" or valor == "off" then
        PersistentVars.activo = valor == "on"
    elseif valor == "prueba" then
        local ok, resultado = protegido("dar un botín de prueba", botin.prueba, id(Osi.GetHostCharacter()))
        if ok and resultado ~= nil and resultado.dado then
            contar(resultado)
        else
            Ext.Log.Print("BG3BotinSorpresa: no se pudo dar el botín de prueba (" .. tostring(resultado and resultado.motivo) .. ")")
        end
    elseif valor ~= nil then
        local probabilidad = Botin.probabilidadValida(valor)
        if probabilidad == nil then
            Ext.Log.Print("BG3BotinSorpresa: la probabilidad es un número de 0 a 100")
        else
            PersistentVars.probabilidad = probabilidad
        end
    end
    leerAjustes()
    Ext.Log.Print("BG3BotinSorpresa: " .. describir())
end)
