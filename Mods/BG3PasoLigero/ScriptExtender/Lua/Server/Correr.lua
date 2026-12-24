-- Conecta el paso ligero con el juego: cambia la velocidad de carrera de la
-- plantilla de cada personaje del grupo al cargar la partida y a quien entre
-- después, la devuelve a quien salga, y atiende el interruptor (el atajo de
-- teclado del cliente y el comando «paso»).
--
-- El cambio vive en la memoria del juego y no se guarda con la partida: al
-- quitar el mod y reiniciar el juego, todo vuelve a su velocidad.

local Paso = Ext.Require("Shared/Paso.lua")
local Canal = Ext.Require("Shared/Canal.lua")

-- Cada cuánto se repasa el grupo por si el juego devolvió alguna plantilla a
-- su velocidad (pasó una vez en las pruebas, sin causa conocida).
local REPASO_MS = 10000

-- El juego nombra a un personaje unas veces con su identificador solo y otras
-- con el nombre delante («S_Player_Astarion_c7c1…»). Se usa siempre el
-- identificador, que son los últimos 36 caracteres, para poder compararlos.
local function id(personaje)
    return string.sub(tostring(personaje), -36)
end

-- La plantilla del personaje; nil si no existe o no es un personaje.
local function plantillaDe(personaje)
    local ok, plantilla = pcall(function()
        return Ext.Entity.Get(personaje).ServerCharacter.Template
    end)
    if ok then
        return plantilla
    end
    return nil
end

local paso = Paso.nuevo({
    grupo = function()
        local lista = {}
        for _, fila in pairs(Osi.DB_Players:Get(nil)) do
            lista[#lista + 1] = id(fila[1])
        end
        return lista
    end,
    plantilla = function(personaje)
        local plantilla = plantillaDe(personaje)
        return plantilla and tostring(plantilla.Id) or nil
    end,
    leer = function(personaje)
        local plantilla = plantillaDe(personaje)
        return plantilla and plantilla.MovementSpeedRun or nil
    end,
    poner = function(personaje, velocidad)
        local plantilla = plantillaDe(personaje)
        if plantilla ~= nil then
            plantilla.MovementSpeedRun = velocidad
        end
    end,
})

local function protegido(que, fn, ...)
    local ok, a, b = pcall(fn, ...)
    if not ok then
        Ext.Log.PrintError("BG3PasoLigero: fallo al " .. que .. ": " .. tostring(a))
    end
    return ok, a, b
end

-- El interruptor y la velocidad se guardan con la partida. Sin valor
-- guardado: activo y con la velocidad de partida.
local function leerInterruptor()
    PersistentVars = PersistentVars or {}
    if PersistentVars.activo == nil then
        PersistentVars.activo = true
    end
    paso.activo = PersistentVars.activo
    paso.factor = Paso.factorValido(PersistentVars.factor) or Paso.FACTOR
end

-- Deja al grupo como digan el interruptor y la velocidad. Solo escribe en el
-- registro si se pide o si hubo que cambiar a alguien, para no llenarlo con
-- el repaso. Devuelve cuántos corren a paso ligero.
local function repasar(contar)
    leerInterruptor()
    local ok, rapidos, cambiados = protegido("repasar el grupo", paso.repasar)
    if ok and (contar or cambiados > 0) then
        Ext.Log.Print(string.format("BG3PasoLigero: %s, %s; %d personaje(s) a paso ligero, %d cambiado(s) ahora",
            paso.activo and "activo" or "desactivado", Paso.textoFactor(paso.factor), rapidos, cambiados))
    end
    return ok and rapidos or 0
end

local function cambiar(valor)
    leerInterruptor()
    PersistentVars.activo = valor and true or false
    repasar(true)
    return paso.activo
end

local vigilando = false

local function vigilar()
    Ext.Timer.WaitFor(REPASO_MS, function()
        repasar(false)
        vigilar()
    end)
end

Ext.Osiris.RegisterListener("LevelGameplayStarted", 2, "after", function()
    repasar(true)
    if not vigilando then
        vigilando = true
        vigilar()
    end
end)

Ext.Osiris.RegisterListener("CharacterJoinedParty", 1, "after", function(personaje)
    leerInterruptor()
    protegido("dar el paso ligero a quien entra", paso.entra, id(personaje))
end)

Ext.Osiris.RegisterListener("CharacterLeftParty", 1, "after", function(personaje)
    protegido("quitar el paso ligero a quien sale", paso.sale, id(personaje))
end)

-- El atajo de teclado y el menú: «alternar» lo cambia, «poner» fija un
-- ajuste («activo» o «factor»); cualquier otra cosa solo pregunta.
Canal.Interruptor:SetRequestHandler(function(datos)
    leerInterruptor()
    if type(datos) == "table" and datos.accion == "alternar" then
        cambiar(not paso.activo)
    elseif type(datos) == "table" and datos.accion == "poner" then
        if datos.clave == "activo" and type(datos.valor) == "boolean" then
            cambiar(datos.valor)
        elseif datos.clave == "factor" and Paso.factorValido(datos.valor) ~= nil then
            PersistentVars.factor = Paso.factorValido(datos.valor)
            repasar(true)
        end
    end
    local rapidos = repasar(false)
    return { activo = paso.activo, factor = paso.factor, rapidos = rapidos }
end)

-- «!paso on», «!paso off» o «!paso» para ver el estado, en la consola del servidor.
Ext.RegisterConsoleCommand("paso", function(_, valor)
    leerInterruptor()
    if valor == "on" or valor == "off" then
        cambiar(valor == "on")
    end
    Ext.Log.Print("BG3PasoLigero: " .. (paso.activo and "activo" or "desactivado"))
end)
