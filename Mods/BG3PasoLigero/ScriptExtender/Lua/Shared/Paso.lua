-- Paso ligero: el grupo corre más rápido fuera de combate.
--
-- Cada personaje tiene en su plantilla varias velocidades. Fuera de combate
-- corre con la de «carrera»; en combate se mueve con otra (la de esprintar),
-- y lo que puede andar en un turno depende de su recurso de movimiento. El mod
-- solo cambia la de carrera, así que el combate queda como estaba.
--
-- Lógica pura, sin llamadas al juego: recibe un «juego» con estas funciones y
-- así se prueba fuera (tests/test_paso.lua).
--
-- juego.grupo()               -> lista de personajes del grupo
-- juego.plantilla(personaje)  -> id de su plantilla, o nil
-- juego.leer(personaje)       -> velocidad de carrera de su plantilla, o nil
-- juego.poner(personaje, v)   -> la cambia
--
-- No guarda la velocidad original de nadie: el Lua del mod se reinicia al
-- cargar una partida y la plantilla podría seguir cambiada, y leerla entonces
-- como «original» la subiría otra vez en cada carga. En su lugar solo conoce
-- unos pocos valores: la carrera normal del juego y las rápidas que se pueden
-- elegir (Paso.FACTORES). Una plantilla con otra velocidad (un animal, una
-- criatura) no se toca.

local Paso = {}

-- La carrera de todas las plantillas jugables del juego, en metros por
-- segundo (medido: 240 de 240).
Paso.NORMAL = 3.75

-- El doble: 7,5 m/s. Con una vez y media (5,625) se notaba poco, porque
-- quedaba por debajo de los 6 m/s con los que el juego ya mueve a los
-- personajes en combate. Para que se note hay que pasar de esos 6.
Paso.FACTOR = 2
Paso.RAPIDA = Paso.NORMAL * Paso.FACTOR

-- Las velocidades que se pueden elegir, como múltiplos de la normal. Es una
-- lista cerrada a propósito: así el mod reconoce una plantilla que quedó
-- rápida con otro ajuste (de otra partida, sin reiniciar el juego) y la puede
-- cambiar o devolver a la normal.
Paso.FACTORES = { 1.25, 1.5, 1.75, 2, 2.5, 3 }

-- El juego guarda las velocidades con menos decimales que Lua.
local function es(valor, referencia)
    return type(valor) == "number" and math.abs(valor - referencia) < 0.001
end

-- Un factor escrito por el usuario: uno de la lista. nil si no vale.
function Paso.factorValido(valor)
    local n = tonumber(valor)
    if n == nil then
        return nil
    end
    for _, factor in ipairs(Paso.FACTORES) do
        if es(n, factor) then
            return factor
        end
    end
    return nil
end

-- La carrera rápida con ese factor; con uno que no vale, la de partida.
function Paso.rapida(factor)
    return Paso.NORMAL * (Paso.factorValido(factor) or Paso.FACTOR)
end

-- Un número como se enseña: con coma y sin ceros de más («7,5», «2»).
local function decimal(n)
    local texto = string.format("%.2f", n)
    texto = string.gsub(texto, "0+$", "")
    texto = string.gsub(texto, "%.$", "")
    return (string.gsub(texto, "%.", ","))
end

-- El factor como se enseña en el menú: «x2 (7,5 m/s)». La velocidad, con un
-- decimal y redondeada hacia arriba en el medio (5,625 es «5,6»; 11,25, «11,3»).
function Paso.textoFactor(factor)
    local valido = Paso.factorValido(factor) or Paso.FACTOR
    local velocidad = math.floor(Paso.NORMAL * valido * 10 + 0.5) / 10
    return string.format("x%s (%s m/s)", decimal(valido), decimal(velocidad))
end

function Paso.nuevo(juego)
    local p = { activo = true, factor = Paso.FACTOR }

    -- Si la velocidad es alguna de las rápidas que el mod sabe poner.
    local function esRapida(valor)
        for _, factor in ipairs(Paso.FACTORES) do
            if es(valor, Paso.NORMAL * factor) then
                return true
            end
        end
        return false
    end

    -- Pone la rápida elegida a quien corre a la normal o a otra de las
    -- rápidas. Devuelve si la cambió.
    function p.aplicar(personaje)
        local actual = juego.leer(personaje)
        local destino = Paso.rapida(p.factor)
        if es(actual, destino) then
            return false
        end
        if es(actual, Paso.NORMAL) or esRapida(actual) then
            juego.poner(personaje, destino)
            return true
        end
        return false
    end

    -- Devuelve a la normal a quien corre con cualquiera de las rápidas.
    function p.retirar(personaje)
        if esRapida(juego.leer(personaje)) then
            juego.poner(personaje, Paso.NORMAL)
            return true
        end
        return false
    end

    -- Elige la velocidad. Devuelve si el factor vale; quien llama repasa después.
    function p.ponerFactor(valor)
        local factor = Paso.factorValido(valor)
        if factor == nil then
            return false
        end
        p.factor = factor
        return true
    end

    -- Deja a todo el grupo como diga el interruptor. Se puede llamar las veces
    -- que haga falta: no acumula. Devuelve cuántos corren rápido y a cuántos
    -- hubo que cambiar en esta pasada.
    function p.repasar()
        local rapidos, cambiados = 0, 0
        for _, personaje in ipairs(juego.grupo()) do
            local cambiado
            if p.activo then
                cambiado = p.aplicar(personaje)
            else
                cambiado = p.retirar(personaje)
            end
            if cambiado then
                cambiados = cambiados + 1
            end
            if es(juego.leer(personaje), Paso.rapida(p.factor)) then
                rapidos = rapidos + 1
            end
        end
        return rapidos, cambiados
    end

    function p.activar(valor)
        p.activo = valor and true or false
        return p.repasar()
    end

    -- Alguien entra en el grupo.
    function p.entra(personaje)
        if p.activo then
            return p.aplicar(personaje)
        end
        return false
    end

    -- Alguien sale del grupo: vuelve a la carrera normal, salvo que otro
    -- personaje del grupo use la misma plantilla (le quitaría el paso a él).
    function p.sale(personaje)
        local plantilla = juego.plantilla(personaje)
        for _, otro in ipairs(juego.grupo()) do
            if otro ~= personaje and juego.plantilla(otro) == plantilla then
                return false
            end
        end
        return p.retirar(personaje)
    end

    return p
end

return Paso
