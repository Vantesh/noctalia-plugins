--!nonstrict
local core = require("./core.luau")
local shared = require("./shared.luau")
local snapshot, available, showClose
local query, active, warningsOpen = "", "All", false
local inputKey = 0
local render

local function category(source)
    return source.key == "pacman" and "Pacman" or "AUR"
end

local icons = { All = "apps", Pacman = "package", AUR = "cloud" }

local function packageRow(item, source)
    return ui.row({ gap = 9, paddingV = 9, align = "center",
        tooltip = core.sourceName(source.key) .. ": " .. item.name .. "\n" .. item.from .. " → " .. item.to }, {
        ui.glyph({ name = icons[category(source)], size = 17, color = "on_surface_variant" }),
        ui.label({ text = item.name, flexGrow = 1, fontWeight = "semibold", fontSize = 14, maxLines = 1 }),
        ui.label({ text = item.from, maxWidth = 108, color = "on_surface_variant", fontSize = 13, maxLines = 1 }),
        ui.glyph({ name = "arrow-right", size = 15, color = "on_surface_variant" }),
        ui.label({ text = item.to, maxWidth = 108, color = "primary", fontSize = 13, maxLines = 1 }),
    })
end

local function toolbar(s)
    local counts = { All = s.total }
    for _, source in ipairs(s.counts) do
        local name = category(source)
        counts[name] = (counts[name] or 0) + source.n
    end
    local filters = {
        ui.glyph({ name = "search", size = 19, color = "on_surface_variant" }),
        ui.input({ key = "search-" .. inputKey, value = query, flexGrow = 1, frameVisible = false,
            placeholder = "Search packages", fontSize = 14, onChange = "filterPackages" }),
        ui.button({ glyph = "backspace", variant = "ghost", controlSize = "sm", visible = query ~= "",
            tooltip = "Clear search", onClick = function()
                inputKey = inputKey + 1
                filterPackages("")
            end }),
    }
    for _, name in ipairs({ "All", "Pacman", "AUR" }) do
        local n = counts[name]
        if n ~= nil then
            table.insert(filters, ui.button({
                key = "filter-" .. name, text = name .. "  " .. n, glyph = icons[name], glyphSize = 16,
                controlSize = "sm", selected = active == name, variant = "ghost", enabled = n > 0,
                onClick = function() if n > 0 then active = name; render() end end,
            }))
        end
    end
    return ui.row({ gap = 6, align = "center", paddingH = 4 }, filters)
end

local function packages(rows, s)
    table.insert(rows, toolbar(s))
    local chunks, needle, capped = {}, query:lower(), false
    for _, source in ipairs(s.counts) do
        if active == "All" or active == category(source) then
            local group = {}
            for _, item in ipairs(source.items) do
                if needle == "" or item.name:lower():find(needle, 1, true) then
                    table.insert(group, packageRow(item, source))
                    if #group == 50 then
                        table.insert(chunks, ui.column({ gap = 0 }, group))
                        group = {}
                    end
                end
            end
            if #group > 0 then table.insert(chunks, ui.column({ gap = 0 }, group)) end
            if source.n > #source.items then capped = true end
        end
    end
    if #chunks == 0 then table.insert(chunks, ui.label({ text = "No matching packages" })) end
    table.insert(rows, ui.scroll({ key = active .. ":" .. query, gap = 0, flexGrow = 1 }, chunks))
    if capped then
        table.insert(rows, ui.label({ text = "List limited to " .. core.LIST_LIMIT .. " packages per source",
            color = "on_surface_variant", fontSize = 12 }))
    end
end

