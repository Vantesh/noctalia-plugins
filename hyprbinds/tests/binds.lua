local binds = dofile("binds.luau")
local fixture = {}
noctalia = {json = {decode = function() return fixture end}}
for i = 1, 10 do
    fixture[i] = {modmask = 65, key = tostring(i % 10), description = "Move to workspace " .. i .. " (silent)"}
end
fixture[11] = {modmask = 12, key = "", keycode = 32, submap = "resize", dispatcher = "HL.Dispatcher(move)", arg = "57"}
fixture[12] = {modmask = 0, key = "mouse:272", dispatcher = "exec", arg = "/nix/store/hash/bin/kitty --private"}
fixture[13] = {modmask = 64, key = "E", dispatcher = "function: 0x123", release = true}
local rows = binds.decode("[...]")
local compact = binds.compact(rows)
assert(#rows == 13 and #compact == 5)
assert(compact[1].count == 9 and compact[1].description == "Move to workspace 1–9 (silent)")
assert(compact[1].shortcut == "Super + Shift + 1–9")
assert(compact[2].shortcut == "Super + Shift + 0")
assert(rows[11].shortcut == "Ctrl + Alt + Code 32" and rows[11].header == "Submap: resize")
assert(rows[11].description == "move" and rows[12].description == "exec kitty")
assert(rows[13].description == "Lua callback (release)")
rows[2].shortcut = "Super + 2"
assert(binds.compact(rows)[1] == rows[1], "different modifiers must break a range")
assert(not binds.decode("{}"))
fixture = {
    {modmask = 64, key = "N", description = "Open notes"},
    {modmask = 64, key = "B", description = "Open web browser"},
    {modmask = 64, key = "R", description = "Open resource monitor"},
    {modmask = 0, key = "XF86MonBrightnessUp", description = "Increase brightness"},
    {modmask = 64, key = "S", description = "Screenshot focused monitor"},
}
rows = binds.decode("[...]")
assert(rows[1].header == "Desktop tools" and rows[2].header == "Applications")
assert(rows[3].header == "System" and rows[4].header == "Display" and rows[5].header == "Capture")
print("binds: passed")
