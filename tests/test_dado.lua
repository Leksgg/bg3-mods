-- Pruebas del dado trucado, sin el juego: luajit tests/test_dado.lua
-- (desde la raíz del repositorio).

local Dado = dofile("Mods/BG3DadoTrucado/ScriptExtender/Lua/Shared/Dado.lua")

local fallos, pasadas = 0, 0

local function prueba(nombre, fn)
    local ok, err = pcall(fn)
    if ok then
        pasadas = pasadas + 1
    else
        fallos = fallos + 1
        print("FALLA: " .. nombre .. "\n  " .. tostring(err))
    end
end

local function igual(obtenido, esperado, que)
    if obtenido ~= esperado then
        error(string.format("%s: se esperaba «%s» y salió «%s»", que or "valor", tostring(esperado), tostring(obtenido)), 2)
    end
end

-- Un juego de mentira que cuenta cuántas veces tiene cada personaje cada efecto,
-- y que duplica al poner dos veces, como el de verdad.
local function juegoFalso(grupo)
    local j = { tiene = {}, miembros = grupo }
    j.grupo = function() return j.miembros end
    j.poner = function(p, e)
        j.tiene[p] = j.tiene[p] or {}
        j.tiene[p][e] = (j.tiene[p][e] or 0) + 1
    end
    j.quitar = function(p, e)
        if j.tiene[p] then j.tiene[p][e] = nil end
    end
    j.total = function(p)
        local n = 0
        for _, veces in pairs(j.tiene[p] or {}) do n = n + veces end
        return n
    end
    return j
end

local N = #Dado.EFECTOS

prueba("los efectos cubren habilidad, característica, salvación, ataque y crítico", function()
    igual(N, 5)
    local todo = table.concat(Dado.EFECTOS, ";")
    for _, trozo in ipairs({ "SkillCheck,20", "RawAbility,20", "SavingThrow,20", "Attack,20", "CriticalHit(AttackRoll,Success,Always)" }) do
        if not string.find(todo, trozo, 1, true) then error("falta " .. trozo) end
    end
end)

prueba("nace activo y repasar pone los efectos a todo el grupo", function()
    local j = juegoFalso({ "a", "b", "c" })
    local d = Dado.nuevo(j)
    igual(d.activo, true)
    igual(d.repasar(), 3, "personajes repasados")
    igual(j.total("a"), N); igual(j.total("b"), N); igual(j.total("c"), N)
end)

prueba("repasar varias veces no duplica", function()
    local j = juegoFalso({ "a" })
    local d = Dado.nuevo(j)
    d.repasar(); d.repasar(); d.repasar()
    igual(j.total("a"), N)
    for _, e in ipairs(Dado.EFECTOS) do igual(j.tiene["a"][e], 1, e) end
end)

prueba("desactivar quita los efectos a todos y activar los devuelve", function()
    local j = juegoFalso({ "a", "b" })
    local d = Dado.nuevo(j)
    d.repasar()
    igual(d.activar(false), 2)
    igual(d.activo, false)
    igual(j.total("a"), 0); igual(j.total("b"), 0)
    d.activar(true)
    igual(j.total("a"), N); igual(j.total("b"), N)
    d.activar(nil)
    igual(d.activo, false, "nil cuenta como desactivar")
    igual(j.total("a"), 0)
end)

prueba("quien entra lo recibe solo si está activo", function()
    local j = juegoFalso({})
    local d = Dado.nuevo(j)
    d.entra("nuevo")
    igual(j.total("nuevo"), N)
    d.activo = false
    d.entra("otro")
    igual(j.total("otro"), 0)
    d.entra("nuevo")
    igual(j.total("nuevo"), 0, "entrar con el dado apagado también limpia")
end)

prueba("quien sale se queda sin ellos, esté activo o no", function()
    local j = juegoFalso({ "a" })
    local d = Dado.nuevo(j)
    d.repasar()
    d.sale("a")
    igual(j.total("a"), 0)
    d.sale("nunca-estuvo")
    igual(j.total("nunca-estuvo"), 0)
end)

prueba("no toca efectos que no son suyos", function()
    local j = juegoFalso({ "a" })
    j.poner("a", "MinimumRollResult(SkillCheck,10)")
    local d = Dado.nuevo(j)
    d.repasar()
    d.activar(false)
    igual(j.tiene["a"]["MinimumRollResult(SkillCheck,10)"], 1)
    igual(j.total("a"), 1)
end)

prueba("un grupo vacío o nulo no falla", function()
    local j = juegoFalso({})
    igual(Dado.nuevo(j).repasar(), 0)
    j.miembros = nil
    igual(Dado.nuevo(j).repasar(), 0)
end)

print(string.format("%d pruebas pasadas, %d fallidas", pasadas, fallos))
if fallos > 0 then
    os.exit(1)
end
