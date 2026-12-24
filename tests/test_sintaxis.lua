-- Comprueba que el Lua de los mods vale para el juego: luajit tests/test_sintaxis.lua
-- (desde la raíz del repositorio).
--
-- Las pruebas corren con LuaJIT, pero el Script Extender usa Lua 5.4, que es
-- más estricto en dos cosas que LuaJIT deja pasar:
--   - Un nombre de variable o de función solo puede llevar letras sin tilde,
--     números y «_». Una «ñ» o una tilde en un nombre es un error de sintaxis.
--   - Varias funciones antiguas ya no existen (unpack, setfenv, loadstring…).
-- Aquí se revisa cada archivo de Mods/ para cazarlo antes de abrir el juego.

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

-- El código de un archivo sin comentarios ni cadenas, con los saltos de línea
-- en su sitio para poder decir en qué línea está cada cosa.
local function soloCodigo(texto)
    local salida = {}
    local i, n = 1, #texto
    local function saltos(trozo)
        return (string.gsub(trozo, "[^\n]", ""))
    end
    -- Si en `i` empieza un corchete largo («[[», «[==[»), devuelve dónde acaba.
    local function corcheteLargo(desde)
        local iguales = string.match(texto, "^%[(=*)%[", desde)
        if iguales == nil then
            return nil
        end
        local _, fin = string.find(texto, "]" .. iguales .. "]", desde, true)
        return fin or n
    end
    while i <= n do
        local c = string.sub(texto, i, i)
        if string.sub(texto, i, i + 1) == "--" then
            local fin = corcheteLargo(i + 2)
            if fin == nil then
                fin = (string.find(texto, "\n", i, true) or (n + 1)) - 1
            end
            salida[#salida + 1] = saltos(string.sub(texto, i, fin))
            i = fin + 1
        elseif c == "[" and corcheteLargo(i) ~= nil then
            local fin = corcheteLargo(i)
            salida[#salida + 1] = '""' .. saltos(string.sub(texto, i, fin))
            i = fin + 1
        elseif c == '"' or c == "'" then
            local j = i + 1
            while j <= n do
                local d = string.sub(texto, j, j)
                if d == "\\" then
                    j = j + 2
                elseif d == c or d == "\n" then
                    break
                else
                    j = j + 1
                end
            end
            salida[#salida + 1] = '""'
            i = j + 1
        else
            salida[#salida + 1] = c
            i = i + 1
        end
    end
    return table.concat(salida)
end

-- Lo que LuaJIT tiene y Lua 5.4 no.
local ANTIGUAS = {
    "unpack", "setfenv", "getfenv", "loadstring", "module",
    "math.pow", "math.atan2", "math.log10", "math.cosh", "math.sinh", "math.tanh",
    "table.getn", "table.maxn", "table.foreach", "table.foreachi", "string.gfind", "bit.band", "bit.bor",
}

-- Las líneas del código que no valen en Lua 5.4, con el motivo.
local function problemas(texto)
    local lista = {}
    local numero = 0
    for linea in string.gmatch(soloCodigo(texto) .. "\n", "(.-)\n") do
        numero = numero + 1
        if string.find(linea, "[\128-\255]") then
            lista[#lista + 1] = string.format("línea %d: un nombre con tilde, «ñ» u otro carácter que no es ASCII", numero)
        end
        for _, antigua in ipairs(ANTIGUAS) do
            -- La función entera, no un trozo de otra («table.unpack» sí existe).
            local patron = "%f[%w_.]" .. string.gsub(antigua, "%.", "%%.") .. "%f[^%w_]"
            if string.find(linea, patron) then
                lista[#lista + 1] = string.format("línea %d: «%s» no existe en Lua 5.4", numero, antigua)
            end
        end
    end
    return lista
end

-- ------------------------------------------------ el comprobador, a prueba

prueba("un nombre con «ñ» o con tilde se detecta", function()
    assert(#problemas("local function enseñar() end") == 1)
    assert(#problemas("local años = 3") == 1)
    assert(#problemas("local función = 1\nlocal otra = 2\nlocal más = 3") == 2)
    assert(string.find(problemas("local a = 1\nlocal ñu = 2")[1], "línea 2", 1, true))
end)

prueba("las tildes en cadenas y comentarios no cuentan", function()
    assert(#problemas('local a = "año"') == 0)
    assert(#problemas("local a = 'señal'") == 0)
    assert(#problemas("local a = 1 -- el año que viene") == 0)
    assert(#problemas("--[[ varias\nlíneas con ñ ]]\nlocal a = 1") == 0)
    assert(#problemas("local a = [[texto largo con ñ]]") == 0)
    assert(#problemas("local a = [==[ con ]] dentro y ñ ]==]") == 0)
    assert(#problemas('local a = "comilla \\" escapada y ñ"') == 0)
    assert(#problemas('local a = "x" .. "ñ" .. b -- ñ') == 0)
end)

prueba("lo que va después de una cadena o de un comentario sí cuenta", function()
    assert(#problemas('local a = "año"\nlocal años = 1') == 1)
    assert(#problemas('local a = "x"; local ñ = 1') == 1)
    assert(#problemas("--[[ comentario ]] local ñ = 1") == 1)
    assert(#problemas("-- comentario\nlocal ñ = 1") == 1)
    assert(string.find(problemas("--[[ dos\nlíneas ]]\nlocal ñ = 1")[1], "línea 3", 1, true))
end)

prueba("las funciones que Lua 5.4 ya no tiene se detectan", function()
    assert(#problemas("return unpack(t)") == 1)
    assert(#problemas("setfenv(f, {})") == 1)
    assert(#problemas("local x = math.pow(2, 3)") == 1)
    assert(#problemas("local n = table.getn(t)") == 1)
    assert(#problemas("return table.unpack(t)") == 0, "table.unpack sí existe")
    assert(#problemas("local desempaquetar = unpacker(t)") == 0, "un nombre que solo empieza igual")
    assert(#problemas("local modulo = 3") == 0)
    assert(#problemas('local a = "unpack"') == 0, "dentro de una cadena")
end)

-- ------------------------------------------------------ los mods de verdad

local archivos = {}
local buscar = io.popen("find Mods -name '*.lua' | sort")
for ruta in buscar:lines() do
    archivos[#archivos + 1] = ruta
end
buscar:close()

prueba("hay archivos que revisar", function()
    assert(#archivos >= 40, "solo se encontraron " .. #archivos)
end)

for _, ruta in ipairs(archivos) do
    prueba(ruta, function()
        local archivo = assert(io.open(ruta, "r"))
        local texto = archivo:read("*a")
        archivo:close()
        local trozo, err = loadstring(texto, "@" .. ruta)
        assert(trozo ~= nil, "no compila: " .. tostring(err))
        local lista = problemas(texto)
        assert(#lista == 0, table.concat(lista, "\n  "))
    end)
end

print(string.format("%d pruebas pasadas, %d fallidas", pasadas, fallos))
if fallos > 0 then
    os.exit(1)
end
