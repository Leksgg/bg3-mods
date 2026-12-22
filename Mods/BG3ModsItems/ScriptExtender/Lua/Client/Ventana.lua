-- Ventana dentro del juego: buscar un arma, armadura o pieza de equipo y
-- pedirla. Se abre y se cierra con Ctrl+Shift+O (la letra o) o Ctrl+Shift+0
-- (el cero), o con el comando de consola «!objetos».

local Catalogo = Ext.Require("Shared/Catalogo.lua")
local Fuente = Ext.Require("Shared/Fuente.lua")
local Efectos = Ext.Require("Shared/Efectos.lua")
local Canal = Ext.Require("Shared/Canal.lua")

-- Más filas hacen lenta la ventana; con 150 basta para elegir afinando la búsqueda.
local LIMITE_FILAS = 150

-- Tamaño del icono en la lista y ancho de la ficha antes de partir líneas, en píxeles.
local TAMANO_ICONO = { 40, 40 }
local ANCHO_FICHA = 380

local ui = nil
local entradas = nil
local tipos = nil -- los tipos del filtro que tienen algún objeto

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

local function avisar(texto)
    if ui then
        ui.aviso.Label = texto
    end
end

local function pedir(entrada)
    local cantidad = Catalogo.cantidadValida(ui.cantidad.Value[1])
    avisar("Pidiendo " .. entrada.nombre .. "...")
    Canal.Pedido:RequestToServer({
        plantilla = entrada.plantilla,
        cantidad = cantidad,
        destino = personajeControlado(),
    }, function(respuesta)
        if respuesta and respuesta.ok then
            avisar("Añadido al inventario: " .. entrada.nombre .. " x" .. respuesta.cantidad)
        else
            avisar((respuesta and respuesta.mensaje) or "No hubo respuesta del juego.")
        end
    end)
end

-- Ficha al pasar el ratón: nombre, tipo y rareza, lo que hace el objeto al
-- equiparlo, la leyenda del juego, el ID interno y la plantilla. Se rellena al
-- crear la fila, solo para las visibles.
local function ficha(elemento, entrada)
    local ok, err = pcall(function()
        local tooltip = elemento:Tooltip()
        tooltip:AddText(entrada.nombre)
        tooltip:AddText(entrada.categoria .. " - " .. entrada.rareza)
        tooltip:AddSeparator()
        -- Lo que hace al equiparlo: daño o armadura, efectos, pasivas y conjuros.
        -- Se calcula una vez por objeto: la ficha se crea para el icono y para el nombre.
        if entrada.efectos == nil then
            entrada.efectos = Efectos.lineas(Fuente.detalle(entrada), Fuente.textoDe, Catalogo.limpiarDescripcion)
        end
        local efectos = entrada.efectos
        for _, linea in ipairs(efectos) do
            tooltip:AddText(linea).TextWrapPos = ANCHO_FICHA
        end
        if #efectos > 0 then
            tooltip:AddSeparator()
        end
        -- La leyenda del objeto.
        local descripcion = Catalogo.limpiarDescripcion(Fuente.descripcion(entrada.plantilla))
        local texto = tooltip:AddText(descripcion or "Sin descripción en el juego.")
        texto.TextWrapPos = ANCHO_FICHA
        tooltip:AddSeparator()
        tooltip:AddText("ID: " .. entrada.stat)
        tooltip:AddText("Plantilla: " .. entrada.plantilla)
    end)
    if not ok then
        Ext.Log.PrintWarning("BG3ModsItems: no se pudo crear la ficha: " .. tostring(err))
    end
end

