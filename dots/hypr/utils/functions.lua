local function wsaction(action, range, i)
    return function()
        local activews = hl.get_active_workspace()
        if activews then
            local id   = (activews.id and activews.id > 0) and activews.id or 1
            local slot = ((id - 1) % 10) + 1
            local s    = (i - 1) * 10 + slot
            local t    = math.floor((id - 1) / 10) * 10 + i
            local z    = (range == "group") and s or t

            if action == "move" then
                return hl.dispatch(hl.dsp.window.move({ workspace = z }))
            else
                local sp = hl.get_active_special_workspace()
                if sp and sp.name and sp.name ~= "" then
                    local sp_n = sp.name:gsub("^special:", "")
                    hl.dispatch(hl.dsp.workspace.toggle_special(sp_n == "special" and nil or sp_n))
                end
                return hl.dispatch(hl.dsp.focus({ workspace = z }))
            end
        end
    end
end

local function resize_by_screen(x, y)
    local screen = hl.get_active_monitor()
    if screen and type(screen.width) == "number" and type(screen.height) == "number" then
        if not (x == 0 and y == 0) then
            local w = (x and x > 0) and math.floor(screen.width * x / 100) or screen.width
            local h = (y and y > 0) and math.floor(screen.height * y / 100) or screen.height
            return { x = w, y = h, relative = false }
        end
    end
end

local function resize_active_window(x, y)
    return function() -- returning the function so hl reloads everytime correctly
        local win = hl.get_active_window()
        if win and win.size then
            local w = (win.size.x * (x / 100)) or 800
            local h = (win.size.y * (y / 100)) or 600

            hl.dispatch(hl.dsp.window.resize({ x = w, y = h, relative = true }))
        else
            hl.dispatch(hl.dsp.no_op())
        end
    end
end

local function resizer(window, pattern, x_percent, y_percent, actions, exact, field)
    local value = window and window[field or "title"]
    if value and string.find(value, pattern, 1, exact) then
        local disp = (type(actions) == "table") and actions or { actions }
        for _, x in ipairs(disp) do
            hl.dispatch(x)
        end

        -- Target the matched window explicitly. Without window=, resize/set_prop
        -- act on the currently focused window instead, mangling whatever tiled
        -- window happened to be focused when this matched.
        local sz = resize_by_screen(x_percent, y_percent)
        if sz then
            sz.window = window
            hl.dispatch(hl.dsp.window.resize(sz))
        end
        hl.dispatch(hl.dsp.window.set_prop({ prop = "keep_aspect_ratio", value = "true", window = window }))
    end
end

local function move_actions(win)
    local screen = hl.get_active_monitor()

    if screen and screen.width and screen.height and win and win.size and win.size.y > 0 then
        local monitor_height = screen.height / screen.scale
        local monitor_width  = screen.width / screen.scale

        local scale_factor   = (monitor_height / 4) / win.size.y

        local target_width   = win.size.x * scale_factor
        local target_height  = win.size.y * scale_factor

        local max_width      = monitor_width * 0.42
        if target_width > max_width and target_width > 0 then
            local cap     = max_width / target_width
            target_width  = max_width
            target_height = target_height * cap
        end

        local x_resize       = math.floor(math.max(200, target_width))
        local y_resize       = math.floor(math.max(150, target_height))

        local offset         = math.min(monitor_width, monitor_height) * 0.03

        local move_x         = math.floor(screen.x + monitor_width - x_resize - offset)
        local move_y         = math.floor(screen.y + monitor_height - y_resize - offset)

        return {
            hl.dsp.window.resize({ x = x_resize, y = y_resize, window = win }),
            hl.dsp.window.move({ x = move_x, y = move_y, relative = false, window = win }),
        }
    end
end

local pip_state       = {}
local pip_initialized = {}

local function prune_pip_tables()
    local alive = {}
    local wins = hl.get_windows() or {}
    for _, w in ipairs(wins) do
        if w and w.address then
            alive[w.address] = true
        end
    end
    for addr, _ in pairs(pip_state) do
        if not alive[addr] then pip_state[addr] = nil end
    end
    for addr, _ in pairs(pip_initialized) do
        if not alive[addr] then pip_initialized[addr] = nil end
    end
end

local function is_pip_title(title)
    if type(title) ~= "string" or title == "" then return false end
    local t = title:lower()
    return t == "picture-in-picture"
        or t == "picture in picture"
        or t == "imagen en imagen"
        or t == "imagen-en-imagen"
        or t:find("^picture[%- ]in[%- ]picture$") ~= nil
        or t:find("^imagen[%- ]en[%- ]imagen$") ~= nil
end

local function is_pip_window(win)
    if not win then return false end
    return is_pip_title(win.title) or is_pip_title(win.initial_title)
end

local function has_window_tag(win, tag_name)
    local ok, tags = pcall(function() return win and win.tags end)
    if not ok or type(tags) ~= "table" then return false end
    for _, t in ipairs(tags) do
        if t == tag_name or t == ("+" .. tag_name) then
            return true
        end
    end
    return false
end

