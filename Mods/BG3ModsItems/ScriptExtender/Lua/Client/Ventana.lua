-- Ventana dentro del juego: buscar un arma, armadura o pieza de equipo y
-- pedirla. Se abre y se cierra con Ctrl+Shift+O (la letra o) o Ctrl+Shift+0
-- (el cero), o con el comando de consola «!objetos».

local Catalogo = Ext.Require("Shared/Catalogo.lua")
local Fuente = Ext.Require("Shared/Fuente.lua")
local Efectos = Ext.Require("Shared/Efectos.lua")
local Canal = Ext.Require("Shared/Canal.lua")

-- Filas por página. Más filas hacen lenta la ventana al redibujar.
local FILAS_POR_PAGINA = 100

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

-- El nombre en la lista. Una variante se llama igual que la versión de su
-- plantilla, así que se marca para distinguirlas.
local function nombreVisible(entrada)
    if entrada.variante then
        return entrada.nombre .. " (variante)"
    end
    return entrada.nombre
end

local function pedir(entrada)
    local cantidad = Catalogo.cantidadValida(ui.cantidad.Value[1])
    avisar("Pidiendo " .. entrada.nombre .. "...")
    Canal.Pedido:RequestToServer({
        plantilla = entrada.plantilla,
        -- Solo las variantes se piden por sus stats.
        stat = entrada.variante and entrada.stat or nil,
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
        tooltip:AddText(nombreVisible(entrada))
        tooltip:AddText(entrada.categoria .. " - " .. entrada.rareza)
        if entrada.variante then
            tooltip:AddText("Otra versión del objeto con este nombre: mismo aspecto, otras estadísticas.").TextWrapPos = ANCHO_FICHA
        end
        tooltip:AddSeparator()
        -- Lo que hace al equiparlo: daño o armadura, efectos, pasivas y conjuros.
        local efectos = entrada.efectos or {}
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

-- Prepara cada objeto para buscar y filtrar: lo que hace (para la ficha y
-- para el buscador) y a qué características afecta. Recorre todo el catálogo
-- una sola vez, al abrir la ventana por primera vez.
local function etiquetar()
    for _, entrada in ipairs(entradas) do
        local ok, err = pcall(function()
            entrada.efectos = Efectos.lineas(Fuente.detalle(entrada), Fuente.textoDe, Catalogo.limpiarDescripcion)
            entrada.caracteristicas = Efectos.caracteristicas(Fuente.efectosEnBruto(entrada))
            Catalogo.anadirBusqueda(entrada, table.concat(entrada.efectos, " "))
        end)
        if not ok then
            entrada.efectos = entrada.efectos or {}
            Ext.Log.PrintWarning("BG3ModsItems: no se pudieron leer los efectos de " .. entrada.stat .. ": " .. tostring(err))
        end
    end
end

-- La página que se está viendo, empezando en 0.
local pagina = 0

local function refrescar()
    local texto = ui.busqueda.Text
    local cat = tipos[ui.categoria.SelectedIndex + 1]
    local rareza = Catalogo.RAREZAS[ui.rareza.SelectedIndex + 1]
    local car = CARACTERISTICAS[ui.caracteristica.SelectedIndex + 1]
    local resultado, total = Catalogo.buscar(entradas, texto, cat, rareza, FILAS_POR_PAGINA, car, pagina * FILAS_POR_PAGINA)
    local paginas = Catalogo.paginas(total, FILAS_POR_PAGINA)
    -- Si el filtro deja menos páginas que la que se veía, se vuelve a la última.
    if pagina >= paginas then
        pagina = paginas - 1
        resultado, total = Catalogo.buscar(entradas, texto, cat, rareza, FILAS_POR_PAGINA, car, pagina * FILAS_POR_PAGINA)
    end

    ui.anterior.Disabled = pagina == 0
    ui.siguiente.Disabled = pagina >= paginas - 1
    if total == 0 then
        ui.cuenta.Label = "Nada coincide con esa búsqueda."
    else
        ui.cuenta.Label = string.format("%d objetos. Página %d de %d.", total, pagina + 1, paginas)
    end

    ui.lista:RemoveAllChildren()
    if total == 0 then
        return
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
        ficha(fila:AddCell():AddText(nombreVisible(entrada)), entrada)
        fila:AddCell():AddText(entrada.categoria)
        fila:AddCell():AddText(entrada.rareza)
        local boton = fila:AddCell():AddButton("Dar##" .. entrada.id)
        boton.OnClick = function()
            pedir(entrada)
        end
    end
end

-- Un cambio de búsqueda o de filtro vuelve a la primera página.
local function filtrar()
    pagina = 0
    refrescar()
end

local function crear()
    local ventana = Ext.IMGUI.NewWindow("Objetos a pedido")
    ventana.Closeable = true
    ventana:SetSize({ 720, 600 }, "FirstUseEver")

    ui = { ventana = ventana }
    ui.busqueda = ventana:AddInputText("Buscar", "")
    ui.busqueda.Hint = "Nombre, efecto o ID (por ejemplo: fuerza, sigilo, +2)"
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
    ui.anterior = ventana:AddButton("< Anterior")
    ui.siguiente = ventana:AddButton("Siguiente >")
    ui.siguiente.SameLine = true
    ui.cuenta = ventana:AddText("")
    ui.cuenta.SameLine = true
    ui.lista = ventana:AddChildWindow("Lista")

    ui.busqueda.OnChange = filtrar
    ui.categoria.OnChange = filtrar
    ui.rareza.OnChange = filtrar
    ui.caracteristica.OnChange = filtrar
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

local function alternar()
    if entradas == nil then
        entradas = Catalogo.construir(Fuente)
        tipos = Catalogo.categoriasCon(entradas)
        etiquetar()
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

-- La sección de los objetos en el menú de mods (BG3Menu, Ctrl + Shift + la
-- letra «m»). El menú la encuentra por el nombre «SeccionMenu»; si ese mod no
-- está instalado, esto no hace nada.
SeccionMenu = {
    titulo = "Objetos a pedido",
    orden = 10,
    atajo = "Ctrl + Shift + letra o (también vale el número cero)",
    descripcion = "Una ventana para buscar cualquier arma, armadura o pieza de equipo del juego y añadirla al inventario.",
    controles = {
        {
            tipo = "boton",
            nombre = "Abrir o cerrar la ventana de objetos",
            pulsar = function(listo)
                alternar()
                listo()
            end,
        },
    },
}
