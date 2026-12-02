local home       = os.getenv("HOME")
local config_dir = os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")
local state_dir  = os.getenv("XDG_STATE_HOME") or (home .. "/.local/state")
local nimbo_cfg  = config_dir .. "/nimbo"
local nimbo_st   = state_dir .. "/nimbo"
package.path     = nimbo_st .. "/?.lua;" .. nimbo_cfg .. "/?.lua;" .. package.path

-- Clear module cache so reloads apply changes
for k, _ in pairs(package.loaded) do
    if k:match("^hypr") or k:match("^utils") or k:match("^variables") or k:match("^scheme") or k == "hypr-vars" or k == "hypr-user" then
        package.loaded[k] = nil
    end
end

-- User variable overrides (~/.config/nimbo/hypr-vars.lua, optional)
local ok_vars, overrides = pcall(require, "hypr-vars")
if ok_vars and type(overrides) == "table" then
    local vars = require("variables")
    for k, v in pairs(overrides) do
        vars[k] = v
    end
end

-- Default monitor conf
hl.monitor({
    output   = "",
    mode     = "preferred",
    position = "auto",
    scale    = 1,
})

-- Configs
require("hyprland.env")
require("hyprland.general")
require("hyprland.input")
require("hyprland.misc")
require("hyprland.animations")
require("hyprland.decoration")
require("hyprland.group")
require("hyprland.execs")
require("hyprland.rules")
require("hyprland.gestures")
require("hyprland.keybinds")

-- User configs (~/.config/nimbo/hypr-user.lua, optional)
pcall(require, "hypr-user")
