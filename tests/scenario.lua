-- Juega un rato: toca, deshace, valida, pide pistas, resuelve y usa todo el menú.
local Plugin = dofile(PLUGIN .. "/main.lua")
local plugin = Plugin:new{ ui = { menu = { registerToMainMenu = function() end } } }
local items = {}
plugin:addToMainMenu(items)
items.nuncacuatro.callback()
local game
for _, w in ipairs(SHOWN) do if w.board then game = w end end
game:onShow()
assert(game.n == 9 and game.diag and game.level == "basico")

local empties = {}
for i = 1, 81 do if not game:isGiven(i) then empties[#empties + 1] = i end end
local a = empties[1]
game:tapCell(a); game:tapCell(a); assert(game:value(a) == 2 and #game.history == 1)
game:tapCell(a); assert(game:value(a) == 0 and #game.history == 0)
game:tapCell(a); game:undo(); assert(game:value(a) == 0)
game:undo()

-- toque sobre el tablero por coordenadas
game[1]:paintTo(PAINT, 0, 0)
local b = game.board
local r, c = math.floor((a - 1) / 9), (a - 1) % 9
b:onTapBoard(nil, { pos = { x = b.dimen.x + b.border + c * b.cell + 5, y = b.dimen.y + b.border + r * b.cell + 5 } })
assert(game:value(a) == 1, "el toque no cayó en la casilla")
game:undo()

for _ = 1, 5 do game:hint() end
assert(select(2, game:counts()) == 0)

local bad, good = empties[#empties], empties[#empties - 1]
if game:value(bad) == 0 then
    for _ = 1, 3 - game.solution[bad] do game:tapCell(bad) end
    game:validate(); assert(game:isWrong(bad), "Validar no marca el error")
end
if game:value(good) == 0 then
    for _ = 1, game.solution[good] do game:tapCell(good) end
    game.checked = true; assert(not game:isWrong(good))
end
game:validate()
PICTURE = game[1]
game[1]:paintTo(PAINT, 0, 0)

-- guardado y vuelta
local before = table.concat(game.user)
game:switch("size", 6); assert(game.n == 6)
game:switch("size", 10); assert(game.n == 10)
game:switch("size", 9); assert(table.concat(game.user) == before, "no recuperó la partida")

-- menú: abrir cada opción
local function press(label)
    game:showMenu()
    local d = SHOWN[#SHOWN]
    for _, row in ipairs(d.buttons) do
        for _, btn in ipairs(row) do
            if btn.text:find(label, 1, true) then btn.callback(); return SHOWN[#SHOWN] end
        end
    end
    error("falta " .. label)
end
for _, l in ipairs({ "Pista", "Tamaño", "Dificultad", "Cómo se juega", "Autocontrol", "Autocontrol", "Reloj", "Reloj" }) do press(l) end
press("Reiniciar").ok_callback()
assert(#game.history == 0)
press("Diagonales"); assert(not game.diag)
press("Diagonales"); assert(game.diag)

-- resolver entero
for i = 1, 81 do
    if not game:isGiven(i) and not game.solved then
        while game.user[i] ~= game.solution[i] do game:tapCell(i) end
    end
end
assert(not game.solved and game.message == nil, "avisó solo al completar")
game:validate(); assert(game.solved, "Validar no marcó resuelto")
press("Puzzle nuevo"); assert(not game.solved)
game:onSuspend(); game:onResume(); game:onFlushSettings(); game:onClose(); game:onCloseWidget()

-- foto: partida a medias
game.user = {}
for i = 1, 81 do game.user[i] = 0 end
local n = 0
for i = 1, 81 do
    if not game:isGiven(i) then
        n = n + 1
        if n <= 12 then game.user[i] = game.solution[i] end
        if n == 13 then game.user[i] = 3 - game.solution[i] end
    end
end
game.checked, game.hinted, game.message = true, nil, "Hay 1 casilla mal."
game:updateTexts()
game[1]:paintTo(PAINT, 0, 0)
print("todo el recorrido pasó")
