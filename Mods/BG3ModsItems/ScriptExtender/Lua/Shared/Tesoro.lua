-- Entrega de un objeto por sus stats, con una tabla de tesoro propia.
--
-- `TemplateAddTo` da las stats que trae la plantilla. Una variante (otras stats
-- con la misma plantilla) solo sale como la crea el juego: una tabla de tesoro
-- que nombra una categoría, que nombra la stat.
--
-- Lógica pura, sin llamadas al juego: recibe un «juego» con estas funciones y
-- así se prueba fuera (tests/test_tesoro.lua).
--
-- juego.definir(categoria, tabla)  -> crea o cambia la categoría y la tabla
-- juego.marcada(destino)           -> true si el juego ya le generó tesoro
-- juego.desmarcar(destino)         -> quita esa marca; se va un instante después
-- juego.generar(destino, tabla)    -> genera la tabla en el inventario del destino
-- juego.luego(fn)                  -> ejecuta fn un instante después
-- juego.avisar(texto)              -> anota un fallo
--
-- La marca: tras generar tesoro, el juego marca al destino como «ya generado» y
-- no vuelve a generar nada ni avisa. Por eso se quita antes de cada entrega y
-- otra vez después, para dejar al personaje como estaba.
--
-- El juego no pone la marca al momento, sino uno o dos instantes después de
-- generar (medido: unos 35 ms; el objeto llega a los 100). Por eso, tras
-- generar, se espera a verla puesta antes de quitarla: quitarla antes de
-- tiempo no quita nada y el personaje se quedaría marcado.

local Tesoro = {}

-- Cuántas veces se mira si la marca se fue, o si llegó, antes de rendirse.
Tesoro.INTENTOS = 20

-- Los nombres llevan la cantidad: así una tabla tiene siempre el mismo
-- contenido y dos pedidos seguidos no se pisan. No se usan los nombres del juego
-- (`I_<stat>`), para no tocar sus datos.
function Tesoro.nombres(stat, cantidad)
    local sufijo = stat .. "_x" .. cantidad
    return "BG3MI_C_" .. sufijo, "BG3MI_" .. sufijo
end

-- La categoría: la stat pedida, tantas como se pidan. `Unique = 0` deja pedir
-- otra copia de un objeto único.
function Tesoro.categoria(stat, cantidad)
    local nombre = Tesoro.nombres(stat, cantidad)
    return {
        Category = nombre,
        Items = {
            {
                Name = stat,
                ActPart = 0,
                MinAmount = cantidad,
                MaxAmount = cantidad,
                MinLevel = 0,
                MaxLevel = 0,
                Priority = 1,
                Unique = 0,
            },
        },
    }
end

-- La tabla: una sola subtabla que da esa categoría siempre (`TotalCount = -1`).
function Tesoro.tabla(stat, cantidad)
    local categoria, nombre = Tesoro.nombres(stat, cantidad)
    return {
        Name = nombre,
        MinLevel = 0,
        MaxLevel = 0,
        CanMerge = false,
        IgnoreLevelDiff = true,
        UseTreasureGroupContainers = false,
        SubTables = {
            {
                TotalCount = -1,
                StartLevel = 0,
                EndLevel = 0,
                DropCounts = {},
                Categories = {
                    {
                        TreasureCategory = categoria,
                        Frequency = 1,
                        Common = 0,
                        Uncommon = 0,
                        Rare = 0,
                        Epic = 0,
                        Legendary = 0,
                        Divine = 0,
                        Unique = 0,
                    },
                },
            },
        },
    }
end

function Tesoro.nuevo(juego)
    local t = {}
    -- Los pedidos de cada destino van en fila: quitar la marca y generar ocupan
    -- varios instantes, y dos pedidos a la vez se estorbarían.
    local colas = {}

    local siguiente

    -- Quita la marca y llama a `hecho(true)` cuando ya no está, o a
    -- `hecho(false)` si no se va.
    local function sinMarca(destino, hecho)
        if not juego.marcada(destino) then
            hecho(true)
            return
        end
        juego.desmarcar(destino)
        local intentos = 0
        local function mirar()
            intentos = intentos + 1
            if not juego.marcada(destino) then
                hecho(true)
            elseif intentos >= Tesoro.INTENTOS then
                hecho(false)
            else
                juego.luego(mirar)
            end
        end
        juego.luego(mirar)
    end

    -- Espera a que el juego ponga la marca y llama a `hecho(true)`, o a
    -- `hecho(false)` si no llega: el juego no generó nada.
    local function conMarca(destino, hecho)
        local intentos = 0
        local function mirar()
            intentos = intentos + 1
            if juego.marcada(destino) then
                hecho(true)
            elseif intentos >= Tesoro.INTENTOS then
                hecho(false)
            else
                juego.luego(mirar)
            end
        end
        juego.luego(mirar)
    end

    local function terminar(destino)
        table.remove(colas[destino], 1)
        if #colas[destino] == 0 then
            colas[destino] = nil
        else
            siguiente(destino)
        end
    end

    siguiente = function(destino)
        local pedido = colas[destino][1]
        sinMarca(destino, function(libre)
            if not libre then
                juego.avisar("no se pudo entregar " .. pedido.stat .. ": el juego no suelta la marca de tesoro")
                terminar(destino)
                return
            end
            -- Se define cada vez: las tablas viven en la memoria del juego y no
            -- se guardan con la partida, y definirla de nuevo no cambia nada.
            local _, tabla = Tesoro.nombres(pedido.stat, pedido.cantidad)
            juego.definir(Tesoro.categoria(pedido.stat, pedido.cantidad), Tesoro.tabla(pedido.stat, pedido.cantidad))
            juego.generar(destino, tabla)
            -- El juego pone la marca poco después: se espera a verla y se quita
            -- antes de seguir con el siguiente pedido.
            conMarca(destino, function(puesta)
                if not puesta then
                    juego.avisar("el juego no generó " .. pedido.stat)
                    terminar(destino)
                    return
                end
                sinMarca(destino, function(libre)
                    if not libre then
                        juego.avisar("tras entregar " .. pedido.stat .. ", el juego no suelta la marca de tesoro")
                    end
                    terminar(destino)
                end)
            end)
        end)
    end

    -- Pide `cantidad` objetos con las stats `stat` para `destino`.
    function t.entregar(destino, stat, cantidad)
        local cola = colas[destino]
        if cola == nil then
            cola = {}
            colas[destino] = cola
        end
        cola[#cola + 1] = { stat = stat, cantidad = cantidad }
        if #cola == 1 then
            siguiente(destino)
        end
    end

    -- Cuántos pedidos quedan por entregar a ese destino.
    function t.pendientes(destino)
        return colas[destino] and #colas[destino] or 0
    end

    return t
end

return Tesoro
