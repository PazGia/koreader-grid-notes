-- Imitaciones mínimas de KOReader.
local BB = { COLOR_WHITE = 255, COLOR_BLACK = 0 }
for i, h in ipairs({ "1", "2", "3", "4", "5", "6", "7", "8", "9", "A", "B", "C", "D", "E" }) do
    BB["COLOR_GRAY_" .. h] = i * 17
end
local bb = {}
function bb:paintRect(x, y, w, h, c) py_rect(x, y, w, h, c) end

local Screen = {}
function Screen:getWidth() return SW end
function Screen:getHeight() return SH end
function Screen:scaleBySize(n) return math.floor(n * SW / 600) end
function Screen:getRotationMode() return 0 end

local function class(base)
    base = base or {}
    base.__index = base
    function base:extend(o) o = o or {}; o.__index = o; return setmetatable(o, self) end
    function base:new(o)
        o = o or {}; setmetatable(o, self)
        if self == base then o.__index = o end
        o.key_events = {}
        if o.init then o:init() end
        return o
    end
    return base
end

local Font = {}
function Font:getFace(_, size)
    local px = Screen:scaleBySize(size)
    return { px = px, ftsize = { getHeightAndAscender = function() return px * 1.15 end } }
end

local Text = class({})
function Text:setText(t) self.text = t end
function Text:getSize() return { w = py_width(self.text, self.face.px), h = self.face.px * 1.2 } end
function Text:paintTo(_, x, y) py_text(x, y, self.text, self.face.px) end

local Center = class({})
function Center:paintTo(b, x, y)
    local c = self[1]
    local s = c.getSize and c:getSize() or c.dimen
    c:paintTo(b, x + math.floor((self.dimen.w - s.w) / 2), y + math.floor((self.dimen.h - s.h) / 2))
end

local Group = class({})
function Group:paintTo(b, x, y)
    for _, c in ipairs(self) do
        if c.paintTo then c:paintTo(b, x, y) end
        y = y + (c.height_ or (c.dimen and c.dimen.h) or c.width or 0)
    end
end

local Frame = class({})
function Frame:paintTo(b, x, y)
    py_rect(x, y, self.width, self.height, 255)
    self[1]:paintTo(b, x, y)
end

local Title = class({})
function Title:init() self.height_ = Screen:scaleBySize(46) end
function Title:getHeight() return self.height_ end
function Title:paintTo(_, x, y)
    py_text(x + SW / 2 - 150, y + 20, self.title, Screen:scaleBySize(22))
    py_text(x + SW - 80, y + 20, "X", Screen:scaleBySize(20))
    py_rect(x, y + self.height_ - 3, SW, 3, 0)
end

local Buttons = class({})
function Buttons:getSize() return { w = self.width, h = Screen:scaleBySize(44) } end
function Buttons:paintTo(_, x, y)
    local row, h = self.buttons[1], self:getSize().h
    local bw = math.floor(self.width / #row)
    for i, btn in ipairs(row) do
        local bx = x + (i - 1) * bw
        py_rect(bx, y, bw, 2, 119); py_rect(bx, y + h, bw, 2, 119); py_rect(bx, y, 2, h, 119)
        local px = Screen:scaleBySize(20)
        py_text(bx + (bw - py_width(btn.text, px)) / 2, y + (h - px) / 2, btn.text, px)
    end
end

SHOWN = {}
local store = {}
local Settings = {}
function Settings:readSetting(k) return store[k] end
function Settings:saveSetting(k, v) store[k] = v end
function Settings:flush() end

local mods = {
    ["ffi/blitbuffer"] = BB,
    ["device"] = { screen = Screen, hasKeys = function() return false end },
    ["datastorage"] = { getSettingsDir = function() return "/nowhere" end },
    ["luasettings"] = { open = function() return Settings end },
    ["dispatcher"] = { registerAction = function() end },
    ["ui/event"] = class({}),
    ["ui/font"] = Font,
    ["ui/geometry"] = class({}),
    ["ui/gesturerange"] = class({}),
    ["ui/size"] = { padding = { large = Screen:scaleBySize(10) } },
    ["ui/uimanager"] = {
        show = function(_, w) SHOWN[#SHOWN + 1] = w end, close = function() end,
        setDirty = function() end, forceRePaint = function() end,
        scheduleIn = function() end, unschedule = function() end,
    },
    ["ui/widget/container/inputcontainer"] = class({}),
    ["ui/widget/container/widgetcontainer"] = class({}),
    ["ui/widget/container/centercontainer"] = Center,
    ["ui/widget/container/framecontainer"] = Frame,
    ["ui/widget/verticalgroup"] = Group,
    ["ui/widget/verticalspan"] = class({}),
    ["ui/widget/textwidget"] = Text,
    ["ui/widget/titlebar"] = Title,
    ["ui/widget/buttontable"] = Buttons,
    ["ui/widget/buttondialog"] = class({}),
    ["ui/widget/confirmbox"] = class({}),
    ["ui/widget/infomessage"] = class({}),
}
for k, v in pairs(mods) do package.loaded[k] = v end
package.path = PLUGIN .. "/?.lua;" .. package.path
-- los "row" del juego miden lo que dice su dimen
PAINT = bb
