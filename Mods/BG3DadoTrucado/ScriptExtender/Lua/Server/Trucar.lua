-- Conecta el dado con el juego: aplica los efectos al grupo al cargar la
-- partida y a quien entre después, los quita a quien salga, y atiende el
-- interruptor (el atajo de teclado del cliente y el comando «dado»).

local Dado = Ext.Require("Shared/Dado.lua")
local Canal = Ext.Require("Shared/Canal.lua")

-- Con este nombre se marcan los efectos, para quitar solo los de este mod.
local ORIGEN = "BG3DadoTrucado"

-- Lo que se espera entre quitar y poner. Con 250 ms, medido en el juego, queda
-- una sola copia de cada efecto; sin espera, ninguna.
local ESPERA_MS = 250

local dado = Dado.nuevo({
    grupo = function()
        local lista = {}
        for _, fila in pairs(Osi.DB_Players:Get(nil)) do
            lista[#lista + 1] = fila[1]
        end
        return lista
    end,
    poner = function(personaje, efecto)
        Osi.AddBoosts(personaje, efecto, ORIGEN, "")
    end,
    quitar = function(personaje, efecto)
        Osi.RemoveBoosts(personaje, efecto, 0, ORIGEN, "")
    end,
    luego = function(fn)
        Ext.Timer.WaitFor(ESPERA_MS, function()
            local ok, err = pcall(fn)
            if not ok then
                Ext.Log.PrintError("BG3DadoTrucado: fallo al poner el dado: " .. tostring(err))
            end
        end)
    end,
})

local function protegido(que, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        Ext.Log.PrintError("BG3DadoTrucado: fallo al " .. que .. ": " .. tostring(err))
    end
    return ok, err
end

-- El interruptor se guarda con la partida. Sin valor guardado, activo.
local function leerInterruptor()
    PersistentVars = PersistentVars or {}
    if PersistentVars.activo == nil then
        PersistentVars.activo = true
    end
    dado.activo = PersistentVars.activo
end

local function repasar()
    leerInterruptor()
    local ok, n = protegido("repasar el grupo", dado.repasar)
    if ok then
        Ext.Log.Print(string.format("BG3DadoTrucado: %s en %d personaje(s)", dado.activo and "activo" or "desactivado", n))
    end
end

-- Enciende o apaga el dado para todo el grupo y lo deja guardado.
local function cambiar(valor)
    leerInterruptor()
    PersistentVars.activo = valor and true or false
    repasar()
    return dado.activo
end

Ext.Osiris.RegisterListener("LevelGameplayStarted", 2, "after", function()
    repasar()
end)

Ext.Osiris.RegisterListener("CharacterJoinedParty", 1, "after", function(personaje)
    leerInterruptor()
    protegido("poner el dado a quien entra", dado.entra, personaje)
end)

Ext.Osiris.RegisterListener("CharacterLeftParty", 1, "after", function(personaje)
    protegido("quitar el dado a quien sale", dado.sale, personaje)
end)

-- El atajo de teclado y el menú: «alternar» lo cambia, «poner» lo deja como
-- se pida; cualquier otra cosa solo pregunta.
Canal.Interruptor:SetRequestHandler(function(datos)
    leerInterruptor()
    if type(datos) == "table" and datos.accion == "alternar" then
        cambiar(not dado.activo)
    elseif type(datos) == "table" and datos.accion == "poner" and datos.clave == "activo"
        and type(datos.valor) == "boolean" and datos.valor ~= dado.activo then
        -- Solo si cambia: volver a poner los efectos sin motivo los quita un instante.
        cambiar(datos.valor)
    end
    return { activo = dado.activo }
end)

-- «!dado on», «!dado off» o «!dado» para ver el estado, en la consola del servidor.
Ext.RegisterConsoleCommand("dado", function(_, valor)
    leerInterruptor()
    if valor == "on" or valor == "off" then
        cambiar(valor == "on")
    end
    Ext.Log.Print("BG3DadoTrucado: " .. (dado.activo and "activo" or "desactivado"))
end)