local function enter_pip(win, record_prev)
    if not win or not win.address then return end
    prune_pip_tables()

    if record_prev then
        pip_state[win.address] = {
            was_floating   = (win.floating == true),
            was_fullscreen = ((win.fullscreen or 0) > 0),
            prev_w         = (win.size and win.size.x) or nil,
            prev_h         = (win.size and win.size.y) or nil,
        }
    end
    pip_initialized[win.address] = true

    local actions = {}
    if (win.fullscreen or 0) > 0 then
        table.insert(actions, hl.dsp.window.fullscreen({ action = "off", window = win }))
    end
    if not win.floating then
        table.insert(actions, hl.dsp.window.float({ action = "on", window = win }))
    end
    table.insert(actions, hl.dsp.window.tag({ tag = "+pip", window = win }))
    table.insert(actions, hl.dsp.window.set_prop({ prop = "keep_aspect_ratio", value = "true", window = win }))

    local mv = move_actions(win) or {}
    for _, x in ipairs(mv) do
        table.insert(actions, x)
    end
    table.insert(actions, hl.dsp.window.pin({ action = "on", window = win }))

    for _, x in ipairs(actions) do
        hl.dispatch(x)
    end
end

local function auto_pip(win)
    if not is_pip_window(win) or not win.address then return end
    prune_pip_tables()
    if pip_initialized[win.address] then return end
    enter_pip(win, false)
end

local function toggle_pip(win)
    local target = win or hl.get_active_window()
    if not target or not target.address then return end
    prune_pip_tables()

    local addr = target.address
    local active_pip = (pip_state[addr] ~= nil)
        or has_window_tag(target, "pip")
        or (target.floating and target.pinned)

    if not active_pip then
        enter_pip(target, true)
        return
    end

    local saved = pip_state[addr]
    pip_state[addr] = nil
    pip_initialized[addr] = true

    local actions = {
        hl.dsp.window.pin({ action = "off", window = target }),
        hl.dsp.window.tag({ tag = "-pip", window = target }),
        hl.dsp.window.set_prop({ prop = "keep_aspect_ratio", value = "false", window = target }),
    }

    if saved and saved.was_floating then
        if saved.prev_w and saved.prev_h and saved.prev_w > 0 and saved.prev_h > 0 then
            table.insert(actions, hl.dsp.window.resize({ x = math.floor(saved.prev_w), y = math.floor(saved.prev_h), window = target }))
        else
            local sz = resize_by_screen(60, 70)
            if sz then
                sz.window = target
                table.insert(actions, hl.dsp.window.resize(sz))
            end
        end
        table.insert(actions, hl.dsp.window.center({ window = target }))
    else
        table.insert(actions, hl.dsp.window.float({ action = "off", window = target }))
        if saved and saved.was_fullscreen then
            table.insert(actions, hl.dsp.window.fullscreen({ action = "on", window = target }))
        end
    end

    for _, x in ipairs(actions) do
        hl.dispatch(x)
    end
end

-- Toggle function
local home       = os.getenv("HOME")
local config_dir = os.getenv("XDG_CONFIG_HOME") or (home .. "/.config")
local json       = require("utils.json") -- rxi's peak library

-- Default config
local function default_config()
    return {
        communication = {
            discord  = { enable = true, match = { { class = "discord" } }, command = { "discord" }, move = true },
            telegram = { enable = true, match = { { class = "org.telegram.desktop" }, { class = "telegram-desktop" }, { initial_class = "TelegramDesktop" } }, command = { "telegram-desktop" }, move = true },
            whatsapp = { enable = true, match = { { class = "whatsapp" } }, move = true },
            vesktop  = { enable = true, match = { { class = "vesktop" } }, command = { "vesktop" }, move = true },
        },
        music = {
            vlc       = { enable = true, match = { { class = "vlc" } }, command = { "vlc" }, move = true },
            rhythmbox = { enable = true, match = { { class = "rhythmbox" } }, command = { "rhythmbox" }, move = true },
            elisa     = { enable = true, match = { { class = "elisa" }, { class = "org.kde.elisa" } }, command = { "elisa" }, move = true },
            spotify   = {
                enable  = true,
                match   = { { class = "Spotify" }, { initial_title = "Spotify" }, { initial_title = "Spotify Free" } },
                command = { "spicetify", "watch", "-s" },
                move    = true,
            },
            feishin   = { enable = true, match = { { class = "feishin" } }, move = true },
        },
        sysmon = {
            btop = {
                enable  = true,
                match   = { { class = "btop", title = "btop", workspace = { name = "special:sysmon" } } },
                command = { "kitty", "--class", "btop", "-T", "btop", "-e", "btop" },
            },
        },
        todo = {
            todoist = { enable = true, match = { { class = "todoist" } }, command = { "todoist" }, move = true },
        },
    }
end

local function merge(default_conf, user_conf)
    for category, apps in pairs(user_conf) do
        default_conf[category] = default_conf[category] or {}

        for app_name, options in pairs(apps) do
            default_conf[category][app_name] = default_conf[category][app_name] or {}

            for key, value in pairs(options) do
                default_conf[category][app_name][key] = value
            end
        end
    end
