-- Botín sorpresa: cada personaje que mata tu grupo puede soltar un arma, una
-- armadura o una pieza de equipo al azar. Cuanto más raro el objeto, menos
-- probable. Los jefes sueltan siempre, y de rareza «Rara» hacia arriba.
--
-- Lógica pura, sin llamadas al juego: recibe una «fuente» (para armar la
-- reserva de objetos) y un «juego» (para decidir y entregar), y así se prueba
-- fuera (tests/test_botin.lua).
--
-- fuente.objetos()           -> lista de { plantilla, stat, tipo }
-- fuente.stat(nombre)        -> { Slot = ..., Rarity = ... } o nil
-- fuente.nombre(plantilla)   -> nombre en el idioma del juego, o nil
-- fuente.historia(plantilla) -> si es un objeto de historia
--
-- juego.grupo()                  -> lista de personajes del grupo
-- juego.esPersonaje(quien)       -> si es un personaje (y no un objeto)
-- juego.esInvocacion(quien)      -> si es una invocación
-- juego.dueno(quien)             -> quien lo invocó, o nil
-- juego.jefe(quien)              -> si el juego lo marca como jefe
-- juego.azar()                   -> un número en [0, 1)
-- juego.reserva()                -> la reserva de objetos (Botin.reserva)
-- juego.dar(personaje, plantilla) -> mete el objeto en su inventario

local Botin = {}

-- Probabilidad, en tanto por ciento, de que un enemigo normal suelte algo.
Botin.PROBABILIDAD = 25

-- De menos a más rara.
Botin.ORDEN = { "Common", "Uncommon", "Rare", "VeryRare", "Legendary" }

-- Cuánto pesa cada rareza al elegir qué cae: de cada 100 objetos, unos 40
-- comunes y unos 3 legendarios.
Botin.PESOS = { Common = 40, Uncommon = 30, Rare = 18, VeryRare = 9, Legendary = 3 }

-- Un jefe no suelta nada por debajo de esta rareza (valor de partida).
Botin.DESDE_JEFE = "Rare"

Botin.NOMBRE_RAREZA = {
    Common = "Común",
    Uncommon = "Poco común",
    Rare = "Rara",
    VeryRare = "Muy rara",
    Legendary = "Legendaria",
}

-- Ropa de campamento y ropa interior: no es equipo de combate.
local RANURAS_FUERA = {
    Underwear = true,
    VanityBody = true,
    VanityBoots = true,
}

-- Una probabilidad escrita por el usuario: un número de 0 a 100. nil si no vale.
function Botin.probabilidadValida(valor)
    local n = tonumber(valor)
    if n == nil or n ~= n or n < 0 or n > 100 then
        return nil
    end
    return n
end

-- El peso de una rareza: un entero de 0 a 100. Con 0, esa rareza no cae.
-- nil si no vale.
function Botin.pesoValido(valor)
    local n = tonumber(valor)
    if n == nil or n ~= n or n < 0 or n > 100 or n ~= math.floor(n) then
        return nil
    end
    return n
end

-- Una rareza de las cinco. nil si no vale.
function Botin.rarezaValida(valor)
    for _, rareza in ipairs(Botin.ORDEN) do
        if rareza == valor then
            return rareza
        end
    end
    return nil
end

-- Los ajustes del mod a partir de lo guardado con la partida. Lo que falta
-- o no vale se sustituye por el valor de partida.
function Botin.ajustes(guardado)
    guardado = type(guardado) == "table" and guardado or {}
    local pesos = {}
    local guardados = type(guardado.pesos) == "table" and guardado.pesos or {}
    for _, rareza in ipairs(Botin.ORDEN) do
        pesos[rareza] = Botin.pesoValido(guardados[rareza]) or Botin.PESOS[rareza]
    end
    return {
        activo = guardado.activo ~= false,
        probabilidad = Botin.probabilidadValida(guardado.probabilidad) or Botin.PROBABILIDAD,
        pesos = pesos,
        desdeJefe = Botin.rarezaValida(guardado.desdeJefe) or Botin.DESDE_JEFE,
    }
end