local function headerRow(s, busy, canCheck)
    local title = { ui.label({ text = core.status(s), fontSize = 19, fontWeight = "bold",
        color = s.phase == "error" and "error" or "on_surface", maxLines = 2 }) }
    if s.checkedAt then
        table.insert(title, ui.label({ text = "Checked " .. s.checkedAt, color = "on_surface_variant", fontSize = 13 }))
    end
    local header = { ui.column({ gap = 4, flexGrow = 1 }, title) }
    if not busy and s.downloadBytes and noctalia.getConfig("show_download_size") ~= false then
        table.insert(header, ui.column({ gap = 4, paddingH = 12 }, {
            ui.row({ gap = 6, align = "center" }, {
                ui.glyph({ name = "download", size = 18, color = "primary" }),
                ui.label({ text = "≈ " .. core.formatDownload(s.downloadBytes), fontSize = 16,
                    fontWeight = "semibold", color = "primary" }),
            }),
            ui.label({ text = "Pacman download", color = "on_surface_variant", fontSize = 13 }),
        }))
    end
    table.insert(header, ui.button({ glyph = "refresh", variant = "ghost", enabled = canCheck, tooltip = "Check for updates",
        onClick = function() if canCheck then shared.request("check") end end }))
    table.insert(header, ui.button({ glyph = "close", variant = "ghost", visible = showClose, tooltip = "Close", onClick = panel.close }))
    return ui.row({ gap = 6, align = "center", paddingV = 4 }, header)
end

render = function()
    local s = snapshot
    local busy = s.phase == "checking" or s.phase == "running"
    local canCheck = not busy and not s.updateBlocked
    local canUpdate = canCheck and s.total > 0
    local rows = { headerRow(s, busy, canCheck) }
    local function problem(text)
        if text then table.insert(rows, ui.label({ text = text, tooltip = text, color = "error", maxLines = 3 })) end
    end
    if not available and not s.error then problem("Topgrade is not installed") end
    problem(s.error)
    problem(s.updateError)
    if s.updateBlocked then problem("Updates blocked: " .. s.updateBlocked) end
    local showWarnings = warningsOpen and #s.unknown > 0
    if #s.unknown > 0 then
        table.insert(rows, ui.button({ key = "unknown-summary", variant = "ghost", glyph = "alert-triangle",
            text = warningsOpen and "Hide warnings" or "Check warnings: " .. #s.unknown,
            onClick = function() warningsOpen = not warningsOpen; render() end }))
    end
    if showWarnings then
        local warnings = {}
        for _, warning in ipairs(s.unknown) do
            table.insert(warnings, ui.label({ text = warning, maxLines = 8, tooltip = warning }))
        end
        table.insert(rows, ui.scroll({ gap = 10, flexGrow = 1 }, warnings))
    elseif not busy and s.total > 0 then
        packages(rows, s)
    elseif s.phase == "clean" and s.complete then
        for _, source in ipairs(s.counts) do
            table.insert(rows, ui.label({ text = core.sourceName(source.key) .. " up to date", color = "on_surface_variant" }))
        end
    end
    table.insert(rows, ui.separator({}))
    table.insert(rows, ui.row({ gap = 10, justify = "space_between", align = "center" }, {
        ui.button({ text = "Dismiss", glyph = "eye-off", variant = "ghost", tooltip = "Hide until the next check",
            onClick = function() shared.request("dismiss"); panel.close() end }),
        ui.button({ glyph = "terminal", text = "Run Topgrade", variant = "primary", enabled = canUpdate,
            tooltip = "Run all configured steps in a terminal, including uncounted steps",
            onClick = function()
                if not canUpdate then return end
                shared.request("update")
                panel.close()
            end }),
    }))
    panel.render(ui.column({ gap = 10, align = "stretch", flexGrow = 1 }, rows))
end

function filterPackages(value)
    query = value
    render()
end

local function changed(value)
    snapshot = value or { phase = "idle", total = 0, counts = {}, unknown = {} }
    if snapshot.phase == "checking" then query, active, warningsOpen = "", "All", false end
    available = noctalia.commandExists("topgrade")
    render()
end

function onOpen()
    showClose = noctalia.getSetting("shell.show_close_buttons") ~= false
    changed(noctalia.state.get(shared.STATE))
end
function onClose()
    snapshot, query, active, warningsOpen = nil, "", "All", false
end
noctalia.state.watch(shared.STATE, function(value) if snapshot then changed(value) end end)
