-- Dado trucado: las tiradas del grupo salen siempre 20.
--
-- Lógica pura, sin llamadas al juego. Recibe un «juego» con tres funciones:
--
-- juego.grupo()             -> lista de personajes del grupo
-- juego.poner(personaje, efecto)
-- juego.quitar(personaje, efecto)
--
-- Los efectos se guardan con la partida, así que quitar el mod no los quita:
-- hay que desactivar el dado antes (Dado.activar(false)).

local Dado = {}

-- Los efectos del motor que lo consiguen. El juego ya usa los dos: el mínimo
-- de tirada en «Talento fiable» (con 10) y el crítico seguro en la magia salvaje.
Dado.EFECTOS = {
    "MinimumRollResult(SkillCheck,20)",   -- pruebas de habilidad, también las de diálogo y las pasivas
    "MinimumRollResult(RawAbility,20)",   -- pruebas de característica
    "MinimumRollResult(SavingThrow,20)",  -- tiradas de salvación
    "MinimumRollResult(Attack,20)",       -- tiradas de ataque
    "CriticalHit(AttackRoll,Success,Always)", -- los ataques que aciertan son críticos
}

function Dado.nuevo(juego)
    local dado = { activo = true }

    -- Se quita antes de poner: poner dos veces el mismo efecto lo duplica.
    function dado.aplicar(personaje)
        for _, efecto in ipairs(Dado.EFECTOS) do
            juego.quitar(personaje, efecto)
            if dado.activo then
                juego.poner(personaje, efecto)
            end
        end
    end

    function dado.retirar(personaje)
        for _, efecto in ipairs(Dado.EFECTOS) do
            juego.quitar(personaje, efecto)
        end
    end

    -- Deja a todo el grupo como diga el interruptor.
    function dado.repasar()
        local n = 0
        for _, personaje in ipairs(juego.grupo() or {}) do
            dado.aplicar(personaje)
            n = n + 1
        end
        return n
    end

    function dado.activar(valor)
        dado.activo = valor and true or false
        return dado.repasar()
    end

    -- Alguien entra en el grupo: recibe los efectos si el dado está activo.
    function dado.entra(personaje)
        dado.aplicar(personaje)
    end

    -- Alguien sale del grupo: se queda sin ellos, esté activo o no.
    function dado.sale(personaje)
        dado.retirar(personaje)
    end

    return dado
end

return Dado
