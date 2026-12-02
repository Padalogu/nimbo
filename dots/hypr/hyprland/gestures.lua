local vars = require("variables")
local fn   = require("utils.functions")

local function safe_gesture(tbl)
    pcall(hl.gesture, tbl)
end

safe_gesture({ fingers = vars.workspaceSwipeFingers, direction = "horizontal", action = "workspace" })
safe_gesture({ fingers = vars.gestureFingers, direction = "up", action = "special", workspace_name = "special" })
safe_gesture({
    fingers   = vars.gestureFingers,
    direction = "down",
    action    = fn.toggle("specialws"),
})
safe_gesture({
    fingers   = vars.gestureFingersMore,
    direction = "down",
    action    = function()
        hl.exec_cmd(vars.sleepGestureCmd)
    end,
})
