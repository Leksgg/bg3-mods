-- Catálogo de objetos que se pueden pedir: armas, armaduras y equipo.
--
-- Lógica pura, sin llamadas al juego: recibe una «fuente» con tres funciones
-- y devuelve las entradas ya clasificadas. Así se prueba fuera del juego
-- (tests/test_catalogo.lua) y en el juego se le pasa la fuente real
-- (Shared/Fuente.lua).
--
-- fuente.objetos()           -> lista de { plantilla = id, stat = nombre, tipo = "Weapon" o "Armor" }
-- fuente.stat(nombre)        -> { Slot = ..., ArmorType = ..., Rarity = ... } o nil
-- fuente.nombre(templateId)  -> nombre visible del objeto en el idioma del juego, o nil
--
-- Opcionales, para las variantes (stats que usan la plantilla de otras stats):
-- fuente.variantes()         -> lista de { plantilla, stat, tipo, base = stats de la plantilla, tipoBase }
-- fuente.firma(stat, tipo)   -> texto con todo lo que la ficha enseña de esas stats, o nil

local Catalogo = {}

-- El filtro «Tipo». Cada pieza va con las de su ranura: los del cuello son
-- amuletos, los de los dedos anillos, y así.
Catalogo.CATEGORIAS = {
    "Todo",
    "Armas cuerpo a cuerpo", "Armas a distancia",
    "Armaduras", "Ropa y atuendos", "Escudos",
    "Cascos", "Capas", "Guantes", "Botas",
    "Amuletos", "Anillos", "Instrumentos",
    "Otros",
}

Catalogo.RAREZAS = { "Todas", "Común", "Poco común", "Rara", "Muy rara", "Legendaria" }