-- Cambia un ajuste en lo guardado. Las claves: «activo», «probabilidad»,
-- «desdeJefe» y «peso_» más la rareza («peso_Rare»). Devuelve si se cambió;
-- un valor que no vale no cambia nada.
function Botin.poner(guardado, clave, valor)
    if type(guardado) ~= "table" or type(clave) ~= "string" then
        return false
    end
    if clave == "activo" then
        if type(valor) ~= "boolean" then
            return false
        end
        guardado.activo = valor
        return true
    end
    if clave == "probabilidad" then
        local probabilidad = Botin.probabilidadValida(valor)
        if probabilidad == nil then
            return false
        end
        guardado.probabilidad = probabilidad
        return true
    end
    if clave == "desdeJefe" then
        local rareza = Botin.rarezaValida(valor)
        if rareza == nil then
            return false
        end
        guardado.desdeJefe = rareza
        return true
    end
    local rareza = Botin.rarezaValida(string.match(clave, "^peso_(.+)$"))
    local peso = Botin.pesoValido(valor)
    if rareza == nil or peso == nil then
        return false
    end
    -- Se guardan los cinco, para que un cambio posterior de los valores de
    -- partida no mueva los que el usuario no tocó.
    local pesos = Botin.ajustes(guardado).pesos
    pesos[rareza] = peso
    guardado.pesos = pesos
    return true
end

-- Los ajustes como los recibe el menú: una tabla plana, con las mismas
-- claves que entiende Botin.poner.
function Botin.estado(ajustes)
    local estado = {
        activo = ajustes.activo,
        probabilidad = ajustes.probabilidad,
        desdeJefe = ajustes.desdeJefe,
    }
    for _, rareza in ipairs(Botin.ORDEN) do
        estado["peso_" .. rareza] = ajustes.pesos[rareza]
    end
    return estado
end

-- La probabilidad como se enseña: sin decimales si no los tiene («25», «12.5»).
function Botin.textoProbabilidad(valor)
    local n = Botin.probabilidadValida(valor) or Botin.PROBABILIDAD
    if n == math.floor(n) then
        return string.format("%d", n)
    end
    return string.format("%.1f", n)
end

