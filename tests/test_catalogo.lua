-- Pruebas del catálogo, sin el juego: luajit tests/test_catalogo.lua
-- (desde la raíz del repositorio).

local Catalogo = dofile("Mods/BG3ModsItems/ScriptExtender/Lua/Shared/Catalogo.lua")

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
        error(string.format("%s: se esperaba %s y salió %s", que or "valor", tostring(esperado), tostring(obtenido)), 2)
    end
end

-- Fuente falsa con los casos que importan.
local STATS = {
    Weapon = { "_BaseWeapon", "WPN_Longsword", "WPN_Longsword_1", "WPN_Dagger_Legend", "WPN_SinPlantilla", "WPN_SinNombre" },
    Armor = { "ARM_Plate", "ARM_Shield", "ARM_Helmet", "ARM_Ring", "ARM_Camp_Body", "ARM_Underwear", "ARM_Plate_Repetida" },
}
local DATOS = {
    _BaseWeapon = { RootTemplate = "t-base" },
    WPN_Longsword = { Slot = "Melee Main Weapon", Rarity = "Common", RootTemplate = "t-espada" },
    WPN_Longsword_1 = { Slot = "Melee Main Weapon", Rarity = "Uncommon", RootTemplate = "t-espada-1" },
    WPN_Dagger_Legend = { Slot = "Ranged Main Weapon", Rarity = "Legendary", RootTemplate = "t-daga" },
    WPN_SinPlantilla = { Slot = "Melee Main Weapon", Rarity = "Common", RootTemplate = "" },
    WPN_SinNombre = { Slot = "Melee Main Weapon", Rarity = "Common", RootTemplate = "t-sin-nombre" },
    ARM_Plate = { Slot = "Breast", ArmorType = "Plate", Rarity = "Rare", RootTemplate = "t-placas" },
    ARM_Shield = { Slot = "Melee Offhand Weapon", Rarity = "Common", RootTemplate = "t-escudo" },
    ARM_Helmet = { Slot = "Helmet", Rarity = "VeryRare", RootTemplate = "t-casco" },
    ARM_Ring = { Slot = "Ring", Rarity = "Cosa rara del juego", RootTemplate = "t-anillo" },
    ARM_Camp_Body = { Slot = "VanityBody", Rarity = "Common", RootTemplate = "t-ropa" },
    ARM_Underwear = { Slot = "Underwear", Rarity = "Common", RootTemplate = "t-interior" },
    ARM_Plate_Repetida = { Slot = "Breast", Rarity = "Common", RootTemplate = "t-placas" },
}
local NOMBRES = {
    ["t-base"] = "Base",
    ["t-espada"] = "Espada larga",
    ["t-espada-1"] = "Espada larga +1",
    ["t-daga"] = "Daga de Bhaal",
    ["t-sin-nombre"] = "",
    ["t-placas"] = "Armadura de placas",
    ["t-escudo"] = "Escudo",
    ["t-casco"] = "Casco del Ánfora",
    ["t-anillo"] = "Anillo",
    ["t-ropa"] = "Ropa de campamento",
    ["t-interior"] = "Ropa interior",
}
-- Como en el juego: cada plantilla apunta a sus stats.
local function objetosDe(statsPorTipo, datos)
    local lista = {}
    for tipo, nombres in pairs(statsPorTipo) do
        for _, n in ipairs(nombres) do
            lista[#lista + 1] = { plantilla = datos[n].RootTemplate, stat = n, tipo = tipo }
        end
    end
    return lista
end

local fuente = {
    objetos = function() return objetosDe(STATS, DATOS) end,
    stat = function(n) return DATOS[n] end,
    nombre = function(t) return NOMBRES[t] end,
}

local function porPlantilla(entradas)
    local mapa = {}
    for _, e in ipairs(entradas) do mapa[e.plantilla] = e end
    return mapa
end

local entradas = Catalogo.construir(fuente)
local mapa = porPlantilla(entradas)

prueba("solo entran objetos reales con nombre", function()
    igual(#entradas, 7, "número de entradas")
    igual(mapa["t-base"], nil, "base abstracta")
    igual(mapa["t-sin-nombre"], nil, "sin nombre")
    igual(mapa["t-ropa"], nil, "ropa de campamento")
    igual(mapa["t-interior"], nil, "ropa interior")
end)

prueba("una plantilla repetida aparece una sola vez", function()
    local n = 0
    for _, e in ipairs(entradas) do
        if e.plantilla == "t-placas" then n = n + 1 end
    end
    igual(n, 1, "veces t-placas")
    igual(mapa["t-placas"].stat, "ARM_Plate", "gana siempre la misma: la primera por orden alfabético")
end)

prueba("clasifica en armas, armaduras y equipo", function()
    igual(mapa["t-espada"].categoria, "Armas cuerpo a cuerpo")
    igual(mapa["t-daga"].categoria, "Armas a distancia")
    igual(mapa["t-placas"].categoria, "Armaduras")
    igual(mapa["t-escudo"].categoria, "Escudos")
    igual(mapa["t-casco"].categoria, "Cascos")
    igual(mapa["t-anillo"].categoria, "Anillos")
end)

prueba("categoria: cada ranura va a su tipo", function()
    igual(Catalogo.categoria("Armor", "Amulet"), "Amuletos")
    igual(Catalogo.categoria("Armor", "Ring"), "Anillos")
    igual(Catalogo.categoria("Armor", "Cloak"), "Capas")
    igual(Catalogo.categoria("Armor", "Boots"), "Botas")
    igual(Catalogo.categoria("Armor", "Gloves"), "Guantes")
    igual(Catalogo.categoria("Armor", "Helmet"), "Cascos")
    igual(Catalogo.categoria("Armor", "MusicalInstrument"), "Instrumentos")
    igual(Catalogo.categoria("Armor", "Melee Offhand Weapon"), "Escudos")
    igual(Catalogo.categoria("Weapon", "Melee Main Weapon"), "Armas cuerpo a cuerpo")
    igual(Catalogo.categoria("Weapon", "Ranged Main Weapon"), "Armas a distancia")
end)

prueba("categoria: en el torso, armadura o ropa", function()
    igual(Catalogo.categoria("Armor", "Breast", "Plate"), "Armaduras")
    igual(Catalogo.categoria("Armor", "Breast", "Leather"), "Armaduras")
    igual(Catalogo.categoria("Armor", "Breast", "None"), "Ropa y atuendos")
    igual(Catalogo.categoria("Armor", "Breast", "Cloth"), "Ropa y atuendos")
    igual(Catalogo.categoria("Armor", "Breast", nil), "Ropa y atuendos")
end)

prueba("categoria: lo desconocido va a Otros y lo de campamento queda fuera", function()
    igual(Catalogo.categoria("Armor", nil), "Otros")
    igual(Catalogo.categoria("Armor", ""), "Otros")
    igual(Catalogo.categoria("Armor", "RanuraNueva"), "Otros")
    igual(Catalogo.categoria("Weapon", nil), "Armas cuerpo a cuerpo")
    igual(Catalogo.categoria("Weapon", "VanityBody"), "Armas cuerpo a cuerpo", "un arma nunca se excluye")
    igual(Catalogo.categoria("Armor", "VanityBoots"), nil)
    igual(Catalogo.categoria("Armor", "VanityBody"), nil)
    igual(Catalogo.categoria("Armor", "Underwear"), nil)
end)

prueba("traduce la rareza y usa Común si no la conoce", function()
    igual(mapa["t-daga"].rareza, "Legendaria")
    igual(mapa["t-casco"].rareza, "Muy rara")
    igual(mapa["t-espada-1"].rareza, "Poco común")
    igual(mapa["t-placas"].rareza, "Rara")
    igual(mapa["t-anillo"].rareza, "Común")
end)

prueba("ordena por nombre", function()
    for i = 2, #entradas do
        if entradas[i - 1].clave > entradas[i].clave then
            error("desordenado en " .. i)
        end
    end
    igual(entradas[1].nombre, "Anillo")
end)

prueba("normalizar quita tildes y mayúsculas", function()
    igual(Catalogo.normalizar("Casco del ÁNFORA Ñandú"), "casco del anfora nandu")
    igual(Catalogo.normalizar(nil), "")
end)

prueba("buscar exige todas las palabras, sin importar tildes", function()
    local r, total = Catalogo.buscar(entradas, "larga espada", "Todo", "Todas")
    igual(total, 2)
    r, total = Catalogo.buscar(entradas, "anfora", nil, nil)
    igual(total, 1)
    igual(r[1].plantilla, "t-casco")
    r, total = Catalogo.buscar(entradas, "espada martillo", "Todo", "Todas")
    igual(total, 0)
end)

prueba("buscar con texto vacío devuelve todo", function()
    local _, total = Catalogo.buscar(entradas, "", "Todo", "Todas")
    igual(total, #entradas)
    _, total = Catalogo.buscar(entradas, "   ", nil, nil)
    igual(total, #entradas)
end)

prueba("buscar filtra por categoría y rareza", function()
    local _, total = Catalogo.buscar(entradas, "", "Armas cuerpo a cuerpo", "Todas")
    igual(total, 2, "armas cuerpo a cuerpo")
    _, total = Catalogo.buscar(entradas, "", "Armaduras", "Todas")
    igual(total, 1, "armaduras")
    _, total = Catalogo.buscar(entradas, "", "Escudos", "Todas")
    igual(total, 1, "escudos")
    _, total = Catalogo.buscar(entradas, "", "Anillos", "Todas")
    igual(total, 1, "anillos")
    _, total = Catalogo.buscar(entradas, "", "Capas", "Todas")
    igual(total, 0, "capas")
    local r
    r, total = Catalogo.buscar(entradas, "", "Armas a distancia", "Legendaria")
    igual(total, 1, "armas a distancia legendarias")
    igual(r[1].plantilla, "t-daga")
end)

prueba("buscar pagina saltando coincidencias", function()
    local r, total = Catalogo.buscar(entradas, "", "Todo", "Todas", 3, nil, 0)
    igual(#r, 3); igual(total, #entradas)
    igual(r[1].plantilla, entradas[1].plantilla)
    r, total = Catalogo.buscar(entradas, "", "Todo", "Todas", 3, nil, 3)
    igual(#r, 3); igual(total, #entradas)
    igual(r[1].plantilla, entradas[4].plantilla, "la segunda página empieza en la cuarta")
    r, total = Catalogo.buscar(entradas, "", "Todo", "Todas", 3, nil, 6)
    igual(#r, #entradas - 6, "la última página trae lo que queda")
    r, total = Catalogo.buscar(entradas, "", "Todo", "Todas", 3, nil, 99)
    igual(#r, 0); igual(total, #entradas)
end)

prueba("paginas cuenta las que hacen falta", function()
    igual(Catalogo.paginas(0, 100), 1)
    igual(Catalogo.paginas(1, 100), 1)
    igual(Catalogo.paginas(100, 100), 1)
    igual(Catalogo.paginas(101, 100), 2)
    igual(Catalogo.paginas(461, 100), 5)
end)

prueba("anadirBusqueda permite encontrar por efecto", function()
    local e = { busqueda = "guanteletes de fuerza de gigante uni_arm_gloves", clave = "x", categoria = "Guantes", rareza = "Rara" }
    local otro = { busqueda = "guantes de cuero arm_gloves", clave = "y", categoria = "Guantes", rareza = "Común" }
    Catalogo.anadirBusqueda(e, "Fuerza sube a 23 si era menor")
    Catalogo.anadirBusqueda(otro, "")
    Catalogo.anadirBusqueda(otro, nil)
    igual(otro.busqueda, "guantes de cuero arm_gloves")
    local r, total = Catalogo.buscar({ e, otro }, "fuerza 23", "Todo", "Todas")
    igual(total, 1)
    r, total = Catalogo.buscar({ e, otro }, "FUERZA sube", "Guantes", "Todas")
    igual(total, 1)
    r, total = Catalogo.buscar({ e, otro }, "sabiduria", "Todo", "Todas")
    igual(total, 0)
end)

prueba("buscar filtra por característica", function()
    local copia = {}
    for i, e in ipairs(entradas) do
        copia[i] = {}
        for k, v in pairs(e) do copia[i][k] = v end
    end
    copia[1].caracteristicas = { ["Sabiduría"] = true }
    copia[2].caracteristicas = { ["Sabiduría"] = true, ["Fuerza"] = true }
    copia[3].caracteristicas = {}
    local r, total = Catalogo.buscar(copia, "", "Todo", "Todas", nil, "Sabiduría")
    igual(total, 2)
    r, total = Catalogo.buscar(copia, "", "Todo", "Todas", nil, "Fuerza")
    igual(total, 1)
    igual(r[1].plantilla, copia[2].plantilla)
    r, total = Catalogo.buscar(copia, "", "Todo", "Todas", nil, "Carisma")
    igual(total, 0, "sin etiquetar o sin esa característica no entra")
    r, total = Catalogo.buscar(copia, "", "Todo", "Todas", nil, "Todas")
    igual(total, #copia)
    r, total = Catalogo.buscar(copia, "", "Todo", "Todas", nil, nil)
    igual(total, #copia)
end)

prueba("buscar respeta el límite pero cuenta el total", function()
    local r, total = Catalogo.buscar(entradas, "", "Todo", "Todas", 3)
    igual(#r, 3, "filas")
    igual(total, #entradas, "total")
    r, total = Catalogo.buscar(entradas, "", "Todo", "Todas", 0)
    igual(#r, 0, "límite cero")
    igual(total, #entradas, "total con límite cero")
end)

prueba("cantidadValida acota entre 1 y el máximo", function()
    igual(Catalogo.cantidadValida(5), 5)
    igual(Catalogo.cantidadValida(1), 1)
    igual(Catalogo.cantidadValida(0), 1)
    igual(Catalogo.cantidadValida(-3), 1)
    igual(Catalogo.cantidadValida(2.9), 2)
    igual(Catalogo.cantidadValida("7"), 7)
    igual(Catalogo.cantidadValida(nil), 1)
    igual(Catalogo.cantidadValida("abc"), 1)
    igual(Catalogo.cantidadValida(Catalogo.CANTIDAD_MAXIMA), Catalogo.CANTIDAD_MAXIMA)
    igual(Catalogo.cantidadValida(Catalogo.CANTIDAD_MAXIMA + 1), Catalogo.CANTIDAD_MAXIMA)
end)

prueba("construir aguanta una fuente vacía", function()
    local vacia = { objetos = function() return nil end, stat = function() return nil end, nombre = function() return nil end }
    igual(#Catalogo.construir(vacia), 0)
end)

prueba("buscar encuentra por ID interno, sin importar mayúsculas", function()
    local r, total = Catalogo.buscar(entradas, "WPN_Longsword", "Todo", "Todas")
    igual(total, 2, "las dos espadas por ID")
    r, total = Catalogo.buscar(entradas, "wpn_dagger_legend", nil, nil)
    igual(total, 1)
    igual(r[1].plantilla, "t-daga")
    r, total = Catalogo.buscar(entradas, "arm_ring anillo", nil, nil)
    igual(total, 1, "ID y nombre a la vez")
end)

prueba("el ID no cambia el orden, que sigue siendo por nombre", function()
    igual(mapa["t-espada-1"].clave, "espada larga +1")
    igual(mapa["t-espada-1"].busqueda, "espada larga +1 wpn_longsword_1")
end)

prueba("limpiarDescripcion quita las marcas del juego", function()
    igual(Catalogo.limpiarDescripcion('Un golpe <LSTag Tooltip="Prone">derriba</LSTag> al objetivo.'),
        "Un golpe derriba al objetivo.")
    igual(Catalogo.limpiarDescripcion("Primera línea<br>Segunda   línea"), "Primera línea\nSegunda línea")
    igual(Catalogo.limpiarDescripcion("Uno <BR/> dos"), "Uno\ndos")
    igual(Catalogo.limpiarDescripcion("  <i>cursiva</i>  "), "cursiva")
end)

prueba("limpiarDescripcion devuelve nil si no queda texto", function()
    igual(Catalogo.limpiarDescripcion(nil), nil)
    igual(Catalogo.limpiarDescripcion(""), nil)
    igual(Catalogo.limpiarDescripcion("   "), nil)
    igual(Catalogo.limpiarDescripcion("<br>"), nil)
end)

prueba("objetos con nombre propio que comparten stats entran todos", function()
    local f = {
        objetos = function()
            return {
                { plantilla = "p-daga", stat = "WPN_Dagger", tipo = "Weapon" },
                { plantilla = "p-daga-bhaal", stat = "WPN_Dagger", tipo = "Weapon" },
                { plantilla = "p-daga-otro-aspecto", stat = "WPN_Dagger", tipo = "Weapon" },
                { plantilla = "p-daga-mejor", stat = "WPN_Dagger_1", tipo = "Weapon" },
            }
        end,
        stat = function() return { Slot = "Melee Main Weapon", Rarity = "Common" } end,
        nombre = function(p)
            return ({ ["p-daga"] = "Daga", ["p-daga-bhaal"] = "Daga bhaalista",
                ["p-daga-otro-aspecto"] = "Daga", ["p-daga-mejor"] = "Daga" })[p]
        end,
    }
    local e = Catalogo.construir(f)
    igual(#e, 3, "la de otro aspecto no se repite")
    igual(e[1].nombre .. "/" .. e[1].stat .. "/" .. e[1].plantilla, "Daga/WPN_Dagger/p-daga")
    igual(e[2].nombre .. "/" .. e[2].stat, "Daga/WPN_Dagger_1", "mismo nombre, otras stats: entra")
    igual(e[3].nombre, "Daga bhaalista")
end)

-- Variantes: stats cuya plantilla trae otras stats.
local function fuenteConVariantes(variantes, firmas, nombres)
    return {
        objetos = function()
            return {
                { plantilla = "p-chaleco", stat = "ARM_Chaleco", tipo = "Armor" },
                { plantilla = "p-cimitarra", stat = "WPN_Cimitarra", tipo = "Weapon" },
            }
        end,
        stat = function(n)
            if n == "ARM_Interior_2" then return { Slot = "Underwear", Rarity = "Common" } end
            if string.sub(n, 1, 3) == "WPN" then return { Slot = "Melee Main Weapon", Rarity = "Rare" } end
            return { Slot = "Breast", ArmorType = "Cloth", Rarity = "VeryRare" }
        end,
        nombre = function(t) return (nombres or { ["p-chaleco"] = "Chaleco", ["p-cimitarra"] = "Cimitarra", ["p-concha"] = "Concha" })[t] end,
        variantes = function() return variantes end,
        firma = function(n) return firmas[n] end,
    }
end

prueba("una variante distinta de la versión de su plantilla entra, marcada", function()
    local e = Catalogo.construir(fuenteConVariantes(
        { { plantilla = "p-chaleco", stat = "ARM_Chaleco_Late", tipo = "Armor", base = "ARM_Chaleco", tipoBase = "Armor" } },
        { ARM_Chaleco = "a", ARM_Chaleco_Late = "b" }))
    igual(#e, 3, "entradas")
    igual(e[1].stat .. "/" .. tostring(e[1].variante), "ARM_Chaleco/nil", "la de la plantilla va antes")
    igual(e[2].stat .. "/" .. tostring(e[2].variante), "ARM_Chaleco_Late/true")
    igual(e[2].plantilla, "p-chaleco", "comparte plantilla")
    igual(e[2].nombre, "Chaleco", "y nombre")
    igual(e[2].categoria .. "/" .. e[2].rareza, "Ropa y atuendos/Muy rara")
    igual(e[1].id, "p-chaleco", "id de la normal")
    igual(e[2].id, "p-chaleco|ARM_Chaleco_Late", "id propio: la plantilla ya no es única")
    igual(#Catalogo.buscar(e, "variante"), 1, "«variante» las encuentra")
    igual(#Catalogo.buscar(e, "arm_chaleco_late"), 1, "y su ID")
end)

prueba("una variante igual a la versión de su plantilla no entra", function()
    local e = Catalogo.construir(fuenteConVariantes(
        { { plantilla = "p-chaleco", stat = "ARM_Chaleco_B", tipo = "Armor", base = "ARM_Chaleco", tipoBase = "Armor" } },
        { ARM_Chaleco = "a", ARM_Chaleco_B = "a" }))
    igual(#e, 2, "sería una fila repetida")
end)

prueba("de dos variantes iguales de la misma plantilla queda una, siempre la misma", function()
    local v = {
        { plantilla = "p-chaleco", stat = "ARM_Chaleco_Z", tipo = "Armor", base = "ARM_Chaleco", tipoBase = "Armor" },
        { plantilla = "p-chaleco", stat = "ARM_Chaleco_M", tipo = "Armor", base = "ARM_Chaleco", tipoBase = "Armor" },
        { plantilla = "p-cimitarra", stat = "WPN_Cimitarra_M", tipo = "Weapon", base = "WPN_Cimitarra", tipoBase = "Weapon" },
    }
    local e = Catalogo.construir(fuenteConVariantes(v, { ARM_Chaleco = "a", ARM_Chaleco_Z = "b", ARM_Chaleco_M = "b", WPN_Cimitarra = "c", WPN_Cimitarra_M = "b" }))
    igual(#e, 4, "dos normales y dos variantes")
    igual(e[2].stat, "ARM_Chaleco_M", "la primera por orden de ID")
    igual(e[4].stat, "WPN_Cimitarra_M", "la misma firma en otra plantilla sí entra")
end)

prueba("variantes que quedan fuera: ranura excluida, base abstracta, sin firma y sin nombre", function()
    local v = {
        { plantilla = "p-chaleco", stat = "ARM_Interior_2", tipo = "Armor", base = "ARM_Chaleco", tipoBase = "Armor" },
        { plantilla = "p-chaleco", stat = "_ARM_Base", tipo = "Armor", base = "ARM_Chaleco", tipoBase = "Armor" },
        { plantilla = "p-chaleco", stat = "ARM_Ilegible", tipo = "Armor", base = "ARM_Chaleco", tipoBase = "Armor" },
        { plantilla = "p-sin-nombre", stat = "ARM_SinNombre", tipo = "Armor", base = "ARM_Otra", tipoBase = "Armor" },
        { plantilla = "", stat = "ARM_SinPlantilla", tipo = "Armor", base = "ARM_Chaleco", tipoBase = "Armor" },
    }
    local e = Catalogo.construir(fuenteConVariantes(v, { ARM_Chaleco = "a", ARM_Interior_2 = "b", _ARM_Base = "c", ARM_SinNombre = "d", ARM_Otra = "e", ARM_SinPlantilla = "f" }))
    igual(#e, 2, "ninguna entra")
end)

prueba("si la plantilla no es de arma ni de armadura, la variante entra sin comparar", function()
    local e = Catalogo.construir(fuenteConVariantes(
        { { plantilla = "p-concha", stat = "ARM_Anillo_Cangrejo", tipo = "Armor", base = "OBJ_Concha", tipoBase = nil } },
        { ARM_Anillo_Cangrejo = "a", OBJ_Concha = "a" }))
    igual(#e, 3, "entra")
    igual(e[3].nombre .. "/" .. tostring(e[3].variante), "Concha/true")
end)

prueba("una variante con el mismo nombre y las mismas stats que una fila ya puesta no se repite", function()
    -- Otra plantilla, con el mismo nombre, ya trae esas stats.
    local e = Catalogo.construir(fuenteConVariantes(
        { { plantilla = "p-chaleco-2", stat = "ARM_Chaleco", tipo = "Armor", base = "ARM_Otra", tipoBase = "Armor" } },
        { ARM_Chaleco = "a", ARM_Otra = "b" },
        { ["p-chaleco"] = "Chaleco", ["p-cimitarra"] = "Cimitarra", ["p-chaleco-2"] = "Chaleco" }))
    igual(#e, 2, "ya se puede pedir")
end)

prueba("sin variantes en la fuente, el catálogo es el de siempre", function()
    for _, e in ipairs(entradas) do
        igual(e.variante, nil, "sin marca")
        igual(e.id, e.plantilla, "el id es la plantilla")
    end
end)

prueba("categoriasCon solo ofrece los tipos que tienen objetos", function()
    local tipos = Catalogo.categoriasCon(entradas)
    igual(table.concat(tipos, "|"), "Todo|Armas cuerpo a cuerpo|Armas a distancia|Armaduras|Escudos|Cascos|Anillos")
    igual(table.concat(Catalogo.categoriasCon({}), "|"), "Todo")
end)

prueba("listas visibles", function()
    igual(Catalogo.CATEGORIAS[1], "Todo")
    igual(#Catalogo.CATEGORIAS, 14)
    igual(Catalogo.CATEGORIAS[14], "Otros")
    igual(Catalogo.RAREZAS[1], "Todas")
    igual(#Catalogo.RAREZAS, 6)
end)

print(string.format("%d pruebas pasadas, %d fallidas", pasadas, fallos))
if fallos > 0 then
    os.exit(1)
end
