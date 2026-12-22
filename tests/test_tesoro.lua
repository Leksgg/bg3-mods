-- Pruebas de la entrega por stats, sin el juego: luajit tests/test_tesoro.lua
-- (desde la raíz del repositorio).

local Tesoro = dofile("Mods/BG3ModsItems/ScriptExtender/Lua/Shared/Tesoro.lua")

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

-- Un juego de mentira que se porta como el de verdad en lo que importa:
-- generar con la marca puesta no hace nada y no avisa; generar pone la marca,
-- pero `llegada` instantes después; y quitarla tarda `retraso` instantes en
-- notarse. Quitar una marca que aún no llegó no quita nada.
-- `pasar()` termina el instante y ejecuta lo que estaba para «luego».
local function juegoFalso(opciones)
    opciones = opciones or {}
    local j = { marcas = {}, porQuitar = {}, porPoner = {}, cola = {}, tablas = {}, categorias = {}, inventario = {}, avisos = {}, generaciones = 0, atropellos = 0 }
    j.definir = function(categoria, tabla)
        j.categorias[categoria.Category] = categoria
        j.tablas[tabla.Name] = tabla
    end
    j.marcada = function(d) return j.marcas[d] == true end
    j.desmarcar = function(d)
        if j.marcas[d] and not opciones.marcaPegada then
            j.porQuitar[#j.porQuitar + 1] = { d, opciones.retraso or 1 }
        end
    end
    local function marcaEnCamino(d)
        for _, m in ipairs(j.porPoner) do
            if m[1] == d then return true end
        end
        return false
    end
    j.generar = function(d, nombreTabla)
        j.generaciones = j.generaciones + 1
        -- Generar sin haber cerrado la entrega anterior: no debe pasar nunca.
        if j.marcas[d] or marcaEnCamino(d) then
            j.atropellos = j.atropellos + 1
        end
        if j.marcas[d] or opciones.noGenera then return end
        j.porPoner[#j.porPoner + 1] = { d, opciones.llegada or 1 }
        local tabla = j.tablas[nombreTabla]
        if tabla == nil then return end
        for _, sub in ipairs(tabla.SubTables) do
            for _, c in ipairs(sub.Categories) do
                for _, objeto in ipairs(j.categorias[c.TreasureCategory].Items) do
                    j.inventario[d] = j.inventario[d] or {}
                    table.insert(j.inventario[d], objeto.Name .. " x" .. objeto.MinAmount)
                end
            end
        end
    end
    j.luego = function(fn) j.cola[#j.cola + 1] = fn end
    j.avisar = function(texto) j.avisos[#j.avisos + 1] = texto end
    j.pasar = function()
        local quedan = {}
        for _, q in ipairs(j.porQuitar) do
            q[2] = q[2] - 1
            if q[2] <= 0 then j.marcas[q[1]] = nil else quedan[#quedan + 1] = q end
        end
        j.porQuitar = quedan
        local llegan = {}
        for _, m in ipairs(j.porPoner) do
            m[2] = m[2] - 1
            if m[2] <= 0 then j.marcas[m[1]] = true else llegan[#llegan + 1] = m end
        end
        j.porPoner = llegan
        local cola = j.cola
        j.cola = {}
        for _, fn in ipairs(cola) do fn() end
    end
    j.hasta = function(fin)
        for _ = 1, 200 do
            if fin() then return end
            j.pasar()
        end
        error("no terminó en 200 instantes", 2)
    end
    j.tiene = function(d) return table.concat(j.inventario[d] or {}, ", ") end
    return j
end

local function terminado(t, ...)
    local destinos = { ... }
    return function()
        for _, d in ipairs(destinos) do
            if t.pendientes(d) > 0 then return false end
        end
        return true
    end
end

prueba("la tabla y su categoría nombran la stat y la cantidad", function()
    local categoria, tabla = Tesoro.nombres("MAG_Chaleco_Late", 3)
    igual(categoria, "BG3MI_C_MAG_Chaleco_Late_x3")
    igual(tabla, "BG3MI_MAG_Chaleco_Late_x3")
    local c = Tesoro.categoria("MAG_Chaleco_Late", 3)
    igual(c.Category, categoria)
    igual(#c.Items, 1)
    igual(c.Items[1].Name, "MAG_Chaleco_Late")
    igual(c.Items[1].MinAmount .. "/" .. c.Items[1].MaxAmount, "3/3", "cantidad")
    igual(c.Items[1].Unique, 0, "un objeto único se puede pedir otra vez")
    local t = Tesoro.tabla("MAG_Chaleco_Late", 3)
    igual(t.Name, tabla)
    igual(#t.SubTables, 1)
    igual(t.SubTables[1].TotalCount, -1, "da la categoría siempre")
    igual(#t.SubTables[1].Categories, 1)
    igual(t.SubTables[1].Categories[1].TreasureCategory, categoria)
    igual(t.SubTables[1].Categories[1].Frequency, 1)
end)

prueba("los nombres no son los del juego", function()
    local categoria = Tesoro.nombres("WPN_X", 1)
    igual(string.sub(categoria, 1, 2) ~= "I_", true, "sin el prefijo I_")
end)

prueba("a un personaje sin marca se le entrega en el acto y queda sin marca", function()
    local j = juegoFalso()
    local t = Tesoro.nuevo(j)
    t.entregar("ana", "MAG_Chaleco_Late", 1)
    igual(j.tiene("ana"), "MAG_Chaleco_Late x1", "sin esperar")
    igual(t.pendientes("ana"), 1, "pero falta quitar la marca que pondrá el juego")
    j.hasta(terminado(t, "ana"))
    igual(j.marcada("ana"), false, "se deja como estaba")
    igual(j.tiene("ana"), "MAG_Chaleco_Late x1", "una sola vez")
    igual(#j.avisos, 0)
end)

prueba("si la marca tarda en llegar, se espera a verla y se quita", function()
    local j = juegoFalso({ llegada = 4, retraso = 2 })
    local t = Tesoro.nuevo(j)
    t.entregar("ana", "WPN_A", 1)
    t.entregar("ana", "WPN_B", 1)
    j.pasar()
    j.pasar()
    igual(j.generaciones, 1, "el segundo no sale mientras la marca del primero está en camino")
    j.hasta(terminado(t, "ana"))
    igual(j.tiene("ana"), "WPN_A x1, WPN_B x1")
    igual(j.atropellos, 0, "nunca se genera sobre una entrega sin cerrar")
    for _ = 1, 10 do j.pasar() end
    igual(j.marcada("ana"), false, "y no queda ninguna marca que llegue después")
end)

prueba("si el juego no genera nada, se avisa y la fila sigue", function()
    local j = juegoFalso({ noGenera = true })
    local t = Tesoro.nuevo(j)
    t.entregar("ana", "WPN_A", 1)
    t.entregar("ana", "WPN_B", 1)
    j.hasta(terminado(t, "ana"))
    igual(j.generaciones, 2, "se intentan los dos")
    igual(#j.avisos, 2)
    igual(string.find(j.avisos[2], "no generó WPN_B", 1, true) ~= nil, true, "dice cuál")
end)

prueba("la marca que llega en la última mirada todavía cuenta", function()
    local j = juegoFalso({ llegada = Tesoro.INTENTOS })
    local t = Tesoro.nuevo(j)
    t.entregar("ana", "WPN_A", 1)
    j.hasta(terminado(t, "ana"))
    igual(#j.avisos, 0)
    igual(j.marcada("ana"), false)

    local j2 = juegoFalso({ llegada = Tesoro.INTENTOS + 1 })
    local t2 = Tesoro.nuevo(j2)
    t2.entregar("ana", "WPN_A", 1)
    j2.hasta(terminado(t2, "ana"))
    igual(#j2.avisos, 1, "una más tarde ya no se espera")
end)

prueba("con la marca puesta, primero se quita y se espera a que se vaya", function()
    local j = juegoFalso({ retraso = 2 })
    j.marcas.ana = true
    local t = Tesoro.nuevo(j)
    t.entregar("ana", "MAG_Chaleco_Late", 2)
    igual(j.generaciones, 0, "no se genera con la marca puesta")
    j.pasar()
    igual(j.generaciones, 0, "ni mientras sigue ahí")
    j.hasta(terminado(t, "ana"))
    igual(j.tiene("ana"), "MAG_Chaleco_Late x2")
    igual(j.generaciones, 1)
    igual(j.marcada("ana"), false)
end)

prueba("dos pedidos seguidos al mismo personaje salen los dos, en orden", function()
    local j = juegoFalso()
    local t = Tesoro.nuevo(j)
    t.entregar("ana", "WPN_A", 1)
    t.entregar("ana", "WPN_B", 1)
    igual(t.pendientes("ana"), 2)
    igual(j.generaciones, 1, "el segundo espera su turno")
    j.hasta(terminado(t, "ana"))
    igual(j.tiene("ana"), "WPN_A x1, WPN_B x1")
    igual(j.generaciones, 2, "ninguno se pierde contra la marca")
    igual(j.atropellos, 0)
    igual(j.marcada("ana"), false)
end)

prueba("el mismo objeto dos veces con cantidades distintas no se pisa", function()
    local j = juegoFalso()
    local t = Tesoro.nuevo(j)
    t.entregar("ana", "WPN_A", 1)
    t.entregar("ana", "WPN_A", 5)
    j.hasta(terminado(t, "ana"))
    igual(j.tiene("ana"), "WPN_A x1, WPN_A x5")
end)

prueba("cada personaje tiene su fila", function()
    local j = juegoFalso()
    local t = Tesoro.nuevo(j)
    t.entregar("ana", "WPN_A", 1)
    t.entregar("luis", "WPN_B", 1)
    igual(j.generaciones, 2, "uno no espera al otro")
    j.hasta(terminado(t, "ana", "luis"))
    igual(j.tiene("ana"), "WPN_A x1")
    igual(j.tiene("luis"), "WPN_B x1")
    igual(t.pendientes("ana") + t.pendientes("luis"), 0)
end)

prueba("si la marca no se va, se avisa, no se genera y la fila sigue", function()
    local j = juegoFalso({ marcaPegada = true })
    j.marcas.ana = true
    local t = Tesoro.nuevo(j)
    t.entregar("ana", "WPN_A", 1)
    t.entregar("ana", "WPN_B", 1)
    j.hasta(terminado(t, "ana"))
    igual(j.generaciones, 0, "generar con la marca no daría nada")
    igual(#j.avisos, 2, "un aviso por pedido")
    igual(string.find(j.avisos[1], "WPN_A", 1, true) ~= nil, true, "dice cuál")
    igual(j.tiene("ana"), "")
end)

prueba("se rinde tras INTENTOS miradas, no antes", function()
    local j = juegoFalso({ retraso = Tesoro.INTENTOS })
    j.marcas.ana = true
    local t = Tesoro.nuevo(j)
    t.entregar("ana", "WPN_A", 1)
    j.hasta(terminado(t, "ana"))
    igual(j.tiene("ana"), "WPN_A x1", "en la última mirada todavía vale")
    igual(#j.avisos, 0)

    local j2 = juegoFalso({ retraso = Tesoro.INTENTOS + 1 })
    j2.marcas.ana = true
    local t2 = Tesoro.nuevo(j2)
    t2.entregar("ana", "WPN_A", 1)
    j2.hasta(terminado(t2, "ana"))
    igual(j2.tiene("ana"), "", "una más ya no")
    igual(#j2.avisos, 1)
end)

print(string.format("%d pruebas pasadas, %d fallidas", pasadas, fallos))
if fallos > 0 then
    os.exit(1)
end
