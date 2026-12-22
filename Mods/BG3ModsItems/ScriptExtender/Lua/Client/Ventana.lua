-- Ventana dentro del juego: buscar un arma, armadura o pieza de equipo y
-- pedirla. Se abre y se cierra con Ctrl+Shift+O o con el comando de consola
-- «!objetos».

local Catalogo = Ext.Require("Shared/Catalogo.lua")
local Fuente = Ext.Require("Shared/Fuente.lua")
local Canal = Ext.Require("Shared/Canal.lua")

-- Más filas hacen lenta la ventana; con 150 basta para elegir afinando la búsqueda.
local LIMITE_FILAS = 150

local ui = nil
local entradas = nil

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

local function refrescar()
    local texto = ui.busqueda.Text
    local cat = Catalogo.CATEGORIAS[ui.categoria.SelectedIndex + 1]
    local rareza = Catalogo.RAREZAS[ui.rareza.SelectedIndex + 1]
    local resultado, total = Catalogo.buscar(entradas, texto, cat, rareza, LIMITE_FILAS)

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

    local tabla = ui.lista:AddTable("Resultados", 4)
    tabla.RowBg = true
    for _, entrada in ipairs(resultado) do
        local fila = tabla:AddRow()
        fila:AddCell():AddText(entrada.nombre)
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
    ventana:SetSize({ 640, 560 }, "FirstUseEver")

    ui = { ventana = ventana }
    ui.busqueda = ventana:AddInputText("Buscar", "")
    ui.busqueda.Hint = "Nombre del objeto"
    ui.categoria = ventana:AddCombo("Tipo")
    ui.categoria.Options = Catalogo.CATEGORIAS
    ui.categoria.SelectedIndex = 0
    ui.rareza = ventana:AddCombo("Rareza")
    ui.rareza.Options = Catalogo.RAREZAS
    ui.rareza.SelectedIndex = 0
    ui.cantidad = ventana:AddInputInt("Cantidad", 1)
    ui.aviso = ventana:AddText("")
    ventana:AddSeparator()
    ui.lista = ventana:AddChildWindow("Lista")

    ui.busqueda.OnChange = refrescar
    ui.categoria.OnChange = refrescar
    ui.rareza.OnChange = refrescar
end

local function alternar()
    if entradas == nil then
        entradas = Catalogo.construir(Fuente)
        Ext.Log.Print(string.format("BG3ModsItems: catálogo con %d objetos", #entradas))
    end
    if ui == nil then
        crear()
        refrescar()
        return
    end
    ui.ventana.Open = not ui.ventana.Open
end

Ext.Events.KeyInput:Subscribe(function(e)
    if e.Event ~= "KeyDown" or e.Repeat or e.Key ~= "O" then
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