end

-- Get a field from an object. Allows mapping camelCase to snake_case fields.
local function get_field(obj, key)
    local value = obj[key]
    if value == nil and type(key) == "string" then
        value = obj[(key:gsub("(%u)", "_%1")):lower()] -- Try convert camelCase to snake_case
    end
    return value
end

local function deep_match(actual, expected)
    if type(expected) == "table" then
        if type(actual) ~= "table" and type(actual) ~= "userdata" then
            return false
        end

        for key, sub_expected in pairs(expected) do
            if not deep_match(get_field(actual, key), sub_expected) then
                return false
            end
        end
        return true
    else
        return actual and string.find(tostring(actual), tostring(expected), 1, true)
    end
end

-- "if the client is running" etc function
local function get_clients(clients, app_config, target_special)
    local matched_clients = {}
    if app_config and app_config.match then
        for _, window in ipairs(clients) do
            for _, rule in ipairs(app_config.match) do
                local is_a_match = true
                for key, expected_value in pairs(rule) do
                    if not deep_match(get_field(window, key), expected_value) then
                        is_a_match = false
                        break
                    end
                end
                if is_a_match then
                    local client_workspace = window.workspace and window.workspace.name
                    table.insert(matched_clients, {
                        window = window,
                        is_in_place = (client_workspace == "special:" .. target_special),
                    })
                    break
                end
            end
        end
        return #matched_clients > 0, matched_clients
    end
    return false, matched_clients
end

local function shell_join(argv) -- uhh praise danny for this
    local quoted = {}
    for i, arg in ipairs(argv) do
        quoted[i] = "'" .. tostring(arg):gsub("'", [['"'"']]) .. "'"
    end
    return table.concat(quoted, " ")
end

-- Merge user config with defaults
local function load_toggle_config()
    local config = default_config()

    local user_file = io.open(config_dir .. "/nimbo/cli.json", "r")
    if not user_file then
        return config
    end

    local content = user_file:read("*a")
    user_file:close()

    local recognized, conf_or_error = pcall(json.decode, content)
    if recognized and type(conf_or_error) == "table" then
        merge(config, conf_or_error.toggles or {})
    else
        -- Invalid cli.json: notify and fall back to defaults.
        -- conf_or_error holds the parse error (string) or a non-table value on success.
        local reason = recognized and "Expected a JSON object" or tostring(conf_or_error):gsub("^.-:%d+: ", "")
        hl.exec_cmd("notify-send -a 'Nimbo' -u critical " ..
            shell_join({ "Failed to parse CLI config", reason }))
    end

    return config
end

-- Ensure every configured app is present on the special workspace: spawn it if
-- it isn't running, otherwise move any stray clients onto the workspace.
local function place_apps(apps, special_workspace)
    local target = "special:" .. special_workspace
    local clients = hl.get_windows() or {}

    for _, app in pairs(apps) do
        if app.enable then
            local is_running, target_clients = get_clients(clients, app, special_workspace)

            if not is_running then
                if app.command then
                    hl.dispatch(hl.dsp.exec_cmd(shell_join(app.command), { workspace = target }))
                end
            elseif app.move then
                for _, target_client in ipairs(target_clients) do
                    if not target_client.is_in_place then
                        hl.dispatch(hl.dsp.window.move({ window = target_client.window, workspace = target, follow = false }))
                    end
                end
            end
        end
    end
end

local function toggle(special_workspace)
    return function()
        local active_workspace = hl.get_active_special_workspace()

        -- Generic special workspace toggle: close if any is open, or open "special"
        if special_workspace == "specialws" then
            local target = (active_workspace and active_workspace.name and active_workspace.name ~= "")
                and active_workspace.name:gsub("^special:", "")
                or "special"
            return hl.dispatch(hl.dsp.workspace.toggle_special(target == "special" and nil or target))
        end

        local on_correct_ws = active_workspace and active_workspace.name == "special:" .. special_workspace

        -- Focus workspace before apps
        if not on_correct_ws then
            if active_workspace and active_workspace.name and active_workspace.name ~= "" then
                local prev_sp = active_workspace.name:gsub("^special:", "")
                hl.dispatch(hl.dsp.workspace.toggle_special(prev_sp == "special" and nil or prev_sp))
            end
            hl.dispatch(hl.dsp.workspace.toggle_special(special_workspace))
        end

        local apps = load_toggle_config()[special_workspace]
        if apps then
            place_apps(apps, special_workspace)
        end

        -- Hide workspace if already active
        if on_correct_ws then
            hl.dispatch(hl.dsp.workspace.toggle_special(special_workspace))
        end
    end
end

return {
    resizer              = resizer,
    resize_by_screen     = resize_by_screen,
    resize_active_window = resize_active_window,
    wsaction             = wsaction,
    move_actions         = move_actions,
    is_pip_title         = is_pip_title,
    is_pip_window        = is_pip_window,
    auto_pip             = auto_pip,
    toggle_pip           = toggle_pip,
    toggle               = toggle,
}
