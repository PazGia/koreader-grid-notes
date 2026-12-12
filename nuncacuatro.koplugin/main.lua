--[[--
Nunca cuatro: completar la grilla con X y O sin cuatro iguales seguidos.
Aparece en el menú Herramientas.

@module koplugin.NuncaCuatro
--]]

local plugin_dir = debug.getinfo(1, "S").source:match("^@(.*/)[^/]*$") or "./"
if not package.path:find(plugin_dir, 1, true) then
    package.path = plugin_dir .. "?.lua;" .. package.path
end

local Dispatcher = require("dispatcher")
local UIManager = require("ui/uimanager")
local WidgetContainer = require("ui/widget/container/widgetcontainer")

local NuncaCuatro = WidgetContainer:extend{
    name = "nuncacuatro",
    is_doc_only = false,
}

function NuncaCuatro:init()
    Dispatcher:registerAction("nuncacuatro_open", {
        category = "none", event = "OpenNuncaCuatro", title = "Nunca cuatro", general = true,
    })
    self.ui.menu:registerToMainMenu(self)
end

function NuncaCuatro:addToMainMenu(menu_items)
    menu_items.nuncacuatro = {
        text = "Nunca cuatro",
        sorting_hint = "tools",
        callback = function() self:open() end,
    }
end

function NuncaCuatro:open()
    local Game = require("nc_game")
    UIManager:show(Game:new{ ui = self.ui })
end

function NuncaCuatro:onOpenNuncaCuatro()
    self:open()
    return true
end

return NuncaCuatro
