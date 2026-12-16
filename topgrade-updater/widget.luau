--!nonstrict
local core = require("./core.luau")
local shared = require("./shared.luau")
local function render(s)
    s = s or { phase = "idle" }
    local total = s.total or 0
    local uncertain = #(s.unknown or {}) > 0
    local glyph = noctalia.getConfig("glyph") or ""
    local checking = s.phase == "checking"
    local color = checking and "on_surface_variant"
        or ((s.phase == "error" or s.updateBlocked or s.updateError or uncertain) and "error"
        or (total > 0 and "primary" or "on_surface"))
    local text = checking and "" or ((total > 0 and tostring(total) or "") .. (uncertain and "?" or ""))
    if #glyph > 1 and utf8.len(glyph) == 1 then
        -- Literal symbols need the widget's text font, not Noctalia's Tabler font.
        barWidget.setImage("")
        barWidget.setColor(color)
        barWidget.setText(text == "" and glyph or (glyph .. " " .. text))
    else
        barWidget.setGlyph(glyph ~= "" and glyph or (s.hasArchSources and "pacman" or "settings"))
        barWidget.setGlyphColor(color)
        barWidget.setColor("on_surface")
        barWidget.setText(text)
    end
    barWidget.setVisible(not core.hidden(s, noctalia.getConfig("hide_on_empty")))
    local status = s.updateBlocked and ("Updates blocked: " .. s.updateBlocked)
        or s.updateError or s.error or core.status(s)
    local tooltip = {
        { key = "Topgrade", value = noctalia.commandExists("topgrade") and "OK" or "Not found" },
        { key = "Status", value = status },
    }
    if not checking then
        for _, source in ipairs(s.counts or {}) do
            table.insert(tooltip, { key = core.sourceName(source.key), value = tostring(source.n) })
        end
        if s.downloadBytes and noctalia.getConfig("show_download_size") ~= false then
            table.insert(tooltip, { key = "Pacman download", value = "≈ " .. core.formatDownload(s.downloadBytes) })
        end
    end
    if uncertain then
        table.insert(tooltip, { key = "Check warnings", value = table.concat(s.unknown, "\n") })
    end
    if s.checkedAt then table.insert(tooltip, { key = "Last checked", value = s.checkedAt }) end
    barWidget.setTooltip(tooltip)
end
noctalia.state.watch(shared.STATE, render)
function onClick() noctalia.togglePanel("vantesh/topgrade-updater:panel") end
function onRightClick() shared.request("check") end
render(noctalia.state.get(shared.STATE))
