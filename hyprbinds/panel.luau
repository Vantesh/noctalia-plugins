--!nonstrict
local binds = require("./binds.luau")
local tr = noctalia.tr
local order = {
    {"Applications", "grid-dots"}, {"Desktop tools", "tool"},
    {"Windows", "app-window"}, {"Focus & move", "arrows-move"},
    {"Layout", "layout-columns"}, {"Workspaces", "stack-2"},
    {"Capture", "screenshot"}, {"Media & audio", "headphones"},
    {"Display", "device-desktop"}, {"System", "adjustments-horizontal"}, {"Session", "power"},
}
local keyGlyphs = {
    Super = "brand-windows", Shift = "arrow-big-up", Return = "corner-down-left", Enter = "corner-down-left",
    Left = "arrow-left", Right = "arrow-right", Up = "arrow-up", Down = "arrow-down",
    BackSpace = "backspace", Tab = "arrow-bar-to-right",
}
local snapshot, groups = nil, {}
local query, active, inputKey = "", nil, 0
local request, loading, failed = 0, false, false
local listKey = 0
local navHeight = 640

local function groupRows(rows)
    local ordered, byName, extra = {}, {}, {}
    for _, item in ipairs(order) do
        byName[item[1]] = {name = item[1], glyph = item[2], rows = {}}
    end
    for _, row in ipairs(rows) do
        local group = byName[row.header]
        if not group then
            group = {name = row.header, glyph = "keyboard", rows = {}}
            byName[row.header] = group
            extra[#extra + 1] = group
        end
        group.rows[#group.rows + 1] = row
    end
    for _, item in ipairs(order) do
        local group = byName[item[1]]
        if #group.rows > 0 then ordered[#ordered + 1] = group end
    end
    for _, group in ipairs(extra) do ordered[#ordered + 1] = group end
    for _, group in ipairs(ordered) do group.compact = binds.compact(group.rows) end
    if active and (not byName[active] or #byName[active].rows == 0) then active = nil end
    return ordered
end

local function keycap(key, modifier)
    local glyph = keyGlyphs[key]
    local color = modifier and "on_surface_variant" or "primary"
    local parts = {}
    if glyph then parts[1] = ui.glyph({name = glyph, size = 19, color = color}) end
    if not glyph or key == "Shift" or key == "Return" or key == "Enter" then
        parts[#parts + 1] = ui.label({text = key, color = color, fontWeight = "semibold",
            fontSize = 14, maxWidth = 130, maxLines = 1, textAlign = "center"})
    end
    return ui.row({gap = 5, paddingH = 9, minWidth = 36, height = 32, radius = 7, justify = "center",
        fill = modifier and "on_surface/0.07" or "primary/0.12", align = "center"}, parts)
end

local function shortcut(row)
    if row.node then return row.node end
    local parts = {ui.label({text = row.description, fontSize = 15, flexGrow = 1, maxLines = 2})}
    local start = 1
    for mod, nextKey in row.shortcut:gmatch("(.-) %+ ()") do
        parts[#parts + 1] = keycap(mod, true)
        start = nextKey
    end
    parts[#parts + 1] = keycap(row.shortcut:sub(start), false)
    row.node = ui.row({gap = 7, paddingV = 7, align = "center",
        tooltip = row.description .. "  ·  " .. row.shortcut}, parts)
    return row.node
end

-- Limit direct children even for large generated submaps.
local function pack(nodes, gap)
    if #nodes <= 128 then return nodes end
    local chunks = {}
    for start = 1, #nodes, 128 do
        local chunk = {}
        for i = start, math.min(start + 127, #nodes) do chunk[#chunk + 1] = nodes[i] end
        chunks[#chunks + 1] = ui.column({gap = gap}, chunk)
    end
    return pack(chunks, gap)
end

local function render()
    local nav, results, count = {}, {}, 0
    local text = query:lower()
    local chord = text:gsub("%s", ""):gsub("return", "enter")
    local function category(name, glyph)
        nav[#nav + 1] = ui.button({text = name or tr("all"), glyph = glyph, glyphSize = 20,
            fontSize = 15, controlSize = "lg", contentAlign = "start",
            selected = active == name, variant = "ghost", onClick = function()
                active, listKey = name, listKey + 1
                render()
            end})
    end
    category(nil, "keyboard")
    for _, group in ipairs(groups) do
        category(group.name, group.glyph)
        if not active or active == group.name then
            local all = text == "" or group.name:lower():find(text, 1, true)
            local matches = {}
            for _, row in ipairs(text == "" and group.compact or group.rows) do
                if all or row.search:find(chord, 1, true) or noctalia.fuzzyScore(text, row.description) ~= nil then
                    matches[#matches + 1] = shortcut(row)
                    count = count + (row.count or 1)
                end
            end
            if #matches > 0 then
                results[#results + 1] = ui.label({text = group.name, color = "primary",
                    fontSize = 18, fontWeight = "semibold"})
                results[#results + 1] = ui.column({}, pack(matches, 0))
            end
        end
    end
    if failed then
        table.insert(results, 1, ui.label({text = tr(snapshot and "stale" or "failed"), color = "error"}))
    elseif count == 0 then
        results[1] = ui.label({text = tr(loading and "loading" or text == "" and "empty" or "no_matches")})
    end
    panel.render(ui.column({gap = 14, flexGrow = 1}, {
        ui.row({gap = 10, align = "center"}, {
            ui.glyph({name = "search", size = 21, color = "primary"}),
            ui.input({key = "search-" .. inputKey, value = query, placeholder = tr("search"),
                fontSize = 17, frameVisible = false, focus = true, selectAll = true,
                flexGrow = 1, onChange = "searchChanged"}),
            ui.button({glyph = "backspace", variant = "ghost", tooltip = tr("clear"), visible = query ~= "",
                onClick = function() inputKey = inputKey + 1; searchChanged("") end}),
            ui.label({text = noctalia.trp("count", count, {count = count}), color = "on_surface_variant", fontSize = 13}),
            ui.button({glyph = "refresh", variant = "ghost", tooltip = tr("refresh"),
                enabled = not loading, onClick = "refresh"}),
            ui.button({glyph = "close", variant = "ghost", tooltip = tr("close"),
                visible = noctalia.getSetting("shell.show_close_buttons") ~= false, onClick = panel.close}),
        }),
        ui.separator({}),
        ui.row({gap = 28, flexGrow = 1, align = "stretch"}, {
            #nav * 48 <= navHeight and ui.column({width = 224, justify = "space_between"}, nav)
                or ui.scroll({width = 184, gap = 4}, pack(nav, 4)),
            ui.scroll({key = "list-" .. listKey, gap = 14, flexGrow = 1, paddingH = 8}, pack(results, 14)),
        }),
    }))
end

function searchChanged(value)
    query, listKey = value, listKey + 1
    render()
end

function refresh()
    if loading then return end
    request = request + 1
    local id = request
    loading, failed = true, false
    render()
    local function complete(result)
        if id ~= request then return end
        loading = false
        if not result or result.exitCode ~= 0 or result.timedOut or result.stdoutTruncated then
            failed = true
        elseif result.stdout ~= snapshot then
            local ok, data = pcall(binds.decode, result.stdout)
            if ok and data then
                groups, snapshot = groupRows(data), result.stdout
                -- Give the initial native keycap tree its own frame budget.
                panel.setNeedsFrameTick(true)
                return
            else
                failed = true
            end
        end
        render()
    end
    local ok, started = pcall(noctalia.runAsync, {"hyprctl", "-j", "binds"}, complete)
    if not ok or not started then complete(nil) end
end

function onFrameTick()
    panel.setNeedsFrameTick(false)
    render()
end

function onOpen()
    inputKey = inputKey + 1
    local focused = noctalia.focusedOutputName()
    for _, output in ipairs(noctalia.outputs()) do
        if output.name == focused then navHeight = math.min(640, output.height - 190) end
    end
    refresh()
end

function onKey(chord, pressed, repeated)
    if not pressed or repeated then return end
    if chord == "ctrl+r" then refresh() end
    if chord == "ctrl+f" then
        inputKey = inputKey + 1
        render()
    end
end

function onClose()
    panel.setNeedsFrameTick(false)
    request, loading = request + 1, false
end
