local fixture = {
    {modmask = 64, key = "RETURN", description = "Open browser"},
    {modmask = 64, key = "1", description = "Switch to workspace 1"},
    {modmask = 64, key = "2", description = "Switch to workspace 2"},
    {modmask = 65, key = "LEFT", description = "Open notes"},
}
local tree, pending, decodes, showClose, tick = nil, {}, 0, true, false
local function find(node, prop, value)
    if node.props[prop] == value then return node end
    for _, child in ipairs(node.children) do
        local match = find(child, prop, value)
        if match then return match end
    end
end
local function text(value) return find(tree, "text", value) end
local function reply(raw, truncated)
    table.remove(pending, 1)({exitCode = 0, stdout = raw, stdoutTruncated = truncated})
    if tick then onFrameTick() end
    assert(not tick)
end

require = dofile
ui = {}
for _, name in ipairs({"row", "column", "label", "glyph", "separator", "scroll", "button", "input"}) do
    ui[name] = function(props, children)
        assert(not children or #children <= 128)
        return {props = props, children = children or {}}
    end
end
noctalia = {
    focusedOutputName = function() return "test" end,
    outputs = function() return {{name = "test", height = 1080}} end,
    tr = function(id) return id end,
    trp = function(_, count) return tostring(count) end,
    getSetting = function(key) assert(key == "shell.show_close_buttons"); return showClose end,
    json = {decode = function(raw)
        decodes = decodes + 1
        if raw == "[" then error("bad response") end
        return raw == "[]" and {} or fixture
    end},
    fuzzyScore = function(query, value)
        if query == "obr" and value == "Open browser" then return 0 end
        return value:lower():find(query, 1, true)
    end,
    runAsync = function(argv, cb)
        assert(table.concat(argv, " ") == "hyprctl -j binds")
        pending[#pending + 1] = cb
        return true
    end,
}
panel = {render = function(value) tree = value end, setNeedsFrameTick = function(value) tick = value end}
dofile("panel.luau")
onOpen()
reply("[1]")
assert(text("4") and text("Switch to workspace 1–2"))
assert(find(tree, "name", "brand-windows") and find(tree, "name", "arrow-left"))
assert(text("Shift") and find(tree, "name", "arrow-big-up"))
assert(text("Return") and find(tree, "name", "corner-down-left"))
local cached = text("Open browser")
text("Workspaces").props.onClick()
assert(text("2") and not text("Open notes"))
searchChanged("workspace 2")
assert(text("Switch to workspace 2") and not text("Switch to workspace 1–2"))
searchChanged("OBR")
assert(text("no_matches"))
text("all").props.onClick()
assert(text("Open browser") == cached and text("1"))
for _, chord in ipairs({"Super+Return", "Super + Enter"}) do
    searchChanged(chord)
    assert(text("Open browser") == cached and #pending == 0)
end
onKey("ctrl+f", true, false)
assert(find(tree, "key", "search-2").props.selectAll)
find(tree, "tooltip", "clear").props.onClick()
assert(text("Open notes"))
onKey("ctrl+r", true, false)
refresh()
assert(#pending == 1)
reply("[")
assert(text("stale") and text("Open browser") == cached)
refresh(); reply("[]", true)
assert(text("Open browser") == cached, "truncated output must not replace cached shortcuts")
refresh(); onClose()
showClose = false
onOpen()
reply("[]")
assert(text("Open browser") and not find(tree, "tooltip", "close").props.visible)
reply("[1]")
assert(decodes == 2 and text("Open browser") == cached)
for i = 1, 300 do fixture[i] = {modmask = 0, key = "F1", description = "Open " .. i} end
refresh(); reply("[2]")
assert(text("300") and text("Open 300"))
refresh(); reply("[]")
assert(text("empty") and not text("Open 300"))
onClose()

local toggles = 0
barWidget = {setGlyph = function() end, setTooltip = function() end}
noctalia.togglePanel = function(id) assert(id == "vantesh/hyprbinds:cheatsheet"); toggles = toggles + 1 end
dofile("widget.luau")
onClick()
local results
launcher = {setResults = function(_, value) results = value end}
dofile("launcher.luau")
onQuery("shortcuts"); assert(results[1].id == "open")
onQuery("unmatched"); assert(#results == 0)
onActivate("unknown"); onActivate("open")
assert(toggles == 2 and #pending == 0)
print("ui: passed")
