-- Pantalla de juego.
local Blitbuffer = require("ffi/blitbuffer")
local ButtonDialog = require("ui/widget/buttondialog")
local ButtonTable = require("ui/widget/buttontable")
local CenterContainer = require("ui/widget/container/centercontainer")
local ConfirmBox = require("ui/widget/confirmbox")
local DataStorage = require("datastorage")
local Device = require("device")
local Event = require("ui/event")
local Font = require("ui/font")
local FrameContainer = require("ui/widget/container/framecontainer")
local Geom = require("ui/geometry")
local InfoMessage = require("ui/widget/infomessage")
local InputContainer = require("ui/widget/container/inputcontainer")
local LuaSettings = require("luasettings")
local Size = require("ui/size")
local TextWidget = require("ui/widget/textwidget")
local TitleBar = require("ui/widget/titlebar")
local UIManager = require("ui/uimanager")
local VerticalGroup = require("ui/widget/verticalgroup")
local VerticalSpan = require("ui/widget/verticalspan")
local Board = require("nc_board")
local Logic = require("nc_logic")
local Screen = Device.screen

local SIZES = { 6, 8, 9, 10 }
local LEVEL_NAMES = { basico = "Básico", intermedio = "Intermedio", avanzado = "Avanzado" }
local DEFAULTS = { size = 9, level = "basico", diagonals = true, autocheck = false, clock = true }

local RULES = [[Completá todas las casillas vacías con X u O.

Nunca puede haber cuatro iguales seguidos en una fila, en una columna ni (si está activado) en una diagonal. Tres sí se puede.

Cada puzzle tiene una sola solución.

Tocá una casilla para pasar de vacía a X, a O y otra vez a vacía. Las casillas grises ya vienen puestas y no se cambian.]]

