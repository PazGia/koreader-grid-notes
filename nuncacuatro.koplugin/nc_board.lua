-- El tablero dibujado a mano, solo en grises.
local Blitbuffer = require("ffi/blitbuffer")
local Device = require("device")
local Geom = require("ui/geometry")
local GestureRange = require("ui/gesturerange")
local InputContainer = require("ui/widget/container/inputcontainer")
local Screen = Device.screen

local Board = InputContainer:extend{
    n = 9,
    size = 600,  -- lado máximo en píxeles
    game = nil,  -- expone value(i), isGiven(i), isWrong(i), hinted
}

function Board:init()
    self.border = math.max(2, Screen:scaleBySize(3))
    self.cell = math.floor((self.size - 2 * self.border) / self.n)
    local side = self.cell * self.n + 2 * self.border
    self.dimen = Geom:new{ x = 0, y = 0, w = side, h = side }
    self.ges_events = {
        TapBoard = { GestureRange:new{ ges = "tap", range = self.dimen } },
    }
end

local function drawX(bb, x, y, cs, color)
    local th = math.max(2, math.floor(cs * 0.1))
    local m = math.floor(cs * 0.24)
    local len = cs - 2 * m - th
    for t = 0, len do
        bb:paintRect(x + m + t, y + m + t, th, th, color)
        bb:paintRect(x + m + t, y + m + len - t, th, th, color)
    end
end

local function drawO(bb, x, y, cs, color)
    local cx, cy = x + cs / 2, y + cs / 2
    local outer = cs * 0.30
    local inner = outer - math.max(2, cs * 0.085)
    for row = math.floor(cy - outer), math.ceil(cy + outer) do
        local dy = row + 0.5 - cy
        if math.abs(dy) < outer then
            local ox = math.sqrt(outer * outer - dy * dy)
            local left, right = math.floor(cx - ox + 0.5), math.floor(cx + ox + 0.5)
            if math.abs(dy) < inner then
                local ix = math.sqrt(inner * inner - dy * dy)
                bb:paintRect(left, row, math.floor(cx - ix + 0.5) - left, 1, color)
                local r2 = math.floor(cx + ix + 0.5)
                bb:paintRect(r2, row, right - r2, 1, color)
            else
                bb:paintRect(left, row, right - left, 1, color)
            end
        end
    end
end

function Board:paintTo(bb, x, y)
    self.dimen.x, self.dimen.y = x, y
    local n, cs, b, g = self.n, self.cell, self.border, self.game
    local ox, oy = x + b, y + b
    bb:paintRect(x, y, self.dimen.w, self.dimen.h, Blitbuffer.COLOR_BLACK)
    bb:paintRect(ox, oy, cs * n, cs * n, Blitbuffer.COLOR_WHITE)

    for i = 1, n * n do
        local cx = ox + ((i - 1) % n) * cs
        local cy = oy + math.floor((i - 1) / n) * cs
        local wrong = g:isWrong(i)
        if wrong then
            bb:paintRect(cx, cy, cs, cs, Blitbuffer.COLOR_GRAY_5)
        elseif g:isGiven(i) then
            bb:paintRect(cx, cy, cs, cs, Blitbuffer.COLOR_GRAY_D)
        end
        local v = g:value(i)
        local color = wrong and Blitbuffer.COLOR_WHITE or Blitbuffer.COLOR_BLACK
        if v == 1 then drawX(bb, cx, cy, cs, color)
        elseif v == 2 then drawO(bb, cx, cy, cs, color) end
        if g.hinted == i then
            local th = math.max(3, math.floor(cs * 0.08))
            bb:paintRect(cx, cy, cs, th, Blitbuffer.COLOR_BLACK)
            bb:paintRect(cx, cy + cs - th, cs, th, Blitbuffer.COLOR_BLACK)
            bb:paintRect(cx, cy, th, cs, Blitbuffer.COLOR_BLACK)
            bb:paintRect(cx + cs - th, cy, th, cs, Blitbuffer.COLOR_BLACK)
        end
    end

    local line = math.max(1, Screen:scaleBySize(1))
    for k = 1, n - 1 do
        bb:paintRect(ox + k * cs, oy, line, cs * n, Blitbuffer.COLOR_GRAY_7)
        bb:paintRect(ox, oy + k * cs, cs * n, line, Blitbuffer.COLOR_GRAY_7)
    end
end

function Board:onTapBoard(_, ges)
    local c = math.floor((ges.pos.x - self.dimen.x - self.border) / self.cell)
    local r = math.floor((ges.pos.y - self.dimen.y - self.border) / self.cell)
    if c >= 0 and c < self.n and r >= 0 and r < self.n then
        self.game:tapCell(r * self.n + c + 1)
    end
    return true
end

return Board
