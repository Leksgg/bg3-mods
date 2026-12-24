-- Pruebas del menú de mods, sin el juego: luajit tests/test_menu.lua
-- (desde la raíz del repositorio).
--
-- La primera parte prueba el registro (lógica pura). La segunda carga los
-- mods de verdad en un juego de mentira (tests/juego_falso.lua) y maneja el
-- menú de punta a punta: abrirlo, leer el estado de cada mod y cambiarlo.

local Registro = dofile("Mods/BG3Menu/ScriptExtender/Lua/Shared/Registro.lua")
local Falso = dofile("tests/juego_falso.lua")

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

local function nada() end

local function seccion(extra)
    local s = {
        titulo = "Mod de prueba",
        controles = { { tipo = "interruptor", clave = "activo", nombre = "Activo" } },
        leer = nada,
        cambiar = nada,
    }
    for clave, valor in pairs(extra or {}) do
        s[clave] = valor
    end
    return s
end

-- ---------------------------------------------------------------- el registro

prueba("un control de cada tipo, bien escrito, vale", function()
    igual(Registro.controlValido({ tipo = "interruptor", clave = "activo", nombre = "Activo" }), true)
    igual(Registro.controlValido({ tipo = "entero", clave = "p", nombre = "Probabilidad", min = 0, max = 100 }), true)
    igual(Registro.controlValido({ tipo = "opcion", clave = "v", nombre = "Velocidad", opciones = { { valor = 2, nombre = "x2" } } }), true)
    igual(Registro.controlValido({ tipo = "boton", nombre = "Probar", pulsar = nada }), true)
    igual(Registro.controlValido({ tipo = "texto", nombre = "Una explicación" }), true)
end)

prueba("un control sin nombre, sin clave o de un tipo desconocido no vale", function()
    igual(Registro.controlValido(nil), false)
    igual(Registro.controlValido("Activo"), false)
    igual(Registro.controlValido({ tipo = "interruptor", clave = "activo" }), false, "sin nombre")
    igual(Registro.controlValido({ tipo = "interruptor", clave = "activo", nombre = "" }), false, "nombre vacío")
    igual(Registro.controlValido({ tipo = "interruptor", nombre = "Activo" }), false, "sin clave")
    igual(Registro.controlValido({ tipo = "rueda", clave = "x", nombre = "Rueda" }), false, "tipo desconocido")
    igual(Registro.controlValido({ clave = "x", nombre = "Sin tipo" }), false)
end)

prueba("un entero necesita límites enteros y en orden", function()
    igual(Registro.controlValido({ tipo = "entero", clave = "p", nombre = "P", min = 0 }), false, "sin máximo")
    igual(Registro.controlValido({ tipo = "entero", clave = "p", nombre = "P", min = 10, max = 5 }), false, "al revés")
    igual(Registro.controlValido({ tipo = "entero", clave = "p", nombre = "P", min = 0.5, max = 5 }), false, "con decimales")
    igual(Registro.controlValido({ tipo = "entero", clave = "p", nombre = "P", min = 5, max = 5 }), true, "un solo valor")
end)

prueba("una opción necesita una lista con valor y nombre; un botón, qué hacer", function()
    igual(Registro.controlValido({ tipo = "opcion", clave = "v", nombre = "V" }), false, "sin lista")
    igual(Registro.controlValido({ tipo = "opcion", clave = "v", nombre = "V", opciones = {} }), false, "lista vacía")
    igual(Registro.controlValido({ tipo = "opcion", clave = "v", nombre = "V", opciones = { { valor = 1 } } }), false, "sin nombre")
    igual(Registro.controlValido({ tipo = "opcion", clave = "v", nombre = "V", opciones = { { nombre = "uno" } } }), false, "sin valor")
    igual(Registro.controlValido({ tipo = "opcion", clave = "v", nombre = "V", opciones = { { valor = false, nombre = "no" } } }), true, "el valor puede ser «no»")
    igual(Registro.controlValido({ tipo = "boton", nombre = "Probar" }), false, "botón sin función")
end)

