--!nonstrict
local binds = {}
local labels = {
    RETURN = "Return", ENTER = "Enter", ESCAPE = "Esc", SPACE = "Space", TAB = "Tab", DELETE = "Delete",
    LEFT = "Left", RIGHT = "Right", UP = "Up", DOWN = "Down",
    BRACKETLEFT = "[", BRACKETRIGHT = "]", SLASH = "/", EQUAL = "=", MINUS = "-", COMMA = ",",
    ["MOUSE:272"] = "Left click", ["MOUSE:273"] = "Right click", ["MOUSE:274"] = "Middle click",
    MOUSE_UP = "Scroll up", MOUSE_DOWN = "Scroll down",
    XF86AUDIORAISEVOLUME = "Volume up", XF86AUDIOLOWERVOLUME = "Volume down",
    XF86AUDIOMUTE = "Mute", XF86AUDIOMICMUTE = "Mic mute", XF86RFKILL = "Airplane mode",
    XF86MONBRIGHTNESSUP = "Brightness up", XF86MONBRIGHTNESSDOWN = "Brightness down",
}
local modifiers = {
    {64, "Super"}, {4, "Ctrl"}, {8, "Alt"}, {1, "Shift"},
    {2, "Caps"}, {16, "Mod2"}, {32, "Mod3"}, {128, "Mod5"},
}

local categories = {
    {"Desktop tools", "launcher", "control center", "notes", "emoji", "clipboard", "wallpaper",
        "window switcher", "noctalia", "keybinds help"},
    {"Session", "lock screen", "logout", "power", "session", "idle inhibitor", "exit"},
    {"System", "resource monitor", "reload", "update", "airplane", "game mode"},
    {"Applications", "^open ", "terminal", "^exec", "^launch"},
    {"Workspaces", "workspace"},
    {"Capture", "screenshot", "screen recorder", "screencast"},
    {"Media & audio", "volume", "mute", "media", "xf86audio"},
    {"Display", "brightness", "zoom", "night light", "movie mode", "xf86mon"},
    {"Layout", "split", "column", "group", "layout"},
    {"Focus & move", "focus", "move", "monitor"},
    {"Windows", "window", "resize", "fullscreen", "floating", "pin", "show desktop"},
}

local function category(submap, description, key)
    if submap and submap ~= "" then return "Submap: " .. submap end
    local text = string.lower(description .. " " .. key)
    for _, rule in ipairs(categories) do
        for i = 2, #rule do
            if string.find(text, rule[i]) then return rule[1] end
        end
    end
    return "Other"
end

local function shortcut(mask, key)
    local keys = {}
    for _, mod in ipairs(modifiers) do
        if math.floor(mask / mod[1]) % 2 == 1 then keys[#keys + 1] = mod[2] end
    end
    keys[#keys + 1] = labels[key:upper()] or key:gsub("^XF86Audio", ""):gsub("^XF86", "")
    return table.concat(keys, " + ")
end

function binds.decode(raw)
    if not raw:match("^%s*%[") then return nil end
    local records = noctalia.json.decode(raw)
    local rows = {}
    for i, b in ipairs(records) do
        local key = b.key
        if not key or key == "" then
            key = b.catch_all and "Any key" or b.keycode and b.keycode > 0 and "Code " .. b.keycode or "Unknown"
        end
        local action = b.description
        if not action or not action:find("%S") then
            -- Lua dispatchers expose an opaque callback ID, not a command.
            local name = b.dispatcher:match("^HL%.Dispatcher%((.+)%)$")
                or b.dispatcher:match("^function:") and "Lua callback"
            action = name and name:gsub("_", " ") or b.dispatcher
            if not name and b.arg and b.arg ~= "" then
                local arg = b.arg
                if action == "exec" or action == "execr" then
                    arg = (arg:match("^%s*([^%s]+)") or ""):match("([^/]+)$") or ""
                end
                action = action .. " " .. arg
            end
        end
        if b.release then action = action .. " (release)" end
        if b.longPress then action = action .. " (hold)" end
        local chord = shortcut(b.modmask, key)
        rows[i] = {shortcut = chord, description = action, header = category(b.submap, action, key),
            search = (chord:gsub("%s", "") .. " " .. key):lower():gsub("return", "enter")}
    end
    return rows
end

-- Fold only matching digit keys and workspace numbers. Keep 0 → 10 explicit.
function binds.compact(rows)
    local result, i = {}, 1
    while i <= #rows do
        local row = rows[i]
        local prefix, digit, suffix = row.description:match("^(.-[Ww]orkspace )([1-9])(%D*)$")
        local last = i
        if digit and (row.shortcut == digit or row.shortcut:sub(-3) == "+ " .. digit) then
            local chord = row.shortcut:sub(1, -2)
            for n = tonumber(digit) + 1, 9 do
                local nextRow = rows[last + 1]
                if not nextRow or nextRow.header ~= row.header or nextRow.shortcut ~= chord .. n
                    or nextRow.description ~= prefix .. n .. suffix then break end
                last = last + 1
            end
            if last > i then
                local range = digit .. "–" .. (tonumber(digit) + last - i)
                row = {shortcut = chord .. range, description = prefix .. range .. suffix,
                    header = row.header, count = last - i + 1}
            end
        end
        result[#result + 1] = row
        i = last + 1
    end
    return result
end
return binds
