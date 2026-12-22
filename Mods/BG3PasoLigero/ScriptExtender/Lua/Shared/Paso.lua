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
-- dos valores: la carrera normal del juego y la rápida. Una plantilla con otra
-- velocidad (un animal, una criatura) no se toca.

local Paso = {}

-- La carrera de todas las plantillas jugables del juego, en metros por
-- segundo (medido: 240 de 240).
Paso.NORMAL = 3.75

-- El doble: 7,5 m/s. Con una vez y media (5,625) se notaba poco, porque
-- quedaba por debajo de los 6 m/s con los que el juego ya mueve a los
-- personajes en combate. Para que se note hay que pasar de esos 6.
Paso.FACTOR = 2
Paso.RAPIDA = Paso.NORMAL * Paso.FACTOR

-- El juego guarda las velocidades con menos decimales que Lua.
local function es(valor, referencia)
    return type(valor) == "number" and math.abs(valor - referencia) < 0.001
end

function Paso.nuevo(juego)
    local p = { activo = true }

    -- Cambia la carrera del personaje solo si está en `de`. Devuelve si la cambió.
    local function cambiar(personaje, de, a)
        if es(juego.leer(personaje), de) then
            juego.poner(personaje, a)
            return true
        end
        return false
    end

    function p.aplicar(personaje)
        return cambiar(personaje, Paso.NORMAL, Paso.RAPIDA)
    end

    function p.retirar(personaje)
        return cambiar(personaje, Paso.RAPIDA, Paso.NORMAL)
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
            if es(juego.leer(personaje), Paso.RAPIDA) then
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