prueba("una sección necesita título y controles válidos", function()
    igual(Registro.seccionValida(seccion()), true)
    igual(Registro.seccionValida(nil), false)
    igual(Registro.seccionValida(seccion({ titulo = "" })), false, "sin título")
    igual(Registro.seccionValida({ titulo = "Sin controles" }), false)
    igual(Registro.seccionValida(seccion({ controles = { { tipo = "rueda", nombre = "x" } } })), false, "un control malo")
end)

prueba("con controles que guardan un valor hacen falta leer y cambiar", function()
    local sinLeer = seccion()
    sinLeer.leer = nil
    igual(Registro.seccionValida(sinLeer), false)
    local sinCambiar = seccion()
    sinCambiar.cambiar = nil
    igual(Registro.seccionValida(sinCambiar), false)
    igual(Registro.seccionValida(seccion({ leer = "ahora" })), false, "leer que no es una función")
    -- Solo botones y textos: no hace falta ninguna de las dos.
    igual(Registro.seccionValida({ titulo = "Botones", controles = { { tipo = "boton", nombre = "Ir", pulsar = nada } } }), true)
    igual(Registro.seccionValida({ titulo = "Botones", leer = 3, controles = { { tipo = "boton", nombre = "Ir", pulsar = nada } } }), false)
end)

