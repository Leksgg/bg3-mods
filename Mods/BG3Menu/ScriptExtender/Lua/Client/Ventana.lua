-- El menú de mods: una ventana con una sección por mod, donde se ve cómo está
-- cada uno y se cambian sus ajustes. Se abre y se cierra con Ctrl + Shift +
-- la letra «m», o con el comando «!menu» en la consola del cliente.
--
-- El menú no sabe nada de cada mod: dibuja lo que cada uno declara en su
-- «SeccionMenu» (ver Shared/Registro.lua) y le pasa los cambios.

local Registro = Ext.Require("Shared/Registro.lua")

-- Ancho al que se parten los textos largos, en píxeles.
local ANCHO_TEXTO = 500

-- Lo que se espera tras mover un deslizador antes de mandar el valor, para no
-- mandar uno por cada paso del arrastre.
local ESPERA_DESLIZADOR_MS = 300

local SIN_RESPUESTA = "Sin respuesta del juego. Con una partida cargada, pulsa «Actualizar»."

local ui = nil

local function protegido(que, fn, ...)
    local ok, err = pcall(fn, ...)
    if not ok then
        Ext.Log.PrintError("BG3Menu: fallo al " .. que .. ": " .. tostring(err))
    end
    return ok
end

-- Deja los controles de una sección como diga el estado que mandó su mod.
local function pintar(bloque, estado)
    if type(estado) ~= "table" then
        bloque.nota.Label = SIN_RESPUESTA
        return
    end
    for _, par in ipairs(bloque.pares) do
        local control, elemento = par.control, par.elemento
        local valor = estado[control.clave]
        protegido("enseñar «" .. control.nombre .. "» de " .. bloque.mod, function()
            if control.tipo == "interruptor" then
                elemento.Checked = valor == true
            elseif control.tipo == "entero" then
                local n = Registro.entero(control, valor)
                if n ~= nil then
                    elemento.Value = { n, 0, 0, 0 }
                end
            elseif control.tipo == "opcion" then
                local indice = Registro.indice(control, valor)
                if indice ~= nil then
                    elemento.SelectedIndex = indice
                end
            end
        end)
    end
    bloque.nota.Label = type(estado.nota) == "string" and estado.nota or ""
end

-- Solo vale la respuesta al último pedido de la sección: una que llega tarde
-- no pisa lo que el usuario acaba de cambiar.
local function alResponder(bloque)
    bloque.pedido = bloque.pedido + 1
    local mio = bloque.pedido
    return function(estado)
        if mio == bloque.pedido then
            pintar(bloque, estado)
        end
    end
end

local function leer(bloque)
    if bloque.seccion.leer == nil then
        return
    end
    if not protegido("leer el estado de " .. bloque.mod, bloque.seccion.leer, alResponder(bloque)) then
        bloque.nota.Label = SIN_RESPUESTA
    end
end

local function cambiar(bloque, clave, valor)
    protegido("cambiar «" .. clave .. "» de " .. bloque.mod, bloque.seccion.cambiar, clave, valor, alResponder(bloque))
end