local function encode(t) return table.concat(t) end
local function decode(s)
    local t = {}
    for ch in s:gmatch("%d") do t[#t + 1] = tonumber(ch) end
    return t
end

local function fmtTime(secs)
    local m, s = math.floor(secs / 60), secs % 60
    if m >= 60 then return string.format("%d:%02d:%02d", math.floor(m / 60), m % 60, s) end
    return string.format("%d:%02d", m, s)
end

local Game = InputContainer:extend{
    ui = nil,
    covers_fullscreen = true,
}

function Game:opt(name)
    local v = self.settings:readSetting(name)
    if v == nil then return DEFAULTS[name] end
    return v
end

function Game:setOpt(name, v)
    self.settings:saveSetting(name, v)
    self.settings:flush()
end

function Game:init()
    self.settings = LuaSettings:open(DataStorage:getSettingsDir() .. "/nuncacuatro.lua")
    math.randomseed(os.time())
    if Device:hasKeys() then
        self.key_events.Close = { { Device.input.group.Back } }
    end
    self.tick = function()
        if not self.open then return end
        if self:opt("clock") and not self.solved then
            self:updateTexts()
            self:refresh()
        end
        UIManager:scheduleIn(60, self.tick)
    end
    self:loadGame()
end

-- Partidas --------------------------------------------------------------------
-- Se guarda una partida por combinación de tamaño, dificultad y diagonales.

function Game:key()
    return string.format("%d-%s-%s", self.n, self.level, self.diag and "d" or "r")
end

function Game:loadGame(force_new)
    self.n = self:opt("size")
    self.level = self:opt("level")
    self.diag = self:opt("diagonals")
    local games = self.settings:readSetting("games") or {}
    local saved = not force_new and games[self:key()]
    self.message, self.hinted, self.checked = nil, nil, nil
    if saved then
        self.givens, self.solution = decode(saved.givens), decode(saved.solution)
        self.user = decode(saved.user)
        self.history = saved.history or {}
        self.elapsed, self.solved = saved.elapsed or 0, saved.solved or false
    else
        local msg = InfoMessage:new{ text = "Armando el puzzle…" }
        UIManager:show(msg)
        UIManager:forceRePaint()
        self.givens, self.solution = Logic.generate(self.n, self.diag, self.level)
        UIManager:close(msg)
        self.user = {}
        for i = 1, self.n * self.n do self.user[i] = 0 end
        self.history, self.elapsed, self.solved = {}, 0, false
    end
    self.since = os.time()
    self:save()
    self:buildLayout()
end

function Game:time()
    if self.solved or not self.since then return self.elapsed end
    return self.elapsed + math.max(0, os.time() - self.since)
end

function Game:stopClock()
    self.elapsed = self:time()
    self.since = nil
end

function Game:save()
    local games = self.settings:readSetting("games") or {}
    games[self:key()] = {
        givens = encode(self.givens), solution = encode(self.solution),
        user = encode(self.user), history = self.history,
        elapsed = self:time(), solved = self.solved,
    }
    self.settings:saveSetting("games", games)
    self.settings:flush()
end

-- Estado de las casillas (lo usa el tablero) -----------------------------------

function Game:isGiven(i) return self.givens[i] ~= 0 end
function Game:value(i)
    if self.givens[i] ~= 0 then return self.givens[i] end
    return self.user[i]
end
function Game:isMistake(i)
    return self.user[i] ~= 0 and self.user[i] ~= self.solution[i]
end
function Game:isWrong(i)
    if not (self.checked or self:opt("autocheck")) then return false end
    return self:isMistake(i)
end

function Game:counts()
    local empty, wrong = 0, 0
    for i = 1, self.n * self.n do
        if self:value(i) == 0 then empty = empty + 1 end
        if self:isMistake(i) then wrong = wrong + 1 end
    end
    return empty, wrong
end

function Game:grid()
    local g = {}
    for i = 1, self.n * self.n do g[i] = self:value(i) end
    return g
end

-- Pantalla --------------------------------------------------------------------

function Game:statusText()
    local parts = { LEVEL_NAMES[self.level], self.n .. "×" .. self.n }
    local empty = self:counts()
    parts[#parts + 1] = "Faltan " .. empty
    if self:opt("clock") then
        -- mientras se juega, por minutos: la pantalla de tinta no da para segundos
        parts[#parts + 1] = self.solved and fmtTime(self.elapsed)
            or (math.floor(self:time() / 60) .. " min")
    end
    return table.concat(parts, "  ·  ")
end

function Game:messageText()
    if self.message then return self.message end
    if self.solved then return "¡Resuelto! Tocá Menú para otro puzzle." end
    if self.diag then return "Nunca cuatro: filas, columnas y diagonales" end
    return "Nunca cuatro: filas y columnas"
end

function Game:updateTexts()
    self.status:setText(self:statusText())
    self.note:setText(self:messageText())
end

function Game:buildLayout()
    local sw, sh = Screen:getWidth(), Screen:getHeight()
    local margin = Size.padding.large
    self.dimen = Geom:new{ x = 0, y = 0, w = sw, h = sh }
    local title = TitleBar:new{
        width = sw,
        fullscreen = true,
        title = "Nunca cuatro",
        with_bottom_line = true,
        close_callback = function() self:onClose() end,
    }
    local face = Font:getFace("cfont", 20)
    self.status = TextWidget:new{ text = self:statusText(), face = face, max_width = sw - 2 * margin }
    self.note = TextWidget:new{ text = self:messageText(), face = face, max_width = sw - 2 * margin }
    local line_h = math.floor(face.ftsize:getHeightAndAscender() * 1.5)
    local buttons = ButtonTable:new{
        width = sw - 2 * margin,
        buttons = { {
            { text = "Deshacer", callback = function() self:undo() end },
            { text = "Validar", callback = function() self:validate() end },
            { text = "Menú", callback = function() self:showMenu() end },
        } },
        show_parent = self,
    }
    local room = sh - title:getHeight() - 2 * line_h - buttons:getSize().h - 6 * margin
    self.board = Board:new{ n = self.n, size = math.min(sw - 2 * margin, room), game = self }
    local function row(h, widget)
        return CenterContainer:new{ dimen = Geom:new{ w = sw, h = h }, widget }
    end
    local spare = math.max(0, room - self.board.dimen.h)
    self[1] = FrameContainer:new{
        width = sw, height = sh, padding = 0, margin = 0, bordersize = 0,
        background = Blitbuffer.COLOR_WHITE,
        VerticalGroup:new{
            align = "center",
            title,
            VerticalSpan:new{ width = margin + math.floor(spare * 0.3) },
            row(line_h, self.status),
            VerticalSpan:new{ width = margin },
            row(self.board.dimen.h, self.board),
            VerticalSpan:new{ width = margin },
            row(line_h, self.note),
            VerticalSpan:new{ width = margin + math.floor(spare * 0.7) },
            row(buttons:getSize().h, buttons),
            VerticalSpan:new{ width = margin },
        },
    }
end

function Game:refresh()
    UIManager:setDirty(self, function() return "ui", self.dimen end)
end

-- Jugadas ---------------------------------------------------------------------

function Game:set(i, v)
    local prev = self.user[i]
    local last = self.history[#self.history]
    -- varios toques seguidos en la misma casilla se deshacen de una
    if not last or last[1] ~= i then
        self.history[#self.history + 1] = { i, prev }
    elseif last[2] == v then
        table.remove(self.history)
    end
    self.user[i] = v
end

function Game:afterMove()
    local empty, wrong = self:counts()
    if empty == 0 then
        if wrong == 0 then
            self:stopClock()
            self.solved, self.checked = true, nil
            self.message = nil
        else
            self.message = "Completo, pero algo no cierra: Validar."
        end
    end
    self:save()
    self:updateTexts()
    self:refresh()
end

function Game:tapCell(i)
    if self.solved or self:isGiven(i) then return end
    self.message, self.hinted, self.checked = nil, nil, nil
    self:set(i, (self.user[i] + 1) % 3)
    self:afterMove()
end

function Game:undo()
    if self.solved then return end
    local last = table.remove(self.history)
    self.hinted, self.checked = nil, nil
    if last then
        self.user[last[1]] = last[2]
        self.message = nil
    else
        self.message = "No hay nada para deshacer."
    end
    self:save()
    self:updateTexts()
    self:refresh()
end

function Game:validate()
    local empty, wrong = self:counts()
    self.hinted = nil
    if self.solved then
        self.message = nil
    elseif wrong > 0 then
        self.checked = true
        self.message = wrong == 1 and "Hay 1 casilla mal." or ("Hay " .. wrong .. " casillas mal.")
    else
        self.message = "Vas bien, sin errores."
    end
    self:updateTexts()
    self:refresh()
end

function Game:hint()
    if self.solved then return end
    local empty, wrong = self:counts()
    if wrong > 0 then
        self:validate()
        self.message = "Primero corregí lo marcado en gris."
    else
        local cell, val = Logic.forced(self:grid(), self.n, self.diag)
        if cell then
            local other = val == Logic.X and "O" or "X"
            self.message = "Va " .. (val == Logic.X and "X" or "O") .. ": si no, habría cuatro " .. other .. "."
        else
            local free = {}
            for i = 1, self.n * self.n do
                if self:value(i) == 0 then free[#free + 1] = i end
            end
            if #free == 0 then return end
            cell = free[math.random(#free)]
            val = self.solution[cell]
            self.message = "Te completé una casilla."
        end
        self.hinted, self.checked = cell, nil
        self:set(cell, val)
        local msg = self.message
        self:afterMove()
        if not self.solved then self.message = msg end
    end
    self:updateTexts()
    self:refresh()
end

function Game:restart()
    for i = 1, self.n * self.n do self.user[i] = 0 end
    self.history, self.solved, self.elapsed = {}, false, 0
    self.since = os.time()
    self.message, self.hinted, self.checked = nil, nil, nil
    self:save()
    self:updateTexts()
    self:refresh()
end

-- Menú ------------------------------------------------------------------------

function Game:hasProgress()
    return not self.solved and #self.history > 0
end

-- Cambia tamaño, dificultad o diagonales: sigue la partida guardada de esa
-- combinación o arma una nueva.
function Game:switch(name, value)
    self:stopClock()
    self:save()
    self:setOpt(name, value)
    self:loadGame()
    UIManager:setDirty(self, "ui")
end

function Game:choose(title, name, values, label)
    local dialog
    local rows = {}
    for _, v in ipairs(values) do
        rows[#rows + 1] = { {
            text = (self:opt(name) == v and "● " or "") .. label(v),
            callback = function()
                UIManager:close(dialog)
                if self:opt(name) ~= v then self:switch(name, v) end
            end,
        } }
    end
    dialog = ButtonDialog:new{ title = title, buttons = rows }
    UIManager:show(dialog)
end

function Game:showMenu()
    local dialog
    local function item(text, fn)
        return { text = text, callback = function()
            UIManager:close(dialog)
            fn()
        end }
    end
    local function toggle(name)
        self:setOpt(name, not self:opt(name))
        self:updateTexts()
        self:refresh()
    end
    local function yes(v) return v and "sí" or "no" end
    local function newPuzzle()
        self:loadGame(true)
        UIManager:setDirty(self, "ui")
    end
    local function ask(text, ok_text, fn)
        UIManager:show(ConfirmBox:new{ text = text, ok_text = ok_text, cancel_text = "Cancelar", ok_callback = fn })
    end
    dialog = ButtonDialog:new{ buttons = {
        { item("Pista", function() self:hint() end),
          item("Reiniciar", function()
              ask("¿Borrar todo lo que marcaste en este puzzle?", "Borrar", function() self:restart() end)
          end) },
        { item("Puzzle nuevo", function()
              if self:hasProgress() then
                  ask("¿Dejar este puzzle y armar otro?", "Armar otro", newPuzzle)
              else
                  newPuzzle()
              end
          end) },
        { item("Tamaño: " .. self.n .. "×" .. self.n, function()
              self:choose("Tamaño", "size", SIZES, function(v) return v .. "×" .. v end)
          end),
          item("Dificultad: " .. LEVEL_NAMES[self.level], function()
              self:choose("Dificultad", "level", Logic.LEVELS, function(v) return LEVEL_NAMES[v] end)
          end) },
        { item("Diagonales: " .. yes(self.diag), function() self:switch("diagonals", not self.diag) end),
          item("Autocontrol: " .. yes(self:opt("autocheck")), function() toggle("autocheck") end) },
        { item("Reloj: " .. yes(self:opt("clock")), function() toggle("clock") end),
          item("Cómo se juega", function() UIManager:show(InfoMessage:new{ text = RULES }) end) },
    } }
    UIManager:show(dialog)
end

-- Eventos ---------------------------------------------------------------------

function Game:onShow()
    self.open = true
    UIManager:setDirty(self, "full")
    UIManager:scheduleIn(60, self.tick)
end

function Game:onClose()
    self:save()
    UIManager:close(self, "full")
    return true
end

function Game:onCloseWidget()
    self.open = false
    UIManager:unschedule(self.tick)
    UIManager:setDirty(nil, "full")
end

function Game:onSuspend()
    self:stopClock()
    self:save()
end

function Game:onResume()
    self.since = os.time()
end

function Game:onFlushSettings()
    self:save()
end

function Game:onScreenResize()
    self:buildLayout()
    UIManager:setDirty(self, "full")
    return false
end

function Game:onSetRotationMode(mode)
    if mode == nil or mode == Screen:getRotationMode() then return true end
    if self.ui then
        self.ui:handleEvent(Event:new("SetRotationMode", mode))
    else
        Screen:setRotationMode(mode)
    end
    self:buildLayout()
    UIManager:setDirty("all", "full")
    return true
end

return Game