-- El filtro «Característica»: «Todas» y las seis.
local CARACTERISTICAS = { "Todas" }
for _, c in ipairs(Efectos.CARACTERISTICAS) do
    CARACTERISTICAS[#CARACTERISTICAS + 1] = c
end

-- Apunta en cada objeto a qué características afecta. Recorre todo el catálogo,
-- así que se hace una sola vez, la primera que se usa ese filtro.
local etiquetado = false
local function etiquetar()
    if etiquetado then
        return
    end
    for _, entrada in ipairs(entradas) do
        entrada.caracteristicas = Efectos.caracteristicas(Fuente.efectosEnBruto(entrada))
    end
    etiquetado = true
end

local function refrescar()
    local texto = ui.busqueda.Text
    local cat = tipos[ui.categoria.SelectedIndex + 1]
    local rareza = Catalogo.RAREZAS[ui.rareza.SelectedIndex + 1]
    local car = CARACTERISTICAS[ui.caracteristica.SelectedIndex + 1]
    if car ~= "Todas" then
        etiquetar()
    end
    local resultado, total = Catalogo.buscar(entradas, texto, cat, rareza, LIMITE_FILAS, car)

    ui.lista:RemoveAllChildren()
    if total == 0 then
        ui.lista:AddText("Nada coincide con esa búsqueda.")
        return
    end
    if total > #resultado then
        ui.lista:AddText(string.format("%d coincidencias; se muestran %d. Escribe más para afinar.", total, #resultado))
    else
        ui.lista:AddText(string.format("%d coincidencias.", total))
    end

    local tabla = ui.lista:AddTable("Resultados", 5)
    tabla.RowBg = true
    for _, entrada in ipairs(resultado) do
        local fila = tabla:AddRow()
        local celdaIcono = fila:AddCell()
        local icono = Fuente.icono(entrada.plantilla)
        if icono then
            -- Un icono que el juego no encuentra no debe dejar la lista a medias.
            local ok, imagen = pcall(celdaIcono.AddImage, celdaIcono, icono, TAMANO_ICONO)
            if ok and imagen then
                ficha(imagen, entrada)
            end
        end
        ficha(fila:AddCell():AddText(entrada.nombre), entrada)
        fila:AddCell():AddText(entrada.categoria)
        fila:AddCell():AddText(entrada.rareza)
        local boton = fila:AddCell():AddButton("Dar##" .. entrada.plantilla)
        boton.OnClick = function()
            pedir(entrada)
        end
    end
end

local function crear()
    local ventana = Ext.IMGUI.NewWindow("Objetos a pedido")
    ventana.Closeable = true
    ventana:SetSize({ 720, 600 }, "FirstUseEver")

    ui = { ventana = ventana }
    ui.busqueda = ventana:AddInputText("Buscar", "")
    ui.busqueda.Hint = "Nombre o ID del objeto"
    ui.categoria = ventana:AddCombo("Tipo")
    ui.categoria.Options = tipos
    ui.categoria.SelectedIndex = 0
    ui.rareza = ventana:AddCombo("Rareza")
    ui.rareza.Options = Catalogo.RAREZAS
    ui.rareza.SelectedIndex = 0
    ui.caracteristica = ventana:AddCombo("Característica")
    ui.caracteristica.Options = CARACTERISTICAS
    ui.caracteristica.SelectedIndex = 0
    ui.cantidad = ventana:AddInputInt("Cantidad", 1)
    ui.aviso = ventana:AddText("")
    ventana:AddSeparator()
    ui.lista = ventana:AddChildWindow("Lista")

    ui.busqueda.OnChange = refrescar
    ui.categoria.OnChange = refrescar
    ui.rareza.OnChange = refrescar
    ui.caracteristica.OnChange = refrescar
end

local function alternar()
    if entradas == nil then
        entradas = Catalogo.construir(Fuente)
        tipos = Catalogo.categoriasCon(entradas)
        Ext.Log.Print(string.format("BG3ModsItems: catálogo con %d objetos", #entradas))
    end
    if ui == nil then
        crear()
        refrescar()
        return
    end
    ui.ventana.Open = not ui.ventana.Open
end

-- La letra O y el cero se confunden al leerlos, así que el atajo vale con los
-- dos: la O, el cero de la fila de números y el del teclado numérico.
local TECLAS_ATAJO = { O = true, NUM_0 = true, KP_0 = true }

Ext.Events.KeyInput:Subscribe(function(e)
    if e.Event ~= "KeyDown" or e.Repeat or not TECLAS_ATAJO[tostring(e.Key)] then
        return
    end
    local m = e.Modifiers
    if (m.LCtrl or m.RCtrl) and (m.LShift or m.RShift) then
        alternar()
    end
end)

Ext.RegisterConsoleCommand("objetos", function()
    alternar()
end)
