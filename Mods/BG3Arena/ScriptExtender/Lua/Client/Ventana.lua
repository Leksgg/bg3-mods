-- La ventana de la arena: buscar una criatura del juego e invocarla, hostil,
-- junto a tu grupo. También sus atajos y su sección en el menú de mods.
--   Ctrl + Shift + la letra «a»  abre y cierra la ventana.
--   Ctrl + Shift + la letra «e»  repite la última invocación en el punto del cursor.

local Arena = Ext.Require("Shared/Arena.lua")
local Fuente = Ext.Require("Shared/Fuente.lua")
local Canal = Ext.Require("Shared/Canal.lua")

-- Filas por página. Más filas hacen lenta la ventana al redibujar.
local FILAS_POR_PAGINA = 100

-- Cuánto dura el aviso en pantalla cuando la ventana está cerrada.
local AVISO_MS = 5000

local ui = nil
local entradas = nil
local pagina = 0

-- La última criatura invocada y cuántas: lo que repite el atajo del cursor.
local ultima = nil

local aviso = nil
local turno = 0

-- Con la ventana abierta, el mensaje sale en ella; cerrada, en un aviso
-- aparte que se quita solo.
local function avisar(texto)
    if ui ~= nil and ui.ventana.Open then
        ui.aviso.Label = texto
        return
    end
    if aviso == nil then
        local ventana = Ext.IMGUI.NewWindow("Aviso de la arena")
        ventana.Closeable = true
        ventana.AlwaysAutoResize = true
        ventana.NoFocusOnAppearing = true
        -- Más abajo que los avisos de los otros mods, para que no se tapen.
        pcall(function()
            ventana:SetPos({ 60, 500 }, "FirstUseEver")
        end)
        aviso = { ventana = ventana, texto = ventana:AddText("") }
    end
    aviso.texto.Label = texto
    aviso.ventana.Open = true
    -- Solo cierra el último aviso: si llega otro antes, este turno ya no vale.
    turno = turno + 1
    local mio = turno
    Ext.Timer.WaitFor(AVISO_MS, function()
        if mio == turno and aviso ~= nil then
            aviso.ventana.Open = false
        end
    end)
end

local function personajeControlado()
    local ok, uuid = pcall(function()
        for _, entidad in ipairs(Ext.Entity.GetAllEntitiesWithComponent("ClientControl")) do
            if entidad.Uuid then
                return entidad.Uuid.EntityUuid
            end
        end
        return nil
    end)
    if ok then
        return uuid
    end
    return nil
end

-- Lo que el juego sabe del cursor; nil si no se puede leer.
local function cursor()
    local ok, datos = pcall(function()
        return Ext.ClientUI.GetPickingHelper(1).Inner
    end)
    if ok then
        return datos
    end
    return nil
end

local function ensenarEnPie(respuesta)
    if ui ~= nil and type(respuesta) == "table" then
        ui.enPie.Label = string.format("%d criatura(s) de la arena en pie.", respuesta.enPie or 0)
    end
end

-- Pide al servidor que invoque. Sin punto, aparecen junto a tu personaje.
-- `listo`, si se da, recibe el mismo texto que sale en el aviso.
local function invocar(entrada, cantidad, punto, listo)
    Canal.Arena:RequestToServer({
        accion = "invocar",
        plantilla = entrada.plantilla,
        cantidad = cantidad,
        lider = personajeControlado(),
        punto = punto,
    }, function(respuesta)
        local texto = Arena.mensaje(respuesta and respuesta.resultado, entrada.nombre)
        avisar(texto)
        ensenarEnPie(respuesta)
        if listo ~= nil then
            listo(texto)
        end
    end)
end

local function limpiar(listo)
    Canal.Arena:RequestToServer({ accion = "limpiar" }, function(respuesta)
        local texto = Arena.mensaje(respuesta and respuesta.resultado)
        avisar(texto)
        ensenarEnPie(respuesta)
        if listo ~= nil then
            listo(texto)
        end
    end)
end

local function refrescar()
    local resultado, total = Arena.buscar(entradas, ui.busqueda.Text, FILAS_POR_PAGINA, pagina * FILAS_POR_PAGINA)
    local paginas = Arena.paginas(total, FILAS_POR_PAGINA)
    -- Si el filtro deja menos páginas que la que se veía, se vuelve a la última.
    if pagina >= paginas then
        pagina = paginas - 1
        resultado, total = Arena.buscar(entradas, ui.busqueda.Text, FILAS_POR_PAGINA, pagina * FILAS_POR_PAGINA)
    end

    ui.anterior.Disabled = pagina == 0
    ui.siguiente.Disabled = pagina >= paginas - 1
    if total == 0 then
        ui.cuenta.Label = "Nada coincide con esa búsqueda."
    else
        ui.cuenta.Label = string.format("%d criaturas. Página %d de %d.", total, pagina + 1, paginas)
    end

    ui.lista:RemoveAllChildren()
    if total == 0 then
        return
    end

    local tabla = ui.lista:AddTable("Criaturas", 3)
    tabla.RowBg = true
    for _, entrada in ipairs(resultado) do
        local fila = tabla:AddRow()
        fila:AddCell():AddText(entrada.nombre)
        fila:AddCell():AddText("Nivel " .. Arena.textoNivel(entrada.nivel))
        local boton = fila:AddCell():AddButton("Invocar##" .. entrada.plantilla)
        boton.OnClick = function()
            local cantidad = Arena.cantidadValida(ui.cantidad.Value[1])
            ultima = { entrada = entrada, cantidad = cantidad }
            invocar(entrada, cantidad, nil)
        end
    end
