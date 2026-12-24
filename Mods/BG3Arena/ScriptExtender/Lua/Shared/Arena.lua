-- Arena: invoca criaturas hostiles del juego junto a tu grupo, o en el punto
-- del cursor, para pelear cuando quieras, y las retira después.
--
-- Lógica pura, sin llamadas al juego: recibe una «fuente» (para armar el
-- catálogo de criaturas) y un «juego» (para invocar y limpiar), y así se
-- prueba fuera (tests/test_arena.lua).
--
-- fuente.criaturas()  -> lista de { plantilla, nombre, stat, nivel, jugador }
--
-- juego.grupo()                     -> lista de personajes del grupo
-- juego.anfitrion()                 -> el personaje del anfitrión, o nil
-- juego.esCriatura(plantilla)       -> si esa plantilla es de un personaje del juego
-- juego.posicion(personaje)         -> x, y, z; nil si no se puede leer
-- juego.suelo(x, y, z, personaje)   -> x, y, z de un sitio libre cercano; nil si no hay
-- juego.crear(plantilla, x, y, z)   -> el identificador de la criatura creada, o nil
-- juego.enemistar(criatura, personaje)
-- juego.existe(criatura)            -> si sigue en el juego
-- juego.muerto(criatura)
-- juego.borrar(criatura)
-- juego.registro()                  -> la lista de criaturas invocadas (se guarda con la partida)

local Arena = {}

-- Cuántas criaturas se pueden pedir de una vez.
Arena.MAX_POR_VEZ = 10

-- Cuántas criaturas de la arena puede haber vivas a la vez. Más allá, el
-- juego se resiente y la pelea deja de ser manejable.
Arena.MAX_EN_PIE = 30

-- A cuántos metros del personaje aparecen, si no se apunta con el cursor.
Arena.DISTANCIA = 6
Arena.DISTANCIA_MIN = 2
Arena.DISTANCIA_MAX = 18

-- Radio del corro en el que aparecen cuando son varias, en metros.
Arena.SEPARACION = 1.5

-- Hacia dónde se prueba a ponerlas, por orden, si el primer sitio no vale.
local DIRECCIONES = { { 1, 0 }, { -1, 0 }, { 0, 1 }, { 0, -1 } }

local ACENTOS = {
    { "á", "a" }, { "é", "e" }, { "í", "i" }, { "ó", "o" }, { "ú", "u" }, { "ü", "u" }, { "ñ", "n" },
    { "Á", "a" }, { "É", "e" }, { "Í", "i" }, { "Ó", "o" }, { "Ú", "u" }, { "Ü", "u" }, { "Ñ", "n" },
}

-- Minúsculas y sin tildes, para que «araña» se encuentre también con «arana».
local function normalizar(texto)
    texto = texto or ""
    for _, par in ipairs(ACENTOS) do
        texto = string.gsub(texto, par[1], par[2])
    end
    return string.lower(texto)
end
Arena.normalizar = normalizar

local function numero(n)
    -- Descarta nil, NaN (distinto de sí mismo) e infinitos.
    return type(n) == "number" and n == n and n ~= math.huge and n ~= -math.huge
end

-- Tres coordenadas válidas a partir de un vector del juego; nil si no lo es.
-- El origen exacto (0, 0, 0) es lo que deja el juego cuando no apunta a nada.
local function coordenadas(vector)
    local ok, x, y, z = pcall(function()
        return vector[1], vector[2], vector[3]
    end)
    if not ok or not (numero(x) and numero(y) and numero(z)) then
        return nil
    end
    if x == 0 and y == 0 and z == 0 then
        return nil
    end
    return { x, y, z }
end
Arena.coordenadas = coordenadas

