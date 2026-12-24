-- Pruebas del paso ligero, sin el juego: luajit tests/test_paso.lua
-- (desde la raíz del repositorio).

local Paso = dofile("Mods/BG3PasoLigero/ScriptExtender/Lua/Shared/Paso.lua")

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

-- Un juego de mentira: cada personaje tiene una plantilla y cada plantilla una
-- velocidad de carrera. Dos personajes pueden compartir plantilla.
local function juegoFalso(personajes, velocidades)
    local j = { de = personajes, velocidad = velocidades, miembros = {}, escrituras = 0 }
    for nombre in pairs(personajes) do
        j.miembros[#j.miembros + 1] = nombre
    end
    table.sort(j.miembros)
    j.grupo = function() return j.miembros end
    j.plantilla = function(p) return j.de[p] end
    j.leer = function(p) return j.velocidad[j.de[p]] end
    j.poner = function(p, v)
        j.escrituras = j.escrituras + 1
        j.velocidad[j.de[p]] = v
    end
    return j
end

local function grupoNormal()
    return juegoFalso({ ana = "t-ana", luis = "t-luis", eva = "t-eva" }, { ["t-ana"] = 3.75, ["t-luis"] = 3.75, ["t-eva"] = 3.75 })
end

prueba("la carrera rápida es la normal por el factor", function()
    igual(Paso.NORMAL, 3.75)
    igual(Paso.FACTOR, 2)
    igual(Paso.RAPIDA, 7.5)
end)

prueba("activo, todo el grupo pasa a la carrera rápida", function()
    local j = grupoNormal()
    local p = Paso.nuevo(j)
    igual(p.activo, true, "nace activo")
    local rapidos, cambiados = p.repasar()
    igual(rapidos, 3, "corren rápido")
    igual(cambiados, 3, "cambiados")
    igual(j.velocidad["t-ana"], 7.5)
    igual(j.velocidad["t-luis"], 7.5)
    igual(j.velocidad["t-eva"], 7.5)
end)

prueba("repasar otra vez no acumula ni escribe", function()
    local j = grupoNormal()
    local p = Paso.nuevo(j)
    p.repasar()
    local escritas = j.escrituras
    local rapidos, cambiados = p.repasar()
    igual(j.velocidad["t-ana"], 7.5, "no sube dos veces")
    igual(rapidos, 3)
    igual(cambiados, 0)
    igual(j.escrituras, escritas, "nada que escribir")
end)

prueba("un Lua nuevo sobre plantillas ya rápidas (otra carga) no las sube más", function()
    local j = juegoFalso({ ana = "t-ana", luis = "t-luis" }, { ["t-ana"] = 7.5, ["t-luis"] = 3.75 })
    local p = Paso.nuevo(j)
    local rapidos, cambiados = p.repasar()
    igual(j.velocidad["t-ana"], 7.5, "se queda")
    igual(j.velocidad["t-luis"], 7.5)
    igual(rapidos, 2)
    igual(cambiados, 1, "solo el que faltaba")
end)

prueba("desactivar devuelve la carrera normal, también a quien la traía rápida de antes", function()
    local j = juegoFalso({ ana = "t-ana", luis = "t-luis" }, { ["t-ana"] = 7.5, ["t-luis"] = 3.75 })
    local p = Paso.nuevo(j)
    local rapidos, cambiados = p.activar(false)
    igual(p.activo, false)
    igual(j.velocidad["t-ana"], 3.75)
    igual(j.velocidad["t-luis"], 3.75)
    igual(rapidos, 0)
    igual(cambiados, 1)
    rapidos = p.activar(true)
    igual(rapidos, 2, "y se vuelve a encender")
    igual(j.velocidad["t-ana"], 7.5)
end)

prueba("activar acepta cualquier valor como sí o no", function()
    local p = Paso.nuevo(grupoNormal())
    p.activar(nil)
    igual(p.activo, false)
    p.activar(1)
    igual(p.activo, true)
end)

prueba("una plantilla con otra velocidad no se toca, ni al activar ni al desactivar", function()
    local j = juegoFalso({ ana = "t-ana", oso = "t-oso", caracol = "t-caracol" }, { ["t-ana"] = 3.75, ["t-oso"] = 5.0, ["t-caracol"] = 2.0 })
    local p = Paso.nuevo(j)
    local rapidos = p.repasar()
    igual(j.velocidad["t-oso"], 5.0)
    igual(j.velocidad["t-caracol"], 2.0)
    igual(rapidos, 1, "solo cuenta quien corre rápido")
    p.activar(false)
    igual(j.velocidad["t-oso"], 5.0)
    igual(j.velocidad["t-caracol"], 2.0)
end)

prueba("los decimales que pierde el juego no cuentan; una velocidad cercana sí es otra", function()
    local j = juegoFalso({ ana = "t-ana", luis = "t-luis", eva = "t-eva" }, { ["t-ana"] = 3.7500002, ["t-luis"] = 3.74, ["t-eva"] = 3.76 })
    local p = Paso.nuevo(j)
    p.repasar()
    igual(j.velocidad["t-ana"], 7.5, "3,7500002 es la normal")
    igual(j.velocidad["t-luis"], 3.74, "3,74 no")
    igual(j.velocidad["t-eva"], 3.76, "3,76 tampoco")
    j.velocidad["t-ana"] = 7.4999995
    p.activar(false)
    igual(j.velocidad["t-ana"], 3.75, "7,4999995 es la rápida")
    -- El margen es de una milésima: ni más ancho ni exacto.
    local k = juegoFalso({ ana = "t-ana", luis = "t-luis" }, { ["t-ana"] = 3.7505, ["t-luis"] = 3.7515 })
    Paso.nuevo(k).repasar()
    igual(k.velocidad["t-ana"], 7.5, "a media milésima, es la normal")
    igual(k.velocidad["t-luis"], 3.7515, "a milésima y media, no")
end)

prueba("si el juego devuelve una plantilla a la normal, el repaso la vuelve a subir", function()
    local j = grupoNormal()
    local p = Paso.nuevo(j)
    p.repasar()
    j.velocidad["t-luis"] = 3.75
    local rapidos, cambiados = p.repasar()
    igual(j.velocidad["t-luis"], 7.5)
    igual(rapidos, 3)
    igual(cambiados, 1)
end)

prueba("quien entra recibe el paso ligero solo si está activo", function()
    local j = grupoNormal()
    local p = Paso.nuevo(j)
    igual(p.entra("ana"), true)
    igual(j.velocidad["t-ana"], 7.5)
    igual(j.velocidad["t-luis"], 3.75, "solo el que entra")
    p.activo = false
    igual(p.entra("luis"), false)
    igual(j.velocidad["t-luis"], 3.75)
end)

prueba("quien sale vuelve a la carrera normal", function()
    local j = grupoNormal()
    local p = Paso.nuevo(j)
    p.repasar()
    igual(p.sale("luis"), true)
    igual(j.velocidad["t-luis"], 3.75)
    igual(j.velocidad["t-ana"], 7.5, "los demás siguen")
end)

prueba("quien sale no le quita el paso a otro del grupo con su misma plantilla", function()
    local j = juegoFalso({ ana = "t-comun", luis = "t-comun", eva = "t-eva" }, { ["t-comun"] = 3.75, ["t-eva"] = 3.75 })
    local p = Paso.nuevo(j)
    p.repasar()
    igual(p.sale("luis"), false)
    igual(j.velocidad["t-comun"], 7.5, "ana sigue corriendo")
    -- Cuando ya no está en el grupo y sale el último que la usa, sí se devuelve.
    j.miembros = { "ana", "eva" }
    igual(p.sale("ana"), true)
    igual(j.velocidad["t-comun"], 3.75)
end)

prueba("quien sale ya fuera de la lista del grupo también vuelve a la normal", function()
    local j = grupoNormal()
    local p = Paso.nuevo(j)
    p.repasar()
    j.miembros = { "ana", "eva" }
    igual(p.sale("luis"), true)
    igual(j.velocidad["t-luis"], 3.75)
end)

prueba("un personaje que no se puede leer no rompe el repaso", function()
    local j = juegoFalso({ ana = "t-ana", fantasma = "t-nada" }, { ["t-ana"] = 3.75 })
    local p = Paso.nuevo(j)
    local rapidos, cambiados = p.repasar()
    igual(rapidos, 1)
    igual(cambiados, 1)
    igual(j.velocidad["t-nada"], nil, "no se inventa una velocidad")
    igual(p.sale("fantasma"), false)
    j.de.sinPlantilla = nil
    igual(p.sale("sinPlantilla"), false, "ni quien no tiene plantilla")
end)

prueba("los factores que se pueden elegir", function()
    igual(#Paso.FACTORES, 6)
    igual(Paso.factorValido(2), 2)
    igual(Paso.factorValido(1.25), 1.25)
    igual(Paso.factorValido(3), 3)
    igual(Paso.factorValido("1.5"), 1.5, "también escrito como texto")
    igual(Paso.factorValido(1.5000004), 1.5, "con los decimales que pierde el viaje")
    igual(Paso.factorValido(1), nil, "el uno no es paso ligero")
    igual(Paso.factorValido(4), nil)
    igual(Paso.factorValido(1.6), nil)
    igual(Paso.factorValido(nil), nil)
    igual(Paso.factorValido("rápido"), nil)
    igual(Paso.factorValido(true), nil)
end)

prueba("la carrera rápida de cada factor; con uno que no vale, la de partida", function()
    igual(Paso.rapida(1.25), 4.6875)
    igual(Paso.rapida(2), 7.5)
    igual(Paso.rapida(3), 11.25)
    igual(Paso.rapida(nil), 7.5)
    igual(Paso.rapida(7), 7.5)
end)

prueba("el factor se enseña con su velocidad, con coma y sin ceros de más", function()
    igual(Paso.textoFactor(2), "x2 (7,5 m/s)")
    igual(Paso.textoFactor(1.25), "x1,25 (4,7 m/s)")
    igual(Paso.textoFactor(1.5), "x1,5 (5,6 m/s)")
    igual(Paso.textoFactor(3), "x3 (11,3 m/s)")
    igual(Paso.textoFactor(nil), "x2 (7,5 m/s)", "sin factor, el de partida")
end)

prueba("nace con el factor de partida", function()
    igual(Paso.nuevo(grupoNormal()).factor, 2)
end)

prueba("con otro factor, el grupo corre a esa velocidad", function()
    local j = grupoNormal()
    local p = Paso.nuevo(j)
    igual(p.ponerFactor(1.5), true)
    igual(p.factor, 1.5)
    local rapidos, cambiados = p.repasar()
    igual(j.velocidad["t-ana"], 5.625)
    igual(rapidos, 3)
    igual(cambiados, 3)
end)

prueba("cambiar el factor con el grupo ya rápido lo lleva a la velocidad nueva", function()
    local j = grupoNormal()
    local p = Paso.nuevo(j)
    p.repasar()
    p.ponerFactor(3)
    local rapidos, cambiados = p.repasar()
    igual(j.velocidad["t-ana"], 11.25)
    igual(j.velocidad["t-luis"], 11.25)
    igual(rapidos, 3)
    igual(cambiados, 3)
    local escritas = j.escrituras
    rapidos, cambiados = p.repasar()
    igual(cambiados, 0, "y no vuelve a escribir")
    igual(j.escrituras, escritas)
    igual(rapidos, 3)
end)

prueba("un factor que no vale no cambia nada", function()
    local j = grupoNormal()
    local p = Paso.nuevo(j)
    igual(p.ponerFactor(10), false)
    igual(p.ponerFactor(nil), false)
    igual(p.factor, 2)
    p.repasar()
    igual(j.velocidad["t-ana"], 7.5)
end)

prueba("una plantilla que quedó rápida con otro factor se reconoce", function()
    -- Otra partida, sin reiniciar el juego: la plantilla sigue a x3 y esta partida usa x1,5.
    local j = juegoFalso({ ana = "t-ana", luis = "t-luis" }, { ["t-ana"] = 11.25, ["t-luis"] = 3.75 })
    local p = Paso.nuevo(j)
    p.ponerFactor(1.5)
    local rapidos, cambiados = p.repasar()
    igual(j.velocidad["t-ana"], 5.625, "pasa a la de esta partida")
    igual(j.velocidad["t-luis"], 5.625)
    igual(rapidos, 2)
    igual(cambiados, 2)
    -- Y apagado, vuelve a la normal aunque estuviera con otro factor.
    j.velocidad["t-ana"] = 9.375
    p.activar(false)
    igual(j.velocidad["t-ana"], 3.75)
    igual(j.velocidad["t-luis"], 3.75)
end)

prueba("solo cuenta como rápido quien corre a la velocidad elegida", function()
    local j = juegoFalso({ ana = "t-ana", oso = "t-oso" }, { ["t-ana"] = 3.75, ["t-oso"] = 5.0 })
    local p = Paso.nuevo(j)
    p.ponerFactor(1.75)
    local rapidos = p.repasar()
    igual(j.velocidad["t-ana"], 6.5625)
    igual(j.velocidad["t-oso"], 5.0, "una velocidad que no es del mod no se toca")
    igual(rapidos, 1)
end)

prueba("quien sale vuelve a la normal con cualquier factor", function()
    local j = grupoNormal()
    local p = Paso.nuevo(j)
    p.ponerFactor(2.5)
    p.repasar()
    igual(j.velocidad["t-luis"], 9.375)
    igual(p.sale("luis"), true)
    igual(j.velocidad["t-luis"], 3.75)
end)

print(string.format("%d pruebas pasadas, %d fallidas", pasadas, fallos))
if fallos > 0 then
    os.exit(1)
end
