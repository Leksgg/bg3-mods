-- Qué hace un objeto al equiparlo: daño, clase de armadura, pasivas y conjuros.
--
-- Lógica pura, sin llamadas al juego. Recibe el «detalle» en bruto del objeto
-- (lo lee Fuente.detalle) y una función `buscar(nombre)` que devuelve el texto
-- ya traducido de una pasiva o un conjuro: { nombre, descripcion, params }.
-- Devuelve una lista de líneas para la ficha.
--
-- Lo que no se sabe traducir se muestra tal cual lo guarda el juego, marcado
-- como «Efecto:», en lugar de callarlo o inventarlo.

local Efectos = {}

-- Cómo se dice cada tipo detrás de «daño»: «daño cortante», «daño de fuego».
local DANO = {
    Slashing = "cortante", Piercing = "perforante", Bludgeoning = "contundente",
    Necrotic = "necrótico", Radiant = "radiante", Psychic = "psíquico",
    Fire = "de fuego", Cold = "de frío", Lightning = "de relámpago", Thunder = "de trueno",
    Acid = "de ácido", Poison = "de veneno", Force = "de fuerza",
}

local CARACTERISTICA = {
    Strength = "Fuerza", Dexterity = "Destreza", Constitution = "Constitución",
    Intelligence = "Inteligencia", Wisdom = "Sabiduría", Charisma = "Carisma",
}

local HABILIDAD = {
    Acrobatics = "Acrobacias", AnimalHandling = "Trato con animales", Arcana = "Arcanos",
    Athletics = "Atletismo", Deception = "Engaño", History = "Historia", Insight = "Perspicacia",
    Intimidation = "Intimidación", Investigation = "Investigación", Medicine = "Medicina",
    Nature = "Naturaleza", Perception = "Percepción", Performance = "Interpretación",
    Persuasion = "Persuasión", Religion = "Religión", SleightOfHand = "Juego de manos",
    Stealth = "Sigilo", Survival = "Supervivencia",
}

local PROPIEDAD = {
    Versatile = "versátil", Finesse = "sutil", Light = "ligera", Heavy = "pesada",
    Twohanded = "a dos manos", Reach = "alcance", Thrown = "arrojadiza",
    Ammunition = "munición", Loading = "recarga",
}

-- Propiedades y efectos internos que no dicen nada al jugador.
local PROPIEDAD_OCULTA = { Melee = true, Dippable = true, Magical = true, NotSheathable = true, Torch = true }
local BOOST_OCULTO = { WeaponProperty = true, HiddenDuringCinematic = true, Tagged = true, Tag = true, ItemReturnToOwner = true }

local function recortar(s)
    return (string.gsub(string.gsub(s or "", "^%s+", ""), "%s+$", ""))
end