prueba("las secciones salen por orden, y sin orden van al final por título", function()
    local lista = Registro.secciones({
        ModC = { SeccionMenu = seccion({ titulo = "Tercero", orden = 30 }) },
        ModA = { SeccionMenu = seccion({ titulo = "Primero", orden = 10 }) },
        ModZ = { SeccionMenu = seccion({ titulo = "Zeta" }) },
        ModY = { SeccionMenu = seccion({ titulo = "Alfa" }) },
        ModB = { SeccionMenu = seccion({ titulo = "Segundo", orden = 20 }) },
    })
    igual(#lista, 5)
    igual(lista[1].seccion.titulo, "Primero")
    igual(lista[1].mod, "ModA", "guarda de qué mod es")
    igual(lista[2].seccion.titulo, "Segundo")
    igual(lista[3].seccion.titulo, "Tercero")
    igual(lista[4].seccion.titulo, "Alfa")
    igual(lista[5].seccion.titulo, "Zeta")
end)

prueba("dos secciones iguales en orden y título se ordenan por mod", function()
    local lista = Registro.secciones({
        ModB = { SeccionMenu = seccion({ orden = 1 }) },
        ModA = { SeccionMenu = seccion({ orden = 1 }) },
    })
    igual(lista[1].mod, "ModA")
    igual(lista[2].mod, "ModB")
end)

prueba("los mods sin sección no salen; los de sección mala se avisan", function()
    local lista, rechazados = Registro.secciones({
        SinNada = { otraCosa = 1 },
        NoEsTabla = "texto",
        Roto = { SeccionMenu = { titulo = "Sin controles" } },
        Roto2 = { SeccionMenu = 7 },
        Bueno = { SeccionMenu = seccion() },
    })
    igual(#lista, 1)
    igual(lista[1].mod, "Bueno")
    igual(#rechazados, 2)
    igual(rechazados[1], "Roto")
    igual(rechazados[2], "Roto2")
    local vacia, ninguno = Registro.secciones(nil)
    igual(#vacia, 0)
    igual(#ninguno, 0)
end)

prueba("la sección se lee del propio mod, no de lo que hereda", function()
    -- En el juego, lo que un mod no tiene se busca en los globales de todos.
    local heredada = setmetatable({}, { __index = { SeccionMenu = seccion() } })
    local lista = Registro.secciones({ Heredada = heredada })
    igual(#lista, 0)
end)

prueba("un entero se redondea y se queda dentro de sus límites", function()
    local control = { tipo = "entero", clave = "p", nombre = "P", min = 0, max = 100 }
    igual(Registro.entero(control, 25), 25)
    igual(Registro.entero(control, 12.5), 13)
    igual(Registro.entero(control, 12.4), 12)
    igual(Registro.entero(control, "40"), 40)
    igual(Registro.entero(control, -3), 0)
    igual(Registro.entero(control, 250), 100)
    igual(Registro.entero(control, 0), 0)
    igual(Registro.entero(control, 100), 100)
    igual(Registro.entero(control, nil), nil)
    igual(Registro.entero(control, "mucho"), nil)
    igual(Registro.entero(control, 0 / 0), nil)
end)

prueba("una opción se busca por su valor y se cuenta desde cero", function()
    local control = { tipo = "opcion", clave = "v", nombre = "V", opciones = {
        { valor = 1.25, nombre = "x1,25" },
        { valor = 2, nombre = "x2" },
        { valor = "Rare", nombre = "Rara" },
    } }
    igual(Registro.indice(control, 1.25), 0)
    igual(Registro.indice(control, 2), 1)
    igual(Registro.indice(control, "Rare"), 2)
    igual(Registro.indice(control, 1.2500001), 0, "un decimal que perdió precisión")
    igual(Registro.indice(control, 1.26), nil)
    igual(Registro.indice(control, "2"), nil, "un texto no es un número")
    igual(Registro.indice(control, nil), nil)
    igual(Registro.valor(control, 0), 1.25)
    igual(Registro.valor(control, 2), "Rare")
    igual(Registro.valor(control, 3), nil)
    igual(Registro.valor(control, -1), nil)
    igual(Registro.valor(control, nil), nil)
    local nombres = Registro.nombres(control)
    igual(#nombres, 3)
    igual(nombres[1], "x1,25")
    igual(nombres[3], "Rara")
end)

prueba("la etiqueta distingue controles con el mismo nombre", function()
    local activo = { tipo = "interruptor", clave = "activo", nombre = "Activo" }
    igual(Registro.etiqueta("BG3DadoTrucado", activo, 1), "Activo##BG3DadoTrucado.activo")
    igual(Registro.etiqueta("BG3PasoLigero", activo, 1), "Activo##BG3PasoLigero.activo")
    igual(Registro.etiqueta("BG3Reunion", { tipo = "boton", nombre = "Reunir", pulsar = nada }, 3), "Reunir##BG3Reunion.3")
end)

-- ------------------------------------------- el menú con los mods de verdad

local ANA = "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa"
local LUIS = "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb"

-- Lo que el botín leería del juego: dos objetos por rareza.
local function fuenteDeBotin()
    local rarezas = { "Common", "Uncommon", "Rare", "VeryRare", "Legendary" }
    local objetos, stats = {}, {}
    for _, rareza in ipairs(rarezas) do
        for n = 1, 2 do
            local plantilla = string.format("plantilla-%s-%d", rareza, n)
            objetos[#objetos + 1] = { plantilla = plantilla, stat = "S_" .. plantilla, tipo = "Weapon" }
            stats["S_" .. plantilla] = { Slot = "Melee Main Weapon", Rarity = rareza }
        end
    end
    return {
        objetos = function() return objetos end,
        stat = function(nombre) return stats[nombre] end,
        nombre = function(plantilla) return "Espada " .. plantilla end,
        historia = function() return false end,
    }
end

-- Lo que la arena leería del juego.
local function fuenteDeArena()
    return {
        criaturas = function()
            return { { plantilla = "p-goblin", nombre = "Goblin guerrero", stat = "Goblin_Melee", nivel = 1 } }
        end,
        esCriatura = function(plantilla) return plantilla == "p-goblin" end,
    }
end

local MODS = { "BG3Arena", "BG3BotinSorpresa", "BG3DadoTrucado", "BG3Menu", "BG3ModsItems", "BG3PasoLigero", "BG3Reunion" }

local function juego()
    local mundo = Falso.nuevo({
        grupo = { ANA, LUIS },
        sustitutos = {
            ["BG3BotinSorpresa/Shared/Fuente.lua"] = fuenteDeBotin(),
            ["BG3Arena/Shared/Fuente.lua"] = fuenteDeArena(),
        },
    })
    for _, modulo in ipairs(MODS) do
        mundo.cargar(modulo)
    end
    return mundo
end

-- Abre el menú y devuelve la ventana y la sección de cada mod por su título.
local function abrir(mundo)
    mundo.atajo("M")
    local ventana = mundo.ventanas["Menú de mods"]
    assert(ventana ~= nil, "el atajo no abrió el menú")
    local secciones = {}
    for _, hijo in ipairs(ventana.hijos) do
        if hijo.tipo == "cabecera" then
            secciones[#secciones + 1] = hijo
            secciones[hijo.Label] = hijo
        end
    end
    return ventana, secciones
end

local function sinErrores(mundo)
    igual(table.concat(mundo.errores, " | "), "", "errores en el registro")
    igual(table.concat(mundo.avisos, " | "), "", "avisos en el registro")
end

prueba("los seis mods salen en el menú, en su orden y sin errores", function()
    local mundo = juego()
    local lista, rechazados = Registro.secciones(mundo.mods)
    igual(#rechazados, 0, "secciones rechazadas")
    igual(#lista, 6)
    local _, secciones = abrir(mundo)
    igual(#secciones, 6)
    igual(secciones[1].Label, "Objetos a pedido")
    igual(secciones[2].Label, "Dado trucado")
    igual(secciones[3].Label, "Paso ligero")
    igual(secciones[4].Label, "Reunión")
    igual(secciones[5].Label, "Botín sorpresa")
    igual(secciones[6].Label, "Arena")
    for _, cabecera in ipairs(secciones) do
        igual(cabecera.DefaultOpen, true, cabecera.Label .. " abierta")
        assert(string.find(Falso.textos(cabecera), "Atajo: Ctrl + Shift + letra", 1, true), cabecera.Label .. " dice su atajo")
    end
    sinErrores(mundo)
end)

prueba("al abrirse enseña cómo está cada mod", function()
    local mundo = juego()
    local _, s = abrir(mundo)
    igual(Falso.buscar(s["Dado trucado"], "casilla", "Activo").Checked, true)
    assert(string.find(Falso.textos(s["Dado trucado"]), "Las tiradas de tu grupo salen 20.", 1, true))

    igual(Falso.buscar(s["Paso ligero"], "casilla", "Activo").Checked, true)
    local velocidad = Falso.buscar(s["Paso ligero"], "lista", "Velocidad")
    igual(#velocidad.Options, 6)
    igual(velocidad.Options[velocidad.SelectedIndex + 1], "x2 (7,5 m/s)")
    assert(string.find(Falso.textos(s["Paso ligero"]), "2 personaje(s) del grupo a paso ligero.", 1, true))

    local botin = s["Botín sorpresa"]
    igual(Falso.buscar(botin, "casilla", "Activo").Checked, true)
    igual(Falso.buscar(botin, "deslizador", "Probabilidad por enemigo").Value[1], 25)
    igual(Falso.buscar(botin, "deslizador", "Común").Value[1], 40)
    igual(Falso.buscar(botin, "deslizador", "Poco común").Value[1], 30)
    igual(Falso.buscar(botin, "deslizador", "Rara").Value[1], 18)
    igual(Falso.buscar(botin, "deslizador", "Muy rara").Value[1], 9)
    igual(Falso.buscar(botin, "deslizador", "Legendaria").Value[1], 3)
    local jefe = Falso.buscar(botin, "lista", "Rareza mínima de jefe")
    igual(jefe.Options[jefe.SelectedIndex + 1], "Rara")
    assert(string.find(Falso.textos(botin), "10 objetos del juego pueden caer.", 1, true))
    sinErrores(mundo)
end)

prueba("cada control tiene una etiqueta distinta", function()
    local mundo = juego()
    local ventana = abrir(mundo)
    local vistas = {}
    local function recorrer(nodo)
        for _, hijo in ipairs(nodo.hijos) do
            if hijo.tipo ~= "texto" and hijo.tipo ~= "cabecera" then
                igual(vistas[hijo.Label], nil, "etiqueta repetida: " .. hijo.Label)
                vistas[hijo.Label] = true
            end
            recorrer(hijo)
        end
    end
    recorrer(ventana)
end)

prueba("la casilla del dado lo apaga y lo enciende en la partida", function()
    local mundo = juego()
    local _, s = abrir(mundo)
    local casilla = Falso.buscar(s["Dado trucado"], "casilla", "Activo")
    mundo.ordenes = {}
    casilla.Checked = false
    casilla.OnChange(casilla, false)
    igual(mundo.servidor.BG3DadoTrucado.PersistentVars.activo, false, "guardado con la partida")
    igual(#mundo.ordenesDe("RemoveBoosts"), 10, "cinco efectos menos a cada uno de los dos")
    mundo.esperar()
    igual(#mundo.ordenesDe("AddBoosts"), 0, "apagado no pone ninguno")
    igual(casilla.Checked, false)
    assert(string.find(Falso.textos(s["Dado trucado"]), "Las tiradas son normales.", 1, true))

    casilla.Checked = true
    casilla.OnChange(casilla, true)
    mundo.esperar()
    igual(mundo.servidor.BG3DadoTrucado.PersistentVars.activo, true)
    igual(#mundo.ordenesDe("AddBoosts"), 10, "cinco efectos a cada uno")
    sinErrores(mundo)
end)

prueba("marcar la casilla del dado como ya estaba no toca los efectos", function()
    local mundo = juego()
    local _, s = abrir(mundo)
    local casilla = Falso.buscar(s["Dado trucado"], "casilla", "Activo")
    mundo.ordenes = {}
    casilla.OnChange(casilla, true)
    mundo.esperar()
    igual(#mundo.ordenes, 0)
end)

prueba("la casilla vale aunque el juego no diga el valor al avisar del cambio", function()
    local mundo = juego()
    local _, s = abrir(mundo)
    local casilla = Falso.buscar(s["Dado trucado"], "casilla", "Activo")
    casilla.Checked = false
    casilla.OnChange(casilla)
    igual(mundo.servidor.BG3DadoTrucado.PersistentVars.activo, false)
end)

prueba("la velocidad del paso ligero se elige en la lista", function()
    local mundo = juego()
    local _, s = abrir(mundo)
    igual(mundo.velocidad[ANA], 7.5, "al leer el estado el grupo ya corre al doble")
    local lista = Falso.buscar(s["Paso ligero"], "lista", "Velocidad")
    lista.SelectedIndex = 5
    lista.OnChange(lista, 5)
    igual(mundo.servidor.BG3PasoLigero.PersistentVars.factor, 3, "guardado con la partida")
    igual(mundo.velocidad[ANA], 11.25)
    igual(mundo.velocidad[LUIS], 11.25)
    igual(lista.Options[lista.SelectedIndex + 1], "x3 (11,3 m/s)")
    lista.SelectedIndex = 0
    lista.OnChange(lista, 0)
    igual(mundo.velocidad[ANA], 4.6875)
    assert(string.find(Falso.textos(s["Paso ligero"]), "2 personaje(s) del grupo a paso ligero.", 1, true))

    local casilla = Falso.buscar(s["Paso ligero"], "casilla", "Activo")
    casilla.Checked = false
    casilla.OnChange(casilla, false)
    igual(mundo.velocidad[ANA], 3.75, "apagado, a la normal")
    igual(mundo.velocidad[LUIS], 3.75)
    assert(string.find(Falso.textos(s["Paso ligero"]), "El grupo corre a la velocidad normal.", 1, true))
    igual(lista.Options[lista.SelectedIndex + 1], "x1,25 (4,7 m/s)", "la velocidad elegida se conserva")
    sinErrores(mundo)
end)

prueba("un deslizador del botín manda el valor cuando se deja de mover", function()
    local mundo = juego()
    local _, s = abrir(mundo)
    local guardado = mundo.servidor.BG3BotinSorpresa.PersistentVars
    local deslizador = Falso.buscar(s["Botín sorpresa"], "deslizador", "Probabilidad por enemigo")
    -- Se cuentan los valores que el menú manda al mod.
    local mandados = {}
    local seccion = mundo.mods.BG3BotinSorpresa.SeccionMenu
    local cambiar = seccion.cambiar
    seccion.cambiar = function(clave, valor, listo)
        mandados[#mandados + 1] = valor
        cambiar(clave, valor, listo)
    end
    for _, paso in ipairs({ 30, 45, 60 }) do
        deslizador.Value = { paso, 0, 0, 0 }
        deslizador.OnChange(deslizador, deslizador.Value)
    end
    igual(guardado.probabilidad, nil, "mientras se arrastra no manda nada")
    mundo.esperar()
    igual(#mandados, 1, "manda un solo valor")
    igual(mandados[1], 60, "el último")
    igual(guardado.probabilidad, 60)
    igual(deslizador.Value[1], 60)
    sinErrores(mundo)
end)

prueba("los pesos y la rareza de jefe del botín se cambian desde el menú", function()
    local mundo = juego()
    local _, s = abrir(mundo)
    local guardado = mundo.servidor.BG3BotinSorpresa.PersistentVars
    local legendaria = Falso.buscar(s["Botín sorpresa"], "deslizador", "Legendaria")
    legendaria.Value = { 50, 0, 0, 0 }
    legendaria.OnChange(legendaria, legendaria.Value)
    mundo.esperar()
    igual(guardado.pesos.Legendary, 50)
    igual(guardado.pesos.Common, 40, "los demás se guardan como estaban")
    igual(Falso.buscar(s["Botín sorpresa"], "deslizador", "Común").Value[1], 40)

    local jefe = Falso.buscar(s["Botín sorpresa"], "lista", "Rareza mínima de jefe")
    jefe.SelectedIndex = 4
    jefe.OnChange(jefe, 4)
    igual(guardado.desdeJefe, "Legendary")
    igual(jefe.Options[jefe.SelectedIndex + 1], "Legendaria")

    local casilla = Falso.buscar(s["Botín sorpresa"], "casilla", "Activo")
    casilla.Checked = false
    casilla.OnChange(casilla, false)
    igual(guardado.activo, false)
    sinErrores(mundo)
end)

prueba("el botón de prueba del botín da un objeto a quien controlas y lo dice", function()
    local mundo = juego()
    local _, s = abrir(mundo)
    mundo.ordenes = {}
    Falso.buscar(s["Botín sorpresa"], "boton", "Dar un botín de prueba").OnClick()
    local dadas = mundo.ordenesDe("TemplateAddTo")
    igual(#dadas, 1)
    igual(dadas[1][1], "plantilla-Common-1", "con el dado en cero, el primero de la reserva")
    igual(dadas[1][2], ANA)
    assert(string.find(Falso.textos(s["Botín sorpresa"]), "Botín sorpresa: Espada plantilla-Common-1 (Común)", 1, true), "el menú dice qué cayó")
    local aviso = mundo.ventanas["Botín sorpresa"]
    assert(aviso ~= nil and string.find(Falso.textos(aviso), "Espada plantilla-Common-1", 1, true), "y sale el aviso de siempre")
    sinErrores(mundo)
end)

prueba("el botón de la reunión trae al grupo", function()
    local mundo = juego()
    local _, s = abrir(mundo)
    mundo.ordenes = {}
    Falso.buscar(s["Reunión"], "boton", "Reunir al grupo aquí").OnClick()
    local viajes = mundo.ordenesDe("TeleportTo")
    igual(#viajes, 1)
    igual(viajes[1][1], LUIS)
    igual(viajes[1][2], ANA)
    assert(string.find(Falso.textos(s["Reunión"]), "Grupo reunido: 1 personaje(s) a tu lado.", 1, true))
    sinErrores(mundo)
end)

prueba("el atajo cierra el menú y al volver a abrirlo se pone al día", function()
    local mundo = juego()
    local ventana, s = abrir(mundo)
    igual(ventana.Open, true)
    mundo.atajo("M")
    igual(ventana.Open, false)
    -- Con el menú cerrado, el atajo del propio dado lo apaga.
    mundo.atajo("D")
    mundo.atajo("M")
    igual(ventana.Open, true)
    igual(mundo.ventanas["Menú de mods"], ventana, "es la misma ventana")
    igual(Falso.buscar(s["Dado trucado"], "casilla", "Activo").Checked, false)
end)

prueba("el botón «Actualizar» vuelve a leer el estado", function()
    local mundo = juego()
    local ventana, s = abrir(mundo)
    mundo.atajo("B")
    igual(Falso.buscar(s["Botín sorpresa"], "casilla", "Activo").Checked, true, "el menú aún no lo sabe")
    Falso.buscar(ventana, "boton", "Actualizar").OnClick()
    igual(Falso.buscar(s["Botín sorpresa"], "casilla", "Activo").Checked, false)
end)

prueba("si un mod no contesta, su sección lo dice y las demás siguen", function()
    local mundo = juego()
    mundo.sinServidor.BG3PasoLigero = true
    local _, s = abrir(mundo)
    assert(string.find(Falso.textos(s["Paso ligero"]), "Sin respuesta del juego.", 1, true))
    igual(Falso.buscar(s["Dado trucado"], "casilla", "Activo").Checked, true)
    assert(string.find(Falso.textos(s["Dado trucado"]), "Las tiradas de tu grupo salen 20.", 1, true))
end)

prueba("sin ningún mod con ajustes, el menú lo dice", function()
    local mundo = Falso.nuevo()
    mundo.cargar("BG3Menu")
    local ventana, secciones = abrir(mundo)
    igual(#secciones, 0)
    assert(string.find(Falso.textos(ventana), "No hay ningún mod instalado", 1, true))
    sinErrores(mundo)
end)

prueba("una sección mal escrita se avisa en el registro y no rompe el menú", function()
    local mundo = juego()
    mundo.mods.ModRoto = { SeccionMenu = { titulo = "Rota" } }
    local _, secciones = abrir(mundo)
    igual(#secciones, 6)
    igual(#mundo.avisos, 1)
    assert(string.find(mundo.avisos[1], "ModRoto", 1, true))
end)

prueba("una sección que falla al dibujarse no deja a las demás sin salir", function()
    local mundo = juego()
    Falso.cabecerasRotas["Paso ligero"] = true
    local ok, err = pcall(function()
        local _, secciones = abrir(mundo)
        igual(#secciones, 5)
        igual(secciones["Paso ligero"], nil)
        igual(Falso.buscar(secciones["Dado trucado"], "casilla", "Activo").Checked, true)
        igual(Falso.buscar(secciones["Botín sorpresa"], "deslizador", "Probabilidad por enemigo").Value[1], 25)
        igual(#mundo.errores, 1, "queda en el registro")
        assert(string.find(mundo.errores[1], "dibujar la sección de BG3PasoLigero", 1, true), mundo.errores[1])
    end)
    Falso.cabecerasRotas["Paso ligero"] = nil
    assert(ok, err)
end)

prueba("un mod que falla al leer su estado lo dice en su sección y queda en el registro", function()
    local mundo = juego()
    mundo.mods.BG3DadoTrucado.SeccionMenu.leer = function()
        error("canal roto")
    end
    local _, s = abrir(mundo)
    assert(string.find(Falso.textos(s["Dado trucado"]), "Sin respuesta del juego.", 1, true))
    igual(#mundo.errores, 1)
    assert(string.find(mundo.errores[1], "leer el estado de BG3DadoTrucado", 1, true), mundo.errores[1])
    igual(Falso.buscar(s["Paso ligero"], "casilla", "Activo").Checked, true, "las demás siguen")
end)

prueba("una respuesta que llega tarde no pisa un cambio más nuevo", function()
    local mundo = juego()
    local _, s = abrir(mundo)
    -- El dado contesta cuando se le deja: se guardan las respuestas.
    local pendientes = {}
    local seccion = mundo.mods.BG3DadoTrucado.SeccionMenu
    seccion.cambiar = function(_, valor, listo)
        pendientes[#pendientes + 1] = function()
            listo({ activo = valor, nota = valor and "encendido" or "apagado" })
        end
    end
    local casilla = Falso.buscar(s["Dado trucado"], "casilla", "Activo")
    casilla.Checked = false
    casilla.OnChange(casilla, false)
    casilla.Checked = true
    casilla.OnChange(casilla, true)
    pendientes[2]()
    igual(casilla.Checked, true)
    pendientes[1]()
    igual(casilla.Checked, true, "la respuesta vieja no cuenta")
    assert(string.find(Falso.textos(s["Dado trucado"]), "encendido", 1, true))
end)

prueba("el menú no se abre con la tecla sola ni con otra", function()
    local mundo = juego()
    mundo.atajo("N")
    igual(mundo.ventanas["Menú de mods"], nil)
end)

print(string.format("%d pruebas pasadas, %d fallidas", pasadas, fallos))
if fallos > 0 then
    os.exit(1)
end