local function anadirControl(padre, bloque, control, posicion)
    local etiqueta = Registro.etiqueta(bloque.mod, control, posicion)
    if control.tipo == "texto" then
        padre:AddText(control.nombre).TextWrapPos = ANCHO_TEXTO
    elseif control.tipo == "boton" then
        local boton = padre:AddButton(etiqueta)
        boton.OnClick = function()
            protegido("pulsar «" .. control.nombre .. "» de " .. bloque.mod, control.pulsar, function(resultado)
                bloque.aviso.Label = type(resultado) == "string" and resultado or ""
                leer(bloque)
            end)
        end
    elseif control.tipo == "interruptor" then
        local casilla = padre:AddCheckbox(etiqueta, false)
        casilla.OnChange = function(_, marcada)
            if type(marcada) ~= "boolean" then
                marcada = casilla.Checked == true
            end
            cambiar(bloque, control.clave, marcada)
        end
        bloque.pares[#bloque.pares + 1] = { control = control, elemento = casilla }
    elseif control.tipo == "entero" then
        local deslizador = padre:AddSliderInt(etiqueta, control.min, control.min, control.max)
        local turno = 0
        deslizador.OnChange = function()
            local valor = Registro.entero(control, deslizador.Value[1])
            if valor == nil then
                return
            end
            -- Lo que conteste el juego a un pedido anterior ya no vale.
            bloque.pedido = bloque.pedido + 1
            turno = turno + 1
            local mio = turno
            Ext.Timer.WaitFor(ESPERA_DESLIZADOR_MS, function()
                if mio == turno then
                    cambiar(bloque, control.clave, valor)
                end
            end)
        end
        bloque.pares[#bloque.pares + 1] = { control = control, elemento = deslizador }
    elseif control.tipo == "opcion" then
        local lista = padre:AddCombo(etiqueta)
        lista.Options = Registro.nombres(control)
        lista.SelectedIndex = 0
        lista.OnChange = function()
            local valor = Registro.valor(control, lista.SelectedIndex)
            if valor ~= nil then
                cambiar(bloque, control.clave, valor)
            end
        end
        bloque.pares[#bloque.pares + 1] = { control = control, elemento = lista }
    end
end

local function anadirSeccion(ventana, entrada)
    local seccion = entrada.seccion
    local bloque = { mod = entrada.mod, seccion = seccion, pares = {}, pedido = 0 }
    local padre = ventana:AddCollapsingHeader(seccion.titulo)
    padre.DefaultOpen = false
    if type(seccion.descripcion) == "string" then
        padre:AddText(seccion.descripcion).TextWrapPos = ANCHO_TEXTO
    end
    if type(seccion.atajo) == "string" then
        padre:AddText("Atajo: " .. seccion.atajo).TextWrapPos = ANCHO_TEXTO
    end
    bloque.nota = padre:AddText(seccion.leer ~= nil and "Leyendo..." or "")
    bloque.nota.TextWrapPos = ANCHO_TEXTO
    for posicion, control in ipairs(seccion.controles) do
        anadirControl(padre, bloque, control, posicion)
    end
    bloque.aviso = padre:AddText("")
    bloque.aviso.TextWrapPos = ANCHO_TEXTO
    return bloque
end

local function leerTodo()
    for _, bloque in ipairs(ui.bloques) do
        leer(bloque)
    end
end

local function crear()
    local ventana = Ext.IMGUI.NewWindow("Menú de mods")
    ventana.Closeable = true
    protegido("dar tamaño a la ventana", function()
        ventana:SetSize({ 560, 720 }, "FirstUseEver")
    end)

    ui = { ventana = ventana, bloques = {} }
    ventana:AddText("Ctrl + Shift + letra m abre y cierra este menú. Los cambios se guardan con la partida.").TextWrapPos = ANCHO_TEXTO
    local actualizar = ventana:AddButton("Actualizar")
    actualizar.OnClick = leerTodo

    local secciones, rechazados = Registro.secciones(Mods)
    for _, nombre in ipairs(rechazados) do
        Ext.Log.PrintWarning("BG3Menu: la sección de " .. nombre .. " no vale y no se enseña")
    end
    if #secciones == 0 then
        ventana:AddText("No hay ningún mod instalado que tenga ajustes para este menú.").TextWrapPos = ANCHO_TEXTO
    end
    for _, entrada in ipairs(secciones) do
        -- Una sección que falla al dibujarse no deja a las demás sin salir.
        protegido("dibujar la sección de " .. entrada.mod, function()
            ui.bloques[#ui.bloques + 1] = anadirSeccion(ventana, entrada)
        end)
    end
    Ext.Log.Print(string.format("BG3Menu: menú con %d sección(es)", #ui.bloques))
end

local function alternar()
    if ui == nil then
        crear()
        leerTodo()
        return
    end
    ui.ventana.Open = not ui.ventana.Open
    if ui.ventana.Open then
        leerTodo()
    end
end

Ext.Events.KeyInput:Subscribe(function(e)
    if e.Event ~= "KeyDown" or e.Repeat or tostring(e.Key) ~= "M" then
        return
    end
    local m = e.Modifiers
    if (m.LCtrl or m.RCtrl) and (m.LShift or m.RShift) then
        alternar()
    end
end)

Ext.RegisterConsoleCommand("menu", function()
    alternar()
end)