local RAREZA_VISIBLE = {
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

-- A qué tipo del filtro pertenece cada ranura de las stats «Armor».
local POR_RANURA = {
    Helmet = "Cascos",
    Cloak = "Capas",
    Gloves = "Guantes",
    Boots = "Botas",
    Amulet = "Amuletos",
    Ring = "Anillos",
    MusicalInstrument = "Instrumentos",
}

-- En el torso, lo que no tiene tipo de armadura es ropa: túnicas y trajes.
local SIN_ARMADURA = { None = true, Cloth = true }

-- El tipo del filtro de un objeto; nil si queda fuera del catálogo.
-- Una ranura que no se conoce va a «Otros», para que el objeto no desaparezca.
local function categoria(tipo, ranura, tipoArmadura)
    ranura = ranura or ""
    if tipo == "Weapon" then
        if string.find(ranura, "Ranged", 1, true) then
            return "Armas a distancia"
        end
        return "Armas cuerpo a cuerpo"
    end
    if RANURAS_FUERA[ranura] then
        return nil
    end
    if ranura == "Breast" then
        if tipoArmadura == nil or SIN_ARMADURA[tipoArmadura] then
            return "Ropa y atuendos"
        end
        return "Armaduras"
    end
    if string.find(ranura, "Offhand", 1, true) then
        return "Escudos"
    end
    return POR_RANURA[ranura] or "Otros"
end
Catalogo.categoria = categoria

local ACENTOS = {
    { "á", "a" }, { "é", "e" }, { "í", "i" }, { "ó", "o" }, { "ú", "u" }, { "ü", "u" }, { "ñ", "n" },
    { "Á", "a" }, { "É", "e" }, { "Í", "i" }, { "Ó", "o" }, { "Ú", "u" }, { "Ü", "u" }, { "Ñ", "n" },
}

-- Minúsculas y sin tildes, para que «espada» encuentre «Espada» y «baston» encuentre «Bastón».
local function normalizar(texto)
    texto = texto or ""
    for _, par in ipairs(ACENTOS) do
        texto = string.gsub(texto, par[1], par[2])
    end
    return string.lower(texto)
end
Catalogo.normalizar = normalizar

local function palabras(texto)
    local lista = {}
    for palabra in string.gmatch(normalizar(texto), "%S+") do
        lista[#lista + 1] = palabra
    end
    return lista
end

-- Construye la lista de entradas, ordenada por nombre.
--
-- Se parte de las plantillas de objeto y no de las stats, porque varios objetos
-- con nombre propio comparten las stats de uno básico (una daga con nombre usa
-- las de «Daga») y desde las stats solo se llegaría a uno.
--
-- Dos plantillas con el mismo nombre y las mismas stats son el mismo objeto con
-- otro aspecto: se deja una sola. Con el mismo nombre y stats distintas se dejan
-- las dos, y el ID de la ficha las distingue.
--
-- Después van las variantes: stats cuya plantilla trae otras stats (la versión
-- mejorada de un objeto, por ejemplo). No se pueden pedir por plantilla, así
-- que llevan `variante = true` y se entregan por sus stats. Solo entran las que
-- se distinguen de la versión que ya está: con la misma firma serían una fila
-- repetida.
function Catalogo.construir(fuente)
    local objetos = {}
    for _, o in ipairs(fuente.objetos() or {}) do
        objetos[#objetos + 1] = o
    end
    -- Orden fijo, para que de dos plantillas iguales quede siempre la misma.
    table.sort(objetos, function(a, b)
        if a.plantilla ~= b.plantilla then
            return a.plantilla < b.plantilla
        end
        return a.stat < b.stat
    end)

    local entradas = {}
    local plantillasVistas = {}
    local objetosVistos = {}
    local stats = {}
    for _, o in ipairs(objetos) do
        -- Las stats que empiezan por "_" son bases abstractas, no objetos reales.
        if o.plantilla ~= "" and string.sub(o.stat, 1, 1) ~= "_" and not plantillasVistas[o.plantilla] then
            if stats[o.stat] == nil then
                stats[o.stat] = fuente.stat(o.stat) or false
            end
            local stat = stats[o.stat]
            local cat = stat and categoria(o.tipo, stat.Slot, stat.ArmorType)
            local nombre = cat and fuente.nombre(o.plantilla)
            if nombre and nombre ~= "" then
                local clave = normalizar(nombre)
                local mismo = clave .. "\n" .. o.stat
                if not objetosVistos[mismo] then
                    objetosVistos[mismo] = true
                    plantillasVistas[o.plantilla] = true
                    entradas[#entradas + 1] = {
                        id = o.plantilla,
                        plantilla = o.plantilla,
                        stat = o.stat,
                        tipo = o.tipo,
                        esEscudo = o.tipo == "Armor" and string.find(stat.Slot or "", "Offhand", 1, true) ~= nil,
                        nombre = nombre,
                        categoria = cat,
                        rareza = RAREZA_VISIBLE[stat.Rarity] or "Común",
                        clave = clave,
                        -- Se busca por nombre y por ID interno (WPN_Longsword_1).
                        busqueda = clave .. " " .. string.lower(o.stat),
                    }
                end
            end
        end
    end

    local variantes = {}
    for _, v in ipairs((fuente.variantes and fuente.variantes()) or {}) do
        variantes[#variantes + 1] = v
    end
    -- Orden fijo, para que de dos variantes iguales quede siempre la misma.
    table.sort(variantes, function(a, b)
        if a.stat ~= b.stat then
            return a.stat < b.stat
        end
        return a.plantilla < b.plantilla
    end)
    local firmas = {}
    local function firma(nombreStat, tipo)
        if firmas[nombreStat] == nil then
            firmas[nombreStat] = fuente.firma(nombreStat, tipo) or false
        end
        return firmas[nombreStat]
    end
    local variantesVistas = {}
    for _, v in ipairs(variantes) do
        if v.plantilla ~= "" and string.sub(v.stat, 1, 1) ~= "_" then
            if stats[v.stat] == nil then
                stats[v.stat] = fuente.stat(v.stat) or false
            end
            local stat = stats[v.stat]
            local cat = stat and categoria(v.tipo, stat.Slot, stat.ArmorType)
            -- Sin firma no se sabe qué hace: se salta, como cualquier objeto ilegible.
            local suya = cat and firma(v.stat, v.tipo)
            -- Si la plantilla no es de arma ni de armadura, no hay versión con la que comparar.
            local igualQueLaBase = suya and v.tipoBase ~= nil and suya == firma(v.base, v.tipoBase)
            local nombre = suya and not igualQueLaBase and fuente.nombre(v.plantilla)
            if nombre and nombre ~= "" then
                local clave = normalizar(nombre)
                local mismo = clave .. "\n" .. v.stat
                local repetida = v.plantilla .. "\n" .. suya
                if not objetosVistos[mismo] and not variantesVistas[repetida] then
                    objetosVistos[mismo] = true
                    variantesVistas[repetida] = true
                    entradas[#entradas + 1] = {
                        id = v.plantilla .. "|" .. v.stat,
                        plantilla = v.plantilla,
                        stat = v.stat,
                        tipo = v.tipo,
                        variante = true,
                        esEscudo = v.tipo == "Armor" and string.find(stat.Slot or "", "Offhand", 1, true) ~= nil,
                        nombre = nombre,
                        categoria = cat,
                        rareza = RAREZA_VISIBLE[stat.Rarity] or "Común",
                        clave = clave,
                        -- «variante» en el buscador las lista todas.
                        busqueda = clave .. " " .. string.lower(v.stat) .. " variante",
                    }
                end
            end
        end
    end

    table.sort(entradas, function(a, b)
        if a.clave ~= b.clave then
            return a.clave < b.clave
        end
        -- Con el mismo nombre, la versión de la plantilla va antes que su variante.
        if (a.variante == true) ~= (b.variante == true) then
            return b.variante == true
        end
        if a.stat ~= b.stat then
            return a.stat < b.stat
        end
        return a.plantilla < b.plantilla
    end)
    return entradas
end

-- Los tipos del filtro que tienen algún objeto, en su orden, con «Todo» delante.
-- Así el desplegable no ofrece tipos vacíos.
function Catalogo.categoriasCon(entradas)
    local hay = {}
    for _, entrada in ipairs(entradas) do
        hay[entrada.categoria] = true
    end
    local lista = { "Todo" }
    for i = 2, #Catalogo.CATEGORIAS do
        if hay[Catalogo.CATEGORIAS[i]] then
            lista[#lista + 1] = Catalogo.CATEGORIAS[i]
        end
    end
    return lista
end

-- Añade texto por el que también se puede encontrar un objeto: lo que hace
-- (sus efectos), para que «fuerza 23» o «sigilo» lo encuentren.
function Catalogo.anadirBusqueda(entrada, texto)
    if texto ~= nil and texto ~= "" then
        entrada.busqueda = entrada.busqueda .. " " .. normalizar(texto)
    end
end

-- Filtra por texto (todas las palabras deben aparecer en el nombre, el ID o los
-- efectos), categoría, rareza y característica a la que afecta
-- (entrada.caracteristicas, que rellena la ventana).
-- Salta las primeras `saltar` coincidencias y devuelve como mucho `limite`
-- entradas, junto con el total de coincidencias: así se pagina la lista.
function Catalogo.buscar(entradas, texto, cat, rareza, limite, caracteristica, saltar)
    local buscadas = palabras(texto)
    local resultado = {}
    local total = 0
    saltar = saltar or 0
    for _, entrada in ipairs(entradas) do
        local coincide = (cat == nil or cat == "Todo" or entrada.categoria == cat)
            and (rareza == nil or rareza == "Todas" or entrada.rareza == rareza)
            and (caracteristica == nil or caracteristica == "Todas"
                or (entrada.caracteristicas ~= nil and entrada.caracteristicas[caracteristica] == true))
        if coincide then
            for _, palabra in ipairs(buscadas) do
                if not string.find(entrada.busqueda, palabra, 1, true) then
                    coincide = false
                    break
                end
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
function Catalogo.paginas(total, porPagina)
    if total <= 0 then
        return 1
    end
    return math.floor((total - 1) / porPagina) + 1
end

-- Las descripciones del juego traen marcas para su propia ficha
-- (<LSTag Tooltip="...">texto</LSTag>, <br>, <i>). Se quitan para mostrar texto
-- plano; <br> pasa a salto de línea. Sin texto, devuelve nil.
function Catalogo.limpiarDescripcion(texto)
    if texto == nil then
        return nil
    end
    texto = string.gsub(texto, "<[bB][rR]%s*/?>", "\n")
    texto = string.gsub(texto, "<[^>]*>", "")
    texto = string.gsub(texto, "[ \t]+", " ")
    texto = string.gsub(texto, " *\n *", "\n")
    texto = string.gsub(texto, "^%s+", "")
    texto = string.gsub(texto, "%s+$", "")
    if texto == "" then
        return nil
    end
    return texto
end

Catalogo.CANTIDAD_MAXIMA = 20

-- Ajusta la cantidad pedida al rango 1..CANTIDAD_MAXIMA.
function Catalogo.cantidadValida(cantidad)
    cantidad = math.floor(tonumber(cantidad) or 1)
    if cantidad < 1 then
        return 1
    end
    if cantidad > Catalogo.CANTIDAD_MAXIMA then
        return Catalogo.CANTIDAD_MAXIMA
    end
    return cantidad
end

return Catalogo