-- La reserva: las plantillas que pueden caer, agrupadas por rareza.
-- Quedan fuera las bases internas (stats que empiezan por «_»), la ropa de
-- campamento, los objetos de historia y lo que no tiene nombre en el juego.
function Botin.reserva(fuente)
    local objetos = {}
    for _, o in ipairs(fuente.objetos() or {}) do
        objetos[#objetos + 1] = o
    end
    -- Orden fijo: la misma tirada da siempre el mismo objeto.
    table.sort(objetos, function(a, b)
        if a.plantilla ~= b.plantilla then
            return a.plantilla < b.plantilla
        end
        return a.stat < b.stat
    end)

    local reserva = { total = 0 }
    for _, rareza in ipairs(Botin.ORDEN) do
        reserva[rareza] = {}
    end
    local vistas = {}
    local stats = {}
    for _, o in ipairs(objetos) do
        if o.plantilla ~= "" and string.sub(o.stat, 1, 1) ~= "_" and not vistas[o.plantilla] then
            vistas[o.plantilla] = true
            if stats[o.stat] == nil then
                stats[o.stat] = fuente.stat(o.stat) or false
            end
            local stat = stats[o.stat]
            local entra = stat
                and (o.tipo == "Weapon" or not RANURAS_FUERA[stat.Slot or ""])
                and not fuente.historia(o.plantilla)
            local nombre = entra and fuente.nombre(o.plantilla)
            if nombre and nombre ~= "" then
                -- Una rareza que no se conoce cuenta como común.
                local rareza = Botin.PESOS[stat.Rarity] and stat.Rarity or "Common"
                local lista = reserva[rareza]
                lista[#lista + 1] = o.plantilla
                reserva.total = reserva.total + 1
            end
        end
    end
    return reserva
end

-- Elige qué cae: primero la rareza, por pesos y solo entre las que tienen
-- algún objeto y un peso mayor que cero; después un objeto cualquiera de esa
-- rareza. `desde` deja fuera las rarezas por debajo de esa. `pesos` son los
-- del usuario; sin ellos, los de partida. nil si no hay nada que dar.
function Botin.elegir(reserva, azar, desde, pesos)
    if reserva == nil then
        return nil
    end
    pesos = pesos or Botin.PESOS
    local candidatas, pesoTotal = {}, 0
    local dentro = desde == nil
    for _, rareza in ipairs(Botin.ORDEN) do
        if rareza == desde then
            dentro = true
        end
        local lista = reserva[rareza]
        local peso = Botin.pesoValido(pesos[rareza]) or 0
        if dentro and lista ~= nil and #lista > 0 and peso > 0 then
            candidatas[#candidatas + 1] = rareza
            pesoTotal = pesoTotal + peso
        end
    end
    if #candidatas == 0 then
        return nil
    end
    local tirada = azar() * pesoTotal
    local elegida = candidatas[#candidatas]
    local acumulado = 0
    for _, rareza in ipairs(candidatas) do
        acumulado = acumulado + pesos[rareza]
        if tirada < acumulado then
            elegida = rareza
            break
        end
    end
    local lista = reserva[elegida]
    local indice = math.floor(azar() * #lista) + 1
    if indice > #lista then
        indice = #lista
    end
    return { plantilla = lista[indice], rareza = elegida }
end

-- El aviso de un botín que acaba de caer.
function Botin.mensajeBotin(nombre, rareza, jefe)
    if nombre == nil or nombre == "" then
        nombre = "un objeto"
    end
    local texto = (jefe and "Botín de jefe: " or "Botín sorpresa: ") .. nombre
    local visible = Botin.NOMBRE_RAREZA[rareza]
    if visible ~= nil then
        texto = texto .. " (" .. visible .. ")"
    end
    return texto
end

-- El aviso del interruptor.
function Botin.mensajeEstado(respuesta)
    if respuesta == nil then
        return "No hubo respuesta del juego."
    end
    if respuesta.activo then
        return string.format(
            "ACTIVO: cada enemigo que mate tu grupo tiene un %s %% de soltar un objeto.\nCtrl + Shift + letra b para apagarlo.",
            Botin.textoProbabilidad(respuesta.probabilidad))
    end
    return "DESACTIVADO: los enemigos no sueltan botín sorpresa.\nCtrl + Shift + letra b para encenderlo."
end

function Botin.nuevo(juego)
    local b = { activo = true, probabilidad = Botin.PROBABILIDAD, desdeJefe = Botin.DESDE_JEFE, pesos = {} }
    for _, rareza in ipairs(Botin.ORDEN) do
        b.pesos[rareza] = Botin.PESOS[rareza]
    end

    -- Deja el mod como digan los ajustes (Botin.ajustes).
    function b.configurar(ajustes)
        b.activo = ajustes.activo
        b.probabilidad = ajustes.probabilidad
        b.desdeJefe = ajustes.desdeJefe
        b.pesos = ajustes.pesos
    end

    -- A quién ya se le tiró el dado: una muerte, una tirada.
    local vistos = {}

    local function enGrupo(quien)
        if quien == nil then
            return false
        end
        for _, miembro in ipairs(juego.grupo()) do
            if miembro == quien then
                return true
            end
        end
        return false
    end

    -- Quién del grupo se lleva el botín: quien atacó, o quien mandaba el
    -- ataque (el dueño de una invocación, por ejemplo). nil si no fue el grupo.
    function b.asesino(duenoAtaque, atacante)
        for _, quien in ipairs({ atacante or false, duenoAtaque or false }) do
            if quien and enGrupo(quien) then
                return quien
            end
        end
        for _, quien in ipairs({ atacante or false, duenoAtaque or false }) do
            local dueno = quien and juego.dueno(quien) or nil
            if enGrupo(dueno) then
                return dueno
            end
        end
        return nil
    end

    local function entregar(personaje, desde, jefe)
        local elegido = Botin.elegir(juego.reserva(), juego.azar, desde, b.pesos)
        if elegido == nil then
            return { dado = false, motivo = "vacio" }
        end
        juego.dar(personaje, elegido.plantilla)
        return { dado = true, a = personaje, plantilla = elegido.plantilla, rareza = elegido.rareza, jefe = jefe or false }
    end

    -- Alguien ha muerto. Devuelve si cayó algo y, si no, por qué.
    function b.muerte(victima, duenoAtaque, atacante)
        if not b.activo then
            return { dado = false, motivo = "apagado" }
        end
        if victima == nil or vistos[victima] then
            return { dado = false, motivo = "repetido" }
        end
        if not juego.esPersonaje(victima) then
            return { dado = false, motivo = "objeto" }
        end
        if enGrupo(victima) then
            return { dado = false, motivo = "grupo" }
        end
        if juego.esInvocacion(victima) then
            return { dado = false, motivo = "invocacion" }
        end
        local asesino = b.asesino(duenoAtaque, atacante)
        if asesino == nil then
            return { dado = false, motivo = "ajeno" }
        end
        vistos[victima] = true
        local jefe = juego.jefe(victima) and true or false
        if not jefe and juego.azar() * 100 >= b.probabilidad then
            return { dado = false, motivo = "suerte" }
        end
        return entregar(asesino, jefe and b.desdeJefe or nil, jefe)
    end

    -- Da un botín sin tirar el dado, para probar el mod desde la consola.
    function b.prueba(personaje)
        if personaje == nil then
            return { dado = false, motivo = "ajeno" }
        end
        return entregar(personaje, nil, false)
    end

    return b
end

return Botin
