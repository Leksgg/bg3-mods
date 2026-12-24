-- El registro del menú de mods: qué secciones hay y cómo se leen sus controles.
--
-- Cada mod que quiere salir en el menú deja, en su lado de cliente, una
-- variable global «SeccionMenu». Script Extender guarda los globales de cada
-- mod en Mods.<su ModTable>, así que el menú los encuentra recorriendo «Mods»
-- al abrirse por primera vez. No importa en qué orden se carguen los mods, y
-- un mod no necesita que el menú esté instalado.
--
-- Una sección:
--   titulo        el nombre del mod, como se enseña
--   orden         un número; las secciones salen de menor a mayor
--   atajo         el atajo de teclado del mod, con palabras (opcional)
--   descripcion   una frase sobre lo que hace (opcional)
--   controles     la lista de controles, de arriba abajo
--   leer(listo)   pide el estado al juego y llama a listo(estado)
--   cambiar(clave, valor, listo)   cambia un ajuste y llama a listo(estado)
--
-- El estado es una tabla plana: una entrada por clave de control, más «nota»,
-- una frase que el menú enseña tal cual. nil si el juego no contestó.
--
-- Un control:
--   { tipo = "interruptor", clave, nombre }             una casilla; valor booleano
--   { tipo = "entero", clave, nombre, min, max }        un deslizador; valor entero
--   { tipo = "opcion", clave, nombre, opciones }        una lista; opciones = { { valor, nombre }, ... }
--   { tipo = "boton", nombre, pulsar(listo) }           listo(texto) enseña el resultado
--   { tipo = "texto", nombre }                          una línea de explicación
--
-- Lógica pura, sin llamadas al juego: se prueba fuera (tests/test_menu.lua).

local Registro = {}

-- El nombre de la variable global que deja cada mod.
Registro.CAMPO = "SeccionMenu"

-- Las secciones sin «orden» van al final.
Registro.ORDEN_SIN_DECLARAR = 1000

local function texto(valor)
    return type(valor) == "string" and valor ~= ""
end

local function entero(valor)
    return type(valor) == "number" and valor == math.floor(valor)
end

function Registro.controlValido(control)
    if type(control) ~= "table" or not texto(control.nombre) then
        return false
    end
    if control.tipo == "texto" then
        return true
    end
    if control.tipo == "boton" then
        return type(control.pulsar) == "function"
    end
    if not texto(control.clave) then
        return false
    end
    if control.tipo == "interruptor" then
        return true
    end
    if control.tipo == "entero" then
        return entero(control.min) and entero(control.max) and control.min <= control.max
    end
    if control.tipo == "opcion" then
        if type(control.opciones) ~= "table" or #control.opciones == 0 then
            return false
        end
        for _, opcion in ipairs(control.opciones) do
            if type(opcion) ~= "table" or opcion.valor == nil or not texto(opcion.nombre) then
                return false
            end
        end
        return true
    end
    return false
end

-- Si el control guarda un valor (y no es un botón ni un texto).
function Registro.conValor(control)
    return control.tipo == "interruptor" or control.tipo == "entero" or control.tipo == "opcion"
end

function Registro.seccionValida(seccion)
    if type(seccion) ~= "table" or not texto(seccion.titulo) or type(seccion.controles) ~= "table" then
        return false
    end
    local conValor = false
    for _, control in ipairs(seccion.controles) do
        if not Registro.controlValido(control) then
            return false
        end
        conValor = conValor or Registro.conValor(control)
    end
    -- Con controles que guardan un valor hacen falta las dos funciones.
    if conValor and (type(seccion.leer) ~= "function" or type(seccion.cambiar) ~= "function") then
        return false
    end
    if seccion.leer ~= nil and type(seccion.leer) ~= "function" then
        return false
    end
    return true
end

-- Las secciones que hay en «mods» (la tabla Mods de Script Extender),
-- ordenadas. Devuelve también los nombres de los mods cuya sección no vale,
-- para avisar en el registro.
function Registro.secciones(mods)
    local lista, rechazados = {}, {}
    for nombre, mod in pairs(mods or {}) do
        if type(mod) == "table" then
            local seccion = rawget(mod, Registro.CAMPO)
            if seccion ~= nil then
                if Registro.seccionValida(seccion) then
                    lista[#lista + 1] = { mod = tostring(nombre), seccion = seccion }
                else
                    rechazados[#rechazados + 1] = tostring(nombre)
                end
            end
        end
    end
    local function orden(entrada)
        local n = entrada.seccion.orden
        return type(n) == "number" and n or Registro.ORDEN_SIN_DECLARAR
    end
    table.sort(lista, function(a, b)
        if orden(a) ~= orden(b) then
            return orden(a) < orden(b)
        end
        if a.seccion.titulo ~= b.seccion.titulo then
            return a.seccion.titulo < b.seccion.titulo
        end
        return a.mod < b.mod
    end)
    table.sort(rechazados)
    return lista, rechazados
end

-- El valor de un control «entero» como lo enseña el deslizador: redondeado y
-- dentro de sus límites. nil si no es un número.
function Registro.entero(control, valor)
    local n = tonumber(valor)
    if n == nil or n ~= n then
        return nil
    end
    n = math.floor(n + 0.5)
    if n < control.min then
        return control.min
    end
    if n > control.max then
        return control.max
    end
    return n
end

-- La posición de un valor en la lista de un control «opcion», empezando en 0
-- (como la cuenta la lista de la ventana). nil si no está.
function Registro.indice(control, valor)
    for i, opcion in ipairs(control.opciones) do
        if opcion.valor == valor then
            return i - 1
        end
        -- Un decimal puede perder precisión al viajar entre cliente y servidor.
        if type(opcion.valor) == "number" and type(valor) == "number" and math.abs(opcion.valor - valor) < 0.0001 then
            return i - 1
        end
    end
    return nil
end

-- El valor de la opción en esa posición (empezando en 0). nil si no existe.
function Registro.valor(control, indice)
    if type(indice) ~= "number" then
        return nil
    end
    local opcion = control.opciones[indice + 1]
    return opcion and opcion.valor or nil
end

-- Los nombres de las opciones, para la lista de la ventana.
function Registro.nombres(control)
    local nombres = {}
    for _, opcion in ipairs(control.opciones) do
        nombres[#nombres + 1] = opcion.nombre
    end
    return nombres
end

-- La etiqueta de un control en la ventana. Lo que va detrás de «##» no se ve:
-- solo distingue dos controles con el mismo nombre («Activo») en mods distintos.
function Registro.etiqueta(mod, control, posicion)
    return string.format("%s##%s.%s", control.nombre, tostring(mod), tostring(control.clave or posicion))
end

return Registro