-- Parte por un separador, pero solo fuera de paréntesis: "A(1,2);B" con ";" da {"A(1,2)", "B"}.
local function partir(cadena, separador)
    local partes, nivel, inicio = {}, 0, 1
    cadena = cadena or ""
    for i = 1, #cadena do
        local c = string.sub(cadena, i, i)
        if c == "(" then
            nivel = nivel + 1
        elseif c == ")" then
            nivel = nivel - 1
        elseif c == separador and nivel == 0 then
            partes[#partes + 1] = recortar(string.sub(cadena, inicio, i - 1))
            inicio = i + 1
        end
    end
    partes[#partes + 1] = recortar(string.sub(cadena, inicio))
    local limpias = {}
    for _, p in ipairs(partes) do
        if p ~= "" then
            limpias[#limpias + 1] = p
        end
    end
    return limpias
end
Efectos.partir = partir

-- "Nombre(a, b)" -> "Nombre", {"a", "b"}. Sin paréntesis -> nil.
local function llamada(texto)
    local nombre, dentro = string.match(texto, "^([%a_]+)%((.*)%)$")
    if nombre == nil then
        return nil
    end
    return nombre, partir(dentro, ",")
end

-- "1d8" -> "1~8", "2d6+1" -> "3~13", "5" -> "5". Lo que no es un dado se deja igual.
function Efectos.rango(dado)
    dado = recortar(dado)
    local n, caras, signo, extra = string.match(dado, "^(%d+)d(%d+)%s*([%+%-]?)%s*(%d*)$")
    if n == nil then
        return dado
    end
    local suma = tonumber(extra) or 0
    if signo == "-" then
        suma = -suma
    end
    return string.format("%d~%d", tonumber(n) + suma, tonumber(n) * tonumber(caras) + suma)
end

local function dano(dado, tipo)
    local nombre = DANO[recortar(tipo or "")]
    if nombre then
        return Efectos.rango(dado) .. " de daño " .. nombre
    end
    return Efectos.rango(dado) .. " de daño"
end

-- Un parámetro de descripción del juego, como lo muestra su ficha.
function Efectos.parametro(texto)
    texto = recortar(texto)
    local nombre, args = llamada(texto)
    if nombre == "DealDamage" and args[1] then
        return dano(args[1], args[2])
    elseif nombre == "RegainHitPoints" and args[1] then
        return Efectos.rango(args[1]) .. " puntos de golpe"
    elseif nombre == "GainTemporaryHitPoints" and args[1] then
        return Efectos.rango(args[1]) .. " puntos de golpe temporales"
    elseif nombre == "Distance" and args[1] then
        return args[1] .. " m"
    end
    return texto
end

-- Sustituye [1], [2]... de una descripción por sus parámetros.
function Efectos.rellenar(descripcion, params)
    if descripcion == nil then
        return nil
    end
    local lista = partir(params, ";")
    return (string.gsub(descripcion, "%[(%d+)%]", function(n)
        local p = lista[tonumber(n)]
        if p == nil then
            return "[" .. n .. "]"
        end
        return Efectos.parametro(p)
    end))
end

-- Quita las condiciones "IF(...):" del principio de un efecto.
local function sinCondicion(boost)
    while string.sub(boost, 1, 3) == "IF(" do
        local nivel, fin = 0, nil
        for i = 3, #boost do
            local c = string.sub(boost, i, i)
            if c == "(" then
                nivel = nivel + 1
            elseif c == ")" then
                nivel = nivel - 1
                if nivel == 0 then
                    fin = i
                    break
                end
            end
        end
        if fin == nil then
            return boost
        end
        boost = recortar(string.gsub(string.sub(boost, fin + 1), "^:", ""))
    end
    return boost
end

-- "2" -> "+2", "-1" -> "-1", "1d4" -> "+1d4".
local function conSigno(valor)
    valor = recortar(tostring(valor or ""))
    if string.sub(valor, 1, 1) == "-" or string.sub(valor, 1, 1) == "+" then
        return valor
    end
    return "+" .. valor
end

-- Un efecto del objeto en una línea legible. Devuelve:
--   nil, nombreDeConjuro   si desbloquea un conjuro
--   nil                    si es un efecto interno que no se muestra
--   texto                  en los demás casos
function Efectos.boost(texto)
    local condicionado = string.sub(texto, 1, 3) == "IF("
    local limpio = sinCondicion(recortar(texto))
    local nombre, a = llamada(limpio)
    if nombre == nil then
        return "Efecto: " .. limpio
    end
    if nombre == "UnlockSpell" then
        return nil, a[1]
    end
    if BOOST_OCULTO[nombre] then
        return nil
    end
    local linea
    if nombre == "WeaponEnchantment" then
        linea = "Arma +" .. tostring(a[1])
    elseif nombre == "AC" then
        linea = "Clase de armadura +" .. tostring(a[1])
    elseif nombre == "Ability" and CARACTERISTICA[a[1]] then
        linea = CARACTERISTICA[a[1]] .. " " .. conSigno(a[2])
    elseif nombre == "RollBonus" and a[1] == "SavingThrow" and CARACTERISTICA[a[3] or ""] then
        linea = "Tiradas de salvación de " .. CARACTERISTICA[a[3]] .. " " .. conSigno(a[2])
    elseif nombre == "RollBonus" and a[1] == "RawAbility" and CARACTERISTICA[a[3] or ""] then
        linea = "Pruebas de " .. CARACTERISTICA[a[3]] .. " " .. conSigno(a[2])
    elseif (nombre == "Advantage" or nombre == "Disadvantage") and a[1] == "SavingThrow" and CARACTERISTICA[a[2] or ""] then
        linea = (nombre == "Advantage" and "Ventaja" or "Desventaja") .. " en tiradas de salvación de " .. CARACTERISTICA[a[2]]
    elseif nombre == "AbilityOverrideMinimum" and CARACTERISTICA[a[1]] then
        linea = CARACTERISTICA[a[1]] .. " sube a " .. tostring(a[2]) .. " si era menor"
    elseif nombre == "Resistance" and DANO[a[1]] and a[2] == "Resistant" then
        linea = "Resistencia al daño " .. DANO[a[1]]
    elseif nombre == "Resistance" and DANO[a[1]] and a[2] == "Immune" then
        linea = "Inmunidad al daño " .. DANO[a[1]]
    elseif (nombre == "Advantage" or nombre == "Disadvantage") and a[1] == "Skill" and HABILIDAD[a[2]] then
        linea = (nombre == "Advantage" and "Ventaja" or "Desventaja") .. " en " .. HABILIDAD[a[2]]
    elseif nombre == "WeaponDamage" and a[1] and DANO[a[2] or ""] then
        linea = "Daño adicional: " .. Efectos.rango(a[1]) .. " " .. DANO[a[2]]
    elseif nombre == "CannotBeDisarmed" then
        linea = "No te pueden desarmar"
    elseif nombre == "Skill" and HABILIDAD[a[1]] then
        linea = HABILIDAD[a[1]] .. " +" .. tostring(a[2])
    else
        return "Efecto: " .. limpio
    end
    if condicionado then
        linea = linea .. " (con condiciones)"
    end
    return linea
end

local function linea_dano(d)
    if d.dano == nil or d.dano == "" then
        return nil
    end
    local texto = "Daño: " .. Efectos.rango(d.dano)
    local tipo = DANO[d.tipoDano or ""]
    if tipo then
        texto = texto .. " " .. tipo
    end
    if d.versatil and d.versatil ~= "" and d.versatil ~= "None" then
        texto = texto .. " (a dos manos: " .. Efectos.rango(d.versatil) .. ")"
    end
    return texto
end

local function linea_armadura(d)
    local ca = tonumber(d.claseArmadura) or 0
    if ca <= 0 then
        return nil
    end
    if d.esEscudo then
        return "Clase de armadura: +" .. ca
    end
    local texto = "Clase de armadura: " .. ca
    local car = CARACTERISTICA[d.caracteristicaCA or ""]
    if car then
        texto = texto .. " + " .. car
        local tope = tonumber(d.topeCaracteristica) or 0
        if tope > 0 then
            texto = texto .. " (máx. " .. tope .. ")"
        end
    end
    return texto
end

local function linea_propiedades(lista)
    local visibles = {}
    for _, p in ipairs(lista or {}) do
        p = tostring(p)
        if not PROPIEDAD_OCULTA[p] then
            visibles[#visibles + 1] = PROPIEDAD[p] or p
        end
    end
    if #visibles == 0 then
        return nil
    end
    return "Propiedades: " .. table.concat(visibles, ", ")
end

-- "Nombre: descripción" de una pasiva o un conjuro; nil si el juego no le da nombre.
local function texto_de(nombreStat, buscar, limpiar)
    local t = buscar(nombreStat)
    -- Un nombre que empieza por "%%%" es un texto de relleno del juego: la
    -- pasiva es interna y su ficha tampoco la enseña.
    if t == nil or t.nombre == nil or t.nombre == "" or string.sub(t.nombre, 1, 3) == "%%%" then
        return nil
    end
    local descripcion = Efectos.rellenar(t.descripcion, t.params)
    if limpiar then
        descripcion = limpiar(descripcion)
    end
    return t.nombre, descripcion
end

Efectos.CARACTERISTICAS = { "Fuerza", "Destreza", "Constitución", "Inteligencia", "Sabiduría", "Carisma" }

-- En qué posición nombra cada efecto la característica a la que afecta.
-- Lo que va dentro de una condición IF(...) no cuenta: «si tu Fuerza es menor
-- de 13» es un requisito, no un efecto sobre la Fuerza.
local DONDE = {
    Ability = { [""] = 1 },
    AbilityOverrideMinimum = { [""] = 1 },
    RollBonus = { SavingThrow = 3, RawAbility = 3 },
    Advantage = { SavingThrow = 2 },
    Disadvantage = { SavingThrow = 2 },
    ProficiencyBonus = { SavingThrow = 2 },
}

-- A qué características afecta un objeto, a partir de todos sus efectos (los
-- suyos y los de sus pasivas). Devuelve un conjunto: { ["Sabiduría"] = true }.
function Efectos.caracteristicas(textos)
    local conjunto = {}
    for _, texto in ipairs(textos or {}) do
        if type(texto) == "string" then
            for _, b in ipairs(partir(texto, ";")) do
                local nombre, a = llamada(sinCondicion(b))
                local posiciones = nombre and DONDE[nombre]
                if posiciones then
                    local posicion = posiciones[""] or posiciones[a[1] or ""]
                    local car = posicion and CARACTERISTICA[a[posicion] or ""]
                    if car then
                        conjunto[car] = true
                    end
                end
            end
        end
    end
    return conjunto
end

-- Las líneas de la ficha, en orden: números, efectos, pasivas y conjuros.
-- `limpiar` quita las marcas del juego de un texto (Catalogo.limpiarDescripcion).
function Efectos.lineas(detalle, buscar, limpiar)
    local lineas = {}
    local function anadir(texto)
        if texto ~= nil and texto ~= "" then
            lineas[#lineas + 1] = texto
        end
    end
    if detalle == nil then
        return lineas
    end

    anadir(linea_dano(detalle))
    anadir(linea_armadura(detalle))
    anadir(linea_propiedades(detalle.propiedades))

    local conjuros, vistos = {}, {}
    for _, grupo in ipairs(detalle.boosts or {}) do
        for _, b in ipairs(partir(grupo, ";")) do
            local texto, conjuro = Efectos.boost(b)
            if conjuro and not vistos[conjuro] then
                vistos[conjuro] = true
                conjuros[#conjuros + 1] = conjuro
            end
            anadir(texto)
        end
    end

    local pasivasVistas = {}
    for _, grupo in ipairs(detalle.pasivas or {}) do
        for _, pasiva in ipairs(partir(grupo, ";")) do
            if not pasivasVistas[pasiva] then
                pasivasVistas[pasiva] = true
                local nombre, descripcion = texto_de(pasiva, buscar, limpiar)
                if nombre then
                    anadir(descripcion and (nombre .. ": " .. descripcion) or nombre)
                end
            end
        end
    end

    for _, conjuro in ipairs(conjuros) do
        local nombre, descripcion = texto_de(conjuro, buscar, limpiar)
        if nombre then
            anadir("Conjuro: " .. nombre .. (descripcion and (". " .. descripcion) or ""))
        else
            anadir("Conjuro: " .. conjuro)
        end
    end

    return lineas
end

return Efectos
