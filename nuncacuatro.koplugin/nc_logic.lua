-- Reglas, resolución y generación de puzzles. Lua puro (sin nada de KOReader).
-- El tablero es una lista de n*n valores: 0 vacía, 1 X, 2 O.

local Logic = {}

local X, O = 1, 2
Logic.X, Logic.O = X, O
Logic.LEVELS = { "basico", "intermedio", "avanzado" }

local cache = {}

-- Todos los grupos de 4 casillas seguidas que no pueden ser iguales.
function Logic.windows(n, diag)
    local key = n .. (diag and "d" or "")
    if cache[key] then return cache[key] end
    local dirs = { { 0, 1 }, { 1, 0 } }
    if diag then
        dirs[3] = { 1, 1 }
        dirs[4] = { 1, -1 }
    end
    local list, of = {}, {}
    for i = 1, n * n do of[i] = {} end
    for _, d in ipairs(dirs) do
        for r = 0, n - 1 do
            for c = 0, n - 1 do
                local er, ec = r + 3 * d[1], c + 3 * d[2]
                if er >= 0 and er < n and ec >= 0 and ec < n then
                    local w = {}
                    for k = 0, 3 do w[k + 1] = (r + k * d[1]) * n + (c + k * d[2]) + 1 end
                    list[#list + 1] = w
                    for k = 1, 4 do table.insert(of[w[k]], w) end
                end
            end
        end
    end
    cache[key] = { list = list, of = of }
    return cache[key]
end

-- Solver -------------------------------------------------------------------

-- Devuelve: si la ventana ya es imposible (false), o la casilla obligada y su valor.
local function checkWindow(g, w)
    local nx, no, empty = 0, 0, nil
    for k = 1, 4 do
        local v = g[w[k]]
        if v == X then nx = nx + 1
        elseif v == O then no = no + 1
        else empty = w[k] end
    end
    if nx == 4 or no == 4 then return false end
    if nx == 3 and empty then return true, empty, O end
    if no == 3 and empty then return true, empty, X end
    return true
end
Logic.checkWindow = checkWindow

-- Pone v en i y saca todas las consecuencias. false si hay contradicción.
local function assign(g, trail, W, i, v)
    g[i] = v
    trail[#trail + 1] = i
    local head = #trail
    while head <= #trail do
        for _, w in ipairs(W.of[trail[head]]) do
            local ok, cell, val = checkWindow(g, w)
            if not ok then return false end
            if cell then
                g[cell] = val
                trail[#trail + 1] = cell
            end
        end
        head = head + 1
    end
    return true
end

local function undo(g, trail, mark)
    for i = #trail, mark + 1, -1 do
        g[trail[i]] = 0
        trail[i] = nil
    end
end

local function propagateAll(g, trail, W)
    for _, w in ipairs(W.list) do
        local ok, cell, val = checkWindow(g, w)
        if not ok then return false end
        if cell and not assign(g, trail, W, cell, val) then return false end
    end
    return true
end

local function full(g)
    for i = 1, #g do
        if g[i] == 0 then return false end
    end
    return true
end

local function copy(t)
    local o = {}
    for i = 1, #t do o[i] = t[i] end
    return o
end
Logic.copy = copy

-- ¿Se resuelve deduciendo, sin adivinar?
--   depth 1: solo la regla directa (tres iguales obligan a la cuarta).
--   depth 2: además "si pongo X acá me trabo, entonces es O".
-- Lo que se resuelve así tiene por fuerza una sola solución.
function Logic.deducible(givens, n, diag, depth)
    local W = Logic.windows(n, diag)
    local g, trail = copy(givens), {}
    if not propagateAll(g, trail, W) then return false end
    if depth < 2 then return full(g) end
    local progress = true
    while progress and not full(g) do
        progress = false
        for i = 1, n * n do
            if g[i] == 0 then
                for v = X, O do
                    if g[i] == 0 then
                        local mark = #trail
                        local ok = assign(g, trail, W, i, v)
                        undo(g, trail, mark)
                        if not ok then
                            if not assign(g, trail, W, i, 3 - v) then return false end
                            progress = true
                        end
                    end
                end
            end
        end
    end
    return full(g)
end

local function shuffle(t, rnd)
    for i = #t, 2, -1 do
        local j = rnd(i)
        t[i], t[j] = t[j], t[i]
    end
    return t
end

-- Una solución completa al azar.
function Logic.randomSolution(n, diag, rnd)
    local W = Logic.windows(n, diag)
    local g, trail = {}, {}
    for i = 1, n * n do g[i] = 0 end
    local function fill(i)
        while i <= n * n and g[i] ~= 0 do i = i + 1 end
        if i > n * n then return true end
        local first = rnd(2)
        for _, v in ipairs({ first, 3 - first }) do
            local mark = #trail
            if assign(g, trail, W, i, v) and fill(i + 1) then return true end
            undo(g, trail, mark)
        end
        return false
    end
    fill(1)
    return g
end

local function carve(solution, n, diag, level, rnd)
    local puzzle = copy(solution)
    local order = {}
    for i = 1, n * n do order[i] = i end
    shuffle(order, rnd)
    local depth = level == "avanzado" and 2 or 1
    -- Básico deja más casillas puestas (como La Nación: unas 34 vacías en 9x9).
    local limit = level == "basico" and math.floor(n * n * 0.42) or n * n
    local empty = 0
    for _, i in ipairs(order) do
        if empty >= limit then break end
        local v = puzzle[i]
        puzzle[i] = 0
        if Logic.deducible(puzzle, n, diag, depth) then
            empty = empty + 1
        else
            puzzle[i] = v
        end
    end
    return puzzle
end

function Logic.generate(n, diag, level, rnd)
    rnd = rnd or math.random
    local puzzle, solution
    for _ = 1, 6 do
        solution = Logic.randomSolution(n, diag, rnd)
        puzzle = carve(solution, n, diag, level, rnd)
        -- Avanzado tiene que pedir de verdad la deducción larga.
        if level ~= "avanzado" or not Logic.deducible(puzzle, n, diag, 1) then break end
    end
    return puzzle, solution
end

-- Casillas que forman parte de cuatro iguales seguidos.
function Logic.fours(g, n, diag)
    local bad = {}
    for _, w in ipairs(Logic.windows(n, diag).list) do
        local v = g[w[1]]
        if v ~= 0 and g[w[2]] == v and g[w[3]] == v and g[w[4]] == v then
            for k = 1, 4 do bad[w[k]] = true end
        end
    end
    return bad
end

-- Una casilla vacía que se deduce directo de lo que hay (para la pista).
function Logic.forced(g, n, diag)
    for _, w in ipairs(Logic.windows(n, diag).list) do
        local ok, cell, val = checkWindow(g, w)
        if ok and cell then return cell, val end
    end
end

return Logic