-- El punto del mundo bajo el cursor, a partir de lo que da el juego
-- (`Ext.ClientUI.GetPickingHelper(1).Inner`). Primero el punto que toca el
-- cursor; si no vale, el del terreno.
function Arena.punto(cursor)
    if cursor == nil then
        return nil
    end
    for _, campo in ipairs({ "Position", "WorldPosition" }) do
        local ok, vector = pcall(function()
            return cursor[campo]
        end)
        local punto = ok and coordenadas(vector) or nil
        if punto ~= nil then
            return punto
        end
    end
    return nil
end

-- Cuántas criaturas se piden: un entero de 1 a MAX_POR_VEZ. Lo que no es un
-- número cuenta como una; lo que se sale, se acota.
function Arena.cantidadValida(valor)
    local n = tonumber(valor)
    if n == nil or n ~= n then
        return 1
    end
    n = math.floor(n)
    if n < 1 then
        return 1
    end
    if n > Arena.MAX_POR_VEZ then
        return Arena.MAX_POR_VEZ
    end
    return n
end

-- La distancia de aparición: un entero entre el mínimo y el máximo. nil si no vale.
function Arena.distanciaValida(valor)
    local n = tonumber(valor)
    if n == nil or n ~= n or n ~= math.floor(n) or n < Arena.DISTANCIA_MIN or n > Arena.DISTANCIA_MAX then
        return nil
    end
    return n
end

