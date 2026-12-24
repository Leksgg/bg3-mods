-- Un juego de mentira para probar cómo se conectan los mods entre sí sin
-- abrir Baldur's Gate 3: carga el Lua de cliente y de servidor de cada mod
-- con un «Ext» y un «Osi» falsos, une los canales de red de los dos lados y
-- guarda lo que cada mod dibuja en pantalla.
--
-- No prueba el Script Extender de verdad: lo que una ventana o un canal hacen
-- dentro del juego hay que verlo en el juego. Sirve para cazar lo demás:
-- nombres mal escritos, claves que no coinciden entre el menú y un mod,
-- respuestas con otra forma.
--
-- Lo usan las pruebas con dofile("tests/juego_falso.lua").

local Falso = {}

local function leerArchivo(ruta)
    local archivo = io.open(ruta, "r")
    if archivo == nil then
        return nil
    end
    local contenido = archivo:read("*a")
    archivo:close()
    return contenido
end

-- Lo que viaja entre cliente y servidor se copia, como hace la red: sin
-- funciones y sin compartir tablas.
local function copia(valor)
    if type(valor) == "function" then
        return nil
    end
    if type(valor) ~= "table" then
        return valor
    end
    local nueva = {}
    for clave, hijo in pairs(valor) do
        nueva[clave] = copia(hijo)
    end
    return nueva
end

-- Un elemento de ventana. Solo tiene los métodos que usan los mods: llamar a
-- otro es un error, y así se nota un nombre mal escrito.
local METODOS = {}

local function elemento(tipo, etiqueta)
    return setmetatable({ tipo = tipo, Label = etiqueta, hijos = {} }, {
        __index = function(_, clave)
            return METODOS[clave]
        end,
    })
end

