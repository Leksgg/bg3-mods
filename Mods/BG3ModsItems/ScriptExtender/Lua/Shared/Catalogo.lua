-- Catálogo de objetos que se pueden pedir: armas, armaduras y equipo.
--
-- Lógica pura, sin llamadas al juego: recibe una «fuente» con tres funciones
-- y devuelve las entradas ya clasificadas. Así se prueba fuera del juego
-- (tests/test_catalogo.lua) y en el juego se le pasa la fuente real
-- (Client/Fuente.lua).
--
-- fuente.listar(tipo)        -> lista de nombres de stats del tipo "Weapon" o "Armor"
-- fuente.stat(nombre)        -> { Slot = ..., ArmorType = ..., Rarity = ..., RootTemplate = ... } o nil
-- fuente.nombre(templateId)  -> nombre visible del objeto en el idioma del juego, o nil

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

-- Construye la lista de entradas, ordenada por nombre, sin duplicados por plantilla.
function Catalogo.construir(fuente)
    local entradas = {}
    local vistas = {}
    for _, tipo in ipairs({ "Weapon", "Armor" }) do
        for _, nombreStat in ipairs(fuente.listar(tipo) or {}) do
            -- Las stats que empiezan por "_" son bases abstractas, no objetos reales.
            if string.sub(nombreStat, 1, 1) ~= "_" then
                local stat = fuente.stat(nombreStat)
                local plantilla = stat and stat.RootTemplate
                if plantilla and plantilla ~= "" and not vistas[plantilla] then
                    local cat = categoria(tipo, stat.Slot, stat.ArmorType)
                    local nombre = cat and fuente.nombre(plantilla)
                    if nombre and nombre ~= "" then
                        vistas[plantilla] = true
                        entradas[#entradas + 1] = {
                            plantilla = plantilla,
                            stat = nombreStat,
                            tipo = tipo,
                            esEscudo = tipo == "Armor" and string.find(stat.Slot or "", "Offhand", 1, true) ~= nil,
                            nombre = nombre,
                            categoria = cat,
                            rareza = RAREZA_VISIBLE[stat.Rarity] or "Común",
                            clave = normalizar(nombre),
                            -- Se busca por nombre y por ID interno (WPN_Longsword_1).
                            busqueda = normalizar(nombre) .. " " .. string.lower(nombreStat),
                        }
                    end
                end
            end
        end
    end
    table.sort(entradas, function(a, b)
        if a.clave ~= b.clave then
            return a.clave < b.clave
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

-- Filtra por texto (todas las palabras deben aparecer), categoría y rareza.
-- Devuelve como mucho `limite` entradas y el total de coincidencias.
function Catalogo.buscar(entradas, texto, cat, rareza, limite)
    local buscadas = palabras(texto)
    local resultado = {}
    local total = 0
    for _, entrada in ipairs(entradas) do
        local coincide = (cat == nil or cat == "Todo" or entrada.categoria == cat)
            and (rareza == nil or rareza == "Todas" or entrada.rareza == rareza)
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
            if limite == nil or #resultado < limite then
                resultado[#resultado + 1] = entrada
            end
        end
    end
    return resultado, total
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
