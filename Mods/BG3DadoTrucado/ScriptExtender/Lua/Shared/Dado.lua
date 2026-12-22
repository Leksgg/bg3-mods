-- Dado trucado: las tiradas del grupo salen siempre 20.
--
-- Lógica pura, sin llamadas al juego. Recibe un «juego» con cuatro funciones:
--
-- juego.grupo()             -> lista de personajes del grupo
-- juego.poner(personaje, efecto)
-- juego.quitar(personaje, efecto)
-- juego.luego(fn)           -> ejecuta fn un instante después
--
-- El juego aplica las órdenes de quitar al final del mismo instante: si se
-- quita un efecto y se pone a continuación, se queda sin ninguno. Por eso
-- nunca se pone en el mismo instante en que se ha quitado: se pone «luego».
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

    -- El último turno pedido para cada personaje. Una orden de poner que
    -- quedó esperando se anula si después llega otra para el mismo personaje.
    local turno = {}

    local function quitarTodo(personaje)
        for _, efecto in ipairs(Dado.EFECTOS) do
            juego.quitar(personaje, efecto)
        end
    end

    -- Se quita antes de poner, porque poner dos veces el mismo efecto lo
    -- duplica; y se pone un instante después, no a continuación.
    function dado.aplicar(personaje)
        local mio = (turno[personaje] or 0) + 1
        turno[personaje] = mio
        quitarTodo(personaje)
        if not dado.activo then
            return
        end
        juego.luego(function()
            if turno[personaje] ~= mio or not dado.activo then
                return
            end
            for _, efecto in ipairs(Dado.EFECTOS) do
                juego.poner(personaje, efecto)
            end
        end)
    end

    function dado.retirar(personaje)
        turno[personaje] = (turno[personaje] or 0) + 1
        quitarTodo(personaje)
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