-- El catálogo: las criaturas que se pueden invocar, ordenadas por nombre y
-- nivel. Quedan fuera las que no tienen nombre en el juego y los personajes
-- jugables. Dos plantillas con el mismo nombre, las mismas stats y el mismo
-- nivel son la misma criatura con otro aspecto: se deja una sola.
function Arena.catalogo(fuente)
    local criaturas = {}
    for _, c in ipairs(fuente.criaturas() or {}) do
        if type(c) == "table" and type(c.plantilla) == "string" and c.plantilla ~= "" then
            criaturas[#criaturas + 1] = c
        end
    end
    -- Orden fijo: de dos iguales se queda siempre la misma.
    table.sort(criaturas, function(a, b)
        return a.plantilla < b.plantilla
    end)

    local lista, vistas = {}, {}
    for _, c in ipairs(criaturas) do
        local nombre = c.nombre
        if type(nombre) == "string" and nombre ~= "" and not c.jugador then
            local stat = type(c.stat) == "string" and c.stat or ""
            local nivel = numero(c.nivel) and c.nivel > 0 and math.floor(c.nivel) or nil
            local clave = nombre .. "\n" .. stat .. "\n" .. tostring(nivel)
            if not vistas[clave] then
                vistas[clave] = true
                lista[#lista + 1] = {
                    plantilla = c.plantilla,
                    nombre = nombre,
                    stat = stat,
                    nivel = nivel,
                    orden = normalizar(nombre),
                    busqueda = normalizar(nombre .. " " .. stat),
                }
            end
        end
    end
    table.sort(lista, function(a, b)
        if a.orden ~= b.orden then
            return a.orden < b.orden
        end
        if (a.nivel or 0) ~= (b.nivel or 0) then
            return (a.nivel or 0) < (b.nivel or 0)
        end
        return a.plantilla < b.plantilla
    end)
    return lista
end

-- Busca en el catálogo por nombre o por ID interno, sin importar tildes ni
-- mayúsculas; todas las palabras tienen que estar. Devuelve una página
-- (`limite` filas saltando `saltar`) y el total de coincidencias.
function Arena.buscar(entradas, texto, limite, saltar)
    local buscadas = {}
    for palabra in string.gmatch(normalizar(texto), "%S+") do
        buscadas[#buscadas + 1] = palabra
    end
    local resultado, total = {}, 0
    saltar = saltar or 0
    for _, entrada in ipairs(entradas) do
        local coincide = true
        for _, palabra in ipairs(buscadas) do
            if not string.find(entrada.busqueda, palabra, 1, true) then
                coincide = false
                break
            end
        end
        if coincide then
            total = total + 1
            if total > saltar and (limite == nil or #resultado < limite) then
                resultado[#resultado + 1] = entrada
            end
        end
    end
    return resultado, total
end

-- Cuántas páginas hacen falta para `total` filas; al menos una.
function Arena.paginas(total, porPagina)
    if total <= 0 then
        return 1
    end
    return math.floor((total - 1) / porPagina) + 1
end

-- El nivel como se enseña en la lista.
function Arena.textoNivel(nivel)
    if nivel == nil then
        return "-"
    end
    return tostring(nivel)
end

-- El texto del aviso para cada respuesta del servidor. `nombre` es el de la
-- criatura pedida, que solo conoce el cliente.
function Arena.mensaje(respuesta, nombre)
    if respuesta == nil then
        return "No hubo respuesta del juego."
    end
    if respuesta.ok and respuesta.accion == "limpiar" then
        if (respuesta.retiradas or 0) == 0 then
            return "No había nada que limpiar."
        end
        return string.format("Arena limpia: %d criatura(s) retirada(s).", respuesta.retiradas)
    end
    if respuesta.ok then
        nombre = (nombre ~= nil and nombre ~= "") and nombre or "criatura"
        if respuesta.creadas < respuesta.pedidas then
            return string.format("Invocadas %d de %d: %s. El juego no pudo crear las demás.", respuesta.creadas, respuesta.pedidas, nombre)
        end
        return string.format("Invocadas: %d x %s. Son hostiles.", respuesta.creadas, nombre)
    end
    local motivos = {
        criatura = "Esa criatura no existe en el juego.",
        personaje = "No encuentro a tu personaje en el grupo.",
        punto = "Apunta con el cursor a un punto del suelo.",
        suelo = "No hay sitio cerca donde ponerlas. Prueba en otro lugar.",
        crear = "El juego no pudo crear esa criatura. Prueba con otra.",
        elegir = "Elige antes una criatura en la ventana de la arena.",
        accion = "El juego no entendió la orden.",
    }
    if respuesta.motivo == "tope" then
        return string.format("Ya hay %d criaturas de la arena en pie y el tope es %d. Acaba con ellas o limpia la arena.",
            respuesta.enPie or 0, Arena.MAX_EN_PIE)
    end
    return motivos[respuesta.motivo] or "No se pudo invocar."
end

function Arena.nuevo(juego)
    local a = { distancia = Arena.DISTANCIA }

    local function enGrupo(personaje)
        for _, miembro in ipairs(juego.grupo()) do
            if miembro == personaje then
                return true
            end
        end
        return false
    end

    -- Junto a quién se invoca: el personaje que pide el cliente, si es del
    -- grupo. Si el cliente no supo decir cuál controla, el anfitrión. Un
    -- personaje ajeno al grupo no se acepta nunca.
    function a.lider(pedido)
        if pedido ~= nil then
            return enGrupo(pedido) and pedido or nil
        end
        local anfitrion = juego.anfitrion()
        if anfitrion ~= nil and enGrupo(anfitrion) then
            return anfitrion
        end
        return nil
    end

    -- Cuántas criaturas de la arena siguen vivas. De paso olvida las que ya
    -- no existen en el juego (se retiraron o la partida no las guardó).
    function a.enPie()
        local registro = juego.registro()
        local quedan, vivas = {}, 0
        for _, criatura in ipairs(registro) do
            if juego.existe(criatura) then
                quedan[#quedan + 1] = criatura
                if not juego.muerto(criatura) then
                    vivas = vivas + 1
                end
            end
        end
        for i = #registro, 1, -1 do
            registro[i] = nil
        end
        for i, criatura in ipairs(quedan) do
            registro[i] = criatura
        end
        return vivas
    end

    -- Dónde aparecen: en el punto pedido, o a `distancia` metros del líder,
    -- probando en cuatro direcciones hasta dar con un sitio libre.
    local function centro(lider, punto)
        if punto ~= nil then
            local pedido = coordenadas(punto)
            if pedido == nil then
                return nil, "punto"
            end
            local x, y, z = juego.suelo(pedido[1], pedido[2], pedido[3], lider)
            if not (numero(x) and numero(y) and numero(z)) then
                return nil, "suelo"
            end
            return { x, y, z }
        end
        local px, py, pz = juego.posicion(lider)
        if not (numero(px) and numero(py) and numero(pz)) then
            return nil, "personaje"
        end
        for _, direccion in ipairs(DIRECCIONES) do
            local x, y, z = juego.suelo(px + direccion[1] * a.distancia, py, pz + direccion[2] * a.distancia, lider)
            if numero(x) and numero(y) and numero(z) then
                return { x, y, z }
            end
        end
        return nil, "suelo"
    end

    -- Invoca `cantidad` criaturas de esa plantilla, hostiles a todo el grupo.
    -- pedido: { plantilla, cantidad, lider, punto }. Sin punto, junto al líder.
    function a.invocar(pedido)
        pedido = type(pedido) == "table" and pedido or {}
        local plantilla = pedido.plantilla
        if type(plantilla) ~= "string" or not juego.esCriatura(plantilla) then
            return { ok = false, accion = "invocar", motivo = "criatura" }
        end
        local lider = a.lider(pedido.lider)
        if lider == nil then
            return { ok = false, accion = "invocar", motivo = "personaje" }
        end
        local cantidad = Arena.cantidadValida(pedido.cantidad)
        local enPie = a.enPie()
        if enPie + cantidad > Arena.MAX_EN_PIE then
            return { ok = false, accion = "invocar", motivo = "tope", enPie = enPie }
        end
        local medio, motivo = centro(lider, pedido.punto)
        if medio == nil then
            return { ok = false, accion = "invocar", motivo = motivo }
        end

        local registro = juego.registro()
        local creadas = 0
        for i = 1, cantidad do
            local x, y, z = medio[1], medio[2], medio[3]
            if cantidad > 1 then
                -- En corro alrededor del centro, para que no aparezcan unas encima de otras.
                local angulo = 2 * math.pi * (i - 1) / cantidad
                local sx, sy, sz = juego.suelo(medio[1] + math.cos(angulo) * Arena.SEPARACION, medio[2],
                    medio[3] + math.sin(angulo) * Arena.SEPARACION, lider)
                if numero(sx) and numero(sy) and numero(sz) then
                    x, y, z = sx, sy, sz
                end
            end
            local criatura = juego.crear(plantilla, x, y, z)
            if criatura ~= nil then
                registro[#registro + 1] = criatura
                for _, miembro in ipairs(juego.grupo()) do
                    juego.enemistar(criatura, miembro)
                end
                creadas = creadas + 1
            end
        end
        if creadas == 0 then
            return { ok = false, accion = "invocar", motivo = "crear" }
        end
        return { ok = true, accion = "invocar", creadas = creadas, pedidas = cantidad, enPie = enPie + creadas }
    end

    -- Retira del juego todas las criaturas de la arena, vivas o muertas.
    function a.limpiar()
        local registro = juego.registro()
        local retiradas = 0
        for i = #registro, 1, -1 do
            local criatura = registro[i]
            if juego.existe(criatura) then
                juego.borrar(criatura)
                retiradas = retiradas + 1
            end
            registro[i] = nil
        end
        return { ok = true, accion = "limpiar", retiradas = retiradas }
    end

    -- Atiende un pedido del cliente: { accion = "invocar" | "limpiar", ... }.
    function a.atender(pedido)
        if type(pedido) == "table" and pedido.accion == "invocar" then
            return a.invocar(pedido)
        end
        if type(pedido) == "table" and pedido.accion == "limpiar" then
            return a.limpiar()
        end
        return { ok = false, motivo = "accion" }
    end

    return a
end

return Arena