local function anadir(padre, tipo, etiqueta)
    local hijo = elemento(tipo, etiqueta)
    padre.hijos[#padre.hijos + 1] = hijo
    return hijo
end

function METODOS.AddText(padre, texto)
    assert(type(texto) == "string", "AddText quiere un texto")
    return anadir(padre, "texto", texto)
end

function METODOS.AddButton(padre, etiqueta)
    assert(type(etiqueta) == "string", "AddButton quiere una etiqueta")
    return anadir(padre, "boton", etiqueta)
end

function METODOS.AddCheckbox(padre, etiqueta, marcada)
    assert(type(etiqueta) == "string", "AddCheckbox quiere una etiqueta")
    local casilla = anadir(padre, "casilla", etiqueta)
    casilla.Checked = marcada == true
    return casilla
end

function METODOS.AddSliderInt(padre, etiqueta, valor, minimo, maximo)
    assert(type(etiqueta) == "string", "AddSliderInt quiere una etiqueta")
    local deslizador = anadir(padre, "deslizador", etiqueta)
    deslizador.Value = { valor or 0, 0, 0, 0 }
    deslizador.Min = { minimo or 0, 0, 0, 0 }
    deslizador.Max = { maximo or 0, 0, 0, 0 }
    return deslizador
end

function METODOS.AddCombo(padre, etiqueta)
    assert(type(etiqueta) == "string", "AddCombo quiere una etiqueta")
    local lista = anadir(padre, "lista", etiqueta)
    lista.Options = {}
    lista.SelectedIndex = -1
    return lista
end

-- Las cabeceras con estos títulos fallan al crearse, para probar qué pasa
-- cuando el juego no deja dibujar algo.
Falso.cabecerasRotas = {}

function METODOS.AddCollapsingHeader(padre, etiqueta)
    assert(type(etiqueta) == "string", "AddCollapsingHeader quiere una etiqueta")
    if Falso.cabecerasRotas[etiqueta] then
        error("el juego no pudo crear la cabecera «" .. etiqueta .. "»")
    end
    return anadir(padre, "cabecera", etiqueta)
end

function METODOS.AddSeparator(padre)
    return anadir(padre, "separador", "")
end

function METODOS.AddInputText(padre, etiqueta, texto)
    assert(type(etiqueta) == "string", "AddInputText quiere una etiqueta")
    local campo = anadir(padre, "campo", etiqueta)
    campo.Text = texto or ""
    return campo
end

function METODOS.AddInputInt(padre, etiqueta, valor)
    assert(type(etiqueta) == "string", "AddInputInt quiere una etiqueta")
    local campo = anadir(padre, "numero", etiqueta)
    campo.Value = { valor or 0, 0, 0, 0 }
    return campo
end

function METODOS.AddChildWindow(padre, etiqueta)
    assert(type(etiqueta) == "string", "AddChildWindow quiere una etiqueta")
    return anadir(padre, "marco", etiqueta)
end

function METODOS.AddTable(padre, etiqueta, columnas)
    assert(type(etiqueta) == "string" and type(columnas) == "number", "AddTable quiere una etiqueta y las columnas")
    return anadir(padre, "tabla", etiqueta)
end

function METODOS.AddRow(padre)
    assert(padre.tipo == "tabla", "AddRow es de una tabla")
    return anadir(padre, "fila", "")
end

function METODOS.AddCell(padre)
    assert(padre.tipo == "fila", "AddCell es de una fila")
    return anadir(padre, "celda", "")
end

function METODOS.RemoveAllChildren(padre)
    padre.hijos = {}
end

function METODOS.SetPos() end
function METODOS.SetSize() end

-- El primer elemento de ese tipo cuya etiqueta empieza por ese texto, buscando
-- también dentro de los hijos. nil si no hay ninguno.
function Falso.buscar(raiz, tipo, etiqueta)
    for _, hijo in ipairs(raiz.hijos) do
        if hijo.tipo == tipo and string.sub(hijo.Label, 1, #etiqueta) == etiqueta then
            return hijo
        end
        local dentro = Falso.buscar(hijo, tipo, etiqueta)
        if dentro ~= nil then
            return dentro
        end
    end
    return nil
end

-- Todos los textos que hay dentro de un elemento, en una sola cadena.
function Falso.textos(raiz)
    local lineas = {}
    local function recorrer(nodo)
        for _, hijo in ipairs(nodo.hijos) do
            if hijo.tipo == "texto" then
                lineas[#lineas + 1] = hijo.Label
            end
            recorrer(hijo)
        end
    end
    recorrer(raiz)
    return table.concat(lineas, "\n")
end

-- opciones.grupo       los personajes del grupo (el primero es el anfitrión)
-- opciones.sustitutos  { ["Mod/Shared/Archivo.lua"] = valor } para no leer
--                      del juego lo que un archivo leería
function Falso.nuevo(opciones)
    opciones = opciones or {}
    local mundo = {
        grupo = opciones.grupo or { "aaaaaaaa-aaaa-aaaa-aaaa-aaaaaaaaaaaa", "bbbbbbbb-bbbb-bbbb-bbbb-bbbbbbbbbbbb" },
        mods = {},        -- lo que el cliente ve en «Mods»
        servidor = {},    -- el entorno de servidor de cada mod
        ventanas = {},
        errores = {},
        avisos = {},
        ordenes = {},     -- las llamadas a Osi que cambian algo
        velocidad = {},   -- la carrera de la plantilla de cada personaje
        posicion = {},    -- dónde está cada personaje: { x, y, z }
        criaturas = {},   -- lo que ha creado CreateAt: identificador -> { plantilla, x, y, z, muerta }
        sinSuelo = false, -- si es true, el juego no encuentra sitio libre en ningún lado
        cursor = nil,     -- lo que da el juego para el cursor: { Position = { x, y, z } }
        sinServidor = {}, -- mods cuyo servidor no contesta
    }
    local canales = {}
    local teclas = {}
    local temporizadores = {}
    for _, personaje in ipairs(mundo.grupo) do
        mundo.velocidad[personaje] = 3.75
        mundo.posicion[personaje] = { 100, 5, 200 }
    end
    local creadas = 0

    local function ordenar(nombre)
        return function(...)
            mundo.ordenes[#mundo.ordenes + 1] = { nombre = nombre, ... }
        end
    end

    local Osi = {
        DB_Players = {
            Get = function()
                local filas = {}
                for _, personaje in ipairs(mundo.grupo) do
                    filas[#filas + 1] = { personaje }
                end
                return filas
            end,
        },
        GetHostCharacter = function() return mundo.grupo[1] end,
        IsCharacter = function() return 1 end,
        IsSummon = function() return 0 end,
        IsBoss = function() return 0 end,
        IsInCombat = function() return 0 end,
        IsDead = function(quien)
            local criatura = mundo.criaturas[quien]
            return criatura ~= nil and criatura.muerta and 1 or 0
        end,
        IsPartyMember = function() return 1 end,
        CharacterGetOwner = function() return nil end,
        FindValidPosition = function(x, y, z)
            if mundo.sinSuelo then
                return nil
            end
            return x, y, z
        end,
        GetPosition = function(personaje)
            local punto = mundo.posicion[personaje]
            if punto == nil then
                return nil
            end
            return punto[1], punto[2], punto[3]
        end,
        CreateAt = function(plantilla, x, y, z, temporal, animacion, evento)
            assert(type(plantilla) == "string" and type(x) == "number" and type(y) == "number" and type(z) == "number",
                "CreateAt quiere una plantilla y tres números")
            assert(type(temporal) == "number" and type(animacion) == "number" and type(evento) == "string",
                "CreateAt quiere temporal, animación y evento")
            creadas = creadas + 1
            local criatura = string.format("criatura-%04d-0000-0000-0000-000000000000", creadas)
            mundo.criaturas[criatura] = { plantilla = plantilla, x = x, y = y, z = z, temporal = temporal }
            return criatura
        end,
        Exists = function(quien)
            return mundo.criaturas[quien] ~= nil and 1 or 0
        end,
        SetOnStage = ordenar("SetOnStage"),
        SetRelationTemporaryHostile = ordenar("SetRelationTemporaryHostile"),
        RequestDeleteTemporary = function(quien)
            mundo.criaturas[quien] = nil
        end,
        TemplateAddTo = ordenar("TemplateAddTo"),
        AddBoosts = ordenar("AddBoosts"),
        RemoveBoosts = ordenar("RemoveBoosts"),
        TeleportTo = ordenar("TeleportTo"),
        TeleportToPosition = ordenar("TeleportToPosition"),
    }

    local function canal(modulo, lado, uuid, nombre)
        local clave = uuid .. "/" .. nombre
        canales[clave] = canales[clave] or {}
        local compartido = canales[clave]
        return {
            SetRequestHandler = function(_, fn) compartido.manejador = fn end,
            SetHandler = function(_, fn) compartido.receptor = fn end,
            RequestToServer = function(_, datos, respuesta)
                assert(lado == "cliente", "RequestToServer solo existe en el cliente")
                if compartido.manejador == nil or mundo.sinServidor[modulo] then
                    respuesta(nil)
                    return
                end
                respuesta(copia(compartido.manejador(copia(datos), 1)))
            end,
            Broadcast = function(_, datos)
                assert(lado == "servidor", "Broadcast solo existe en el servidor")
                if compartido.receptor ~= nil then
                    compartido.receptor(copia(datos))
                end
            end,
        }
    end

    local function ext(modulo, carpeta, lado, uuid, entorno)
        local requeridos = {}
        local Ext = {}
        function Ext.Require(ruta)
            local sustituto = opciones.sustitutos and opciones.sustitutos[modulo .. "/" .. ruta]
            if sustituto ~= nil then
                return sustituto
            end
            if requeridos[ruta] == nil then
                local trozo = assert(loadfile(carpeta .. "/ScriptExtender/Lua/" .. ruta))
                setfenv(trozo, entorno)
                requeridos[ruta] = { trozo() }
            end
            return unpack(requeridos[ruta])
        end
        Ext.Log = {
            Print = function() end,
            PrintWarning = function(texto) mundo.avisos[#mundo.avisos + 1] = tostring(texto) end,
            PrintError = function(texto) mundo.errores[#mundo.errores + 1] = tostring(texto) end,
        }
        Ext.Net = {
            CreateChannel = function(moduloUuid, nombre)
                assert(moduloUuid == uuid, "el canal se crea con el ModuleUUID del propio mod")
                return canal(modulo, lado, uuid, nombre)
            end,
        }
        Ext.Timer = {
            WaitFor = function(_, fn) temporizadores[#temporizadores + 1] = fn end,
        }
        Ext.Events = {
            KeyInput = { Subscribe = function(_, fn) teclas[#teclas + 1] = fn end },
            GameStateChanged = { Subscribe = function() end },
        }
        Ext.Osiris = { RegisterListener = function() end }
        Ext.RegisterConsoleCommand = function() end
        Ext.Math = { Random = function() return 0 end }
        Ext.Entity = {
            GetAllEntitiesWithComponent = function()
                return { { Uuid = { EntityUuid = mundo.grupo[1] } } }
            end,
            -- Para el paso ligero: la plantilla de un personaje y su carrera.
            Get = function(personaje)
                if mundo.velocidad[personaje] == nil then
                    return nil
                end
                local plantilla = setmetatable({ Id = "plantilla-" .. personaje }, {
                    __index = function(_, campo)
                        if campo == "MovementSpeedRun" then
                            return mundo.velocidad[personaje]
                        end
                    end,
                    __newindex = function(_, campo, valor)
                        assert(campo == "MovementSpeedRun", "solo se cambia la carrera")
                        mundo.velocidad[personaje] = valor
                    end,
                })
                return { ServerCharacter = { Template = plantilla } }
            end,
        }
        Ext.ClientUI = {
            GetPickingHelper = function()
                return { Inner = mundo.cursor }
            end,
        }
        Ext.IMGUI = {
            NewWindow = function(titulo)
                assert(lado == "cliente", "las ventanas son del cliente")
                local ventana = elemento("ventana", titulo)
                ventana.Open = true
                mundo.ventanas[titulo] = ventana
                return ventana
            end,
        }
        return Ext
    end

    local function cargar(modulo, lado, arranque)
        local carpeta = "Mods/" .. modulo
        if leerArchivo(carpeta .. "/ScriptExtender/Lua/" .. arranque) == nil then
            return nil
        end
        local uuid = string.match(assert(leerArchivo(carpeta .. "/meta.lsx")), 'id="UUID"[^>]-value="([^"]+)"')
        local entorno = setmetatable({ ModuleUUID = uuid, Osi = Osi }, { __index = _G })
        entorno.Ext = ext(modulo, carpeta, lado, uuid, entorno)
        if lado == "cliente" then
            entorno.Mods = mundo.mods
        end
        local trozo = assert(loadfile(carpeta .. "/ScriptExtender/Lua/" .. arranque))
        setfenv(trozo, entorno)
        trozo()
        return entorno
    end

    -- Carga un mod en los dos lados, como hace el juego. El nombre con el que
    -- queda en «Mods» es el ModTable de su Config.json.
    function mundo.cargar(modulo)
        local config = assert(leerArchivo("Mods/" .. modulo .. "/ScriptExtender/Config.json"), "sin Config.json: " .. modulo)
        local tabla = assert(string.match(config, '"ModTable"%s*:%s*"([^"]+)"'), "sin ModTable: " .. modulo)
        mundo.servidor[tabla] = cargar(modulo, "servidor", "BootstrapServer.lua")
        mundo.mods[tabla] = cargar(modulo, "cliente", "BootstrapClient.lua")
    end

    -- Pulsa Ctrl + Shift + esa tecla.
    function mundo.atajo(tecla)
        for _, fn in ipairs(teclas) do
            fn({ Event = "KeyDown", Repeat = false, Key = tecla, Modifiers = { LCtrl = true, LShift = true } })
        end
    end

    -- Deja pasar el tiempo: ejecuta lo que estaba esperando.
    function mundo.esperar()
        local pendientes = temporizadores
        temporizadores = {}
        for _, fn in ipairs(pendientes) do
            fn()
        end
    end

    -- Las órdenes al juego con ese nombre.
    function mundo.ordenesDe(nombre)
        local lista = {}
        for _, orden in ipairs(mundo.ordenes) do
            if orden.nombre == nombre then
                lista[#lista + 1] = orden
            end
        end
        return lista
    end

    return mundo
end

return Falso