end

-- Un cambio de búsqueda vuelve a la primera página.
local function filtrar()
    pagina = 0
    refrescar()
end

local function crear()
    local ventana = Ext.IMGUI.NewWindow("Arena")
    ventana.Closeable = true
    ventana:SetSize({ 620, 600 }, "FirstUseEver")

    ui = { ventana = ventana }
    ventana:AddText("Las criaturas aparecen junto a tu personaje y son hostiles. Matan de verdad: cuidado en modo Honor.")
    ui.busqueda = ventana:AddInputText("Buscar", "")
    ui.busqueda.Hint = "Nombre o ID (por ejemplo: goblin, araña, oso)"
    ui.cantidad = ventana:AddInputInt("Cantidad (de 1 a " .. Arena.MAX_POR_VEZ .. ")", 1)
    ui.limpiar = ventana:AddButton("Limpiar la arena")
    ui.enPie = ventana:AddText("")
    ui.enPie.SameLine = true
    ui.aviso = ventana:AddText("")
    ventana:AddSeparator()
    ui.anterior = ventana:AddButton("< Anterior")
    ui.siguiente = ventana:AddButton("Siguiente >")
    ui.siguiente.SameLine = true
    ui.cuenta = ventana:AddText("")
    ui.cuenta.SameLine = true
    ui.lista = ventana:AddChildWindow("Lista")

    ui.busqueda.OnChange = filtrar
    ui.limpiar.OnClick = function()
        limpiar()
    end
    ui.anterior.OnClick = function()
        if pagina > 0 then
            pagina = pagina - 1
            refrescar()
        end
    end
    ui.siguiente.OnClick = function()
        pagina = pagina + 1
        refrescar()
    end
end

local function preguntarEstado()
    Canal.Arena:RequestToServer({ accion = "estado" }, ensenarEnPie)
end

local function alternar()
    if entradas == nil then
        entradas = Arena.catalogo(Fuente)
        Ext.Log.Print(string.format("BG3Arena: catálogo con %d criaturas", #entradas))
    end
    if ui == nil then
        crear()
        refrescar()
        preguntarEstado()
        return
    end
    ui.ventana.Open = not ui.ventana.Open
    if ui.ventana.Open then
        preguntarEstado()
    end
end

-- Repite la última invocación en el punto al que apunta el cursor.
local function repetirEnCursor()
    if ultima == nil then
        avisar(Arena.mensaje({ ok = false, motivo = "elegir" }))
        return
    end
    local punto = Arena.punto(cursor())
    if punto == nil then
        avisar(Arena.mensaje({ ok = false, motivo = "punto" }))
        return
    end
    invocar(ultima.entrada, ultima.cantidad, punto)
end

Ext.Events.KeyInput:Subscribe(function(e)
    if e.Event ~= "KeyDown" or e.Repeat then
        return
    end
    local m = e.Modifiers
    if not ((m.LCtrl or m.RCtrl) and (m.LShift or m.RShift)) then
        return
    end
    local tecla = tostring(e.Key)
    if tecla == "A" then
        alternar()
    elseif tecla == "E" then
        repetirEnCursor()
    end
end)

Ext.RegisterConsoleCommand("arena", function()
    alternar()
end)

-- Añade a la respuesta del servidor la frase que el menú enseña como estado.
local function conNota(listo)
    return function(estado)
        if type(estado) == "table" then
            estado.nota = string.format("%d criatura(s) de la arena en pie.", estado.enPie or 0)
        end
        listo(estado)
    end
end

-- La sección de la arena en el menú de mods (BG3Menu, Ctrl + Shift + la
-- letra «m»). El menú la encuentra por el nombre «SeccionMenu»; si ese mod no
-- está instalado, esto no hace nada.
SeccionMenu = {
    titulo = "Arena",
    orden = 60,
    atajo = "Ctrl + Shift + letra a (ventana) y Ctrl + Shift + letra e (repetir en el punto del cursor)",
    descripcion = "Invoca criaturas hostiles del juego para pelear cuando quieras, y las retira después. Matan de verdad: cuidado en modo Honor.",
    controles = {
        {
            tipo = "entero",
            clave = "distancia",
            nombre = "Distancia a la que aparecen (m)",
            min = Arena.DISTANCIA_MIN,
            max = Arena.DISTANCIA_MAX,
        },
        {
            tipo = "boton",
            nombre = "Abrir o cerrar la ventana de la arena",
            pulsar = function(listo)
                alternar()
                listo()
            end,
        },
        { tipo = "boton", nombre = "Limpiar la arena", pulsar = limpiar },
    },
    leer = function(listo)
        Canal.Arena:RequestToServer({ accion = "estado" }, conNota(listo))
    end,
    cambiar = function(clave, valor, listo)
        Canal.Arena:RequestToServer({ accion = "poner", clave = clave, valor = valor }, conNota(listo))
    end,
}
