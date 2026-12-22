-- The manifest loads before Lua, so its icon must agree with the runtime catalog.
local ui = dofile("tests/support/ui.lua")
local ns = dofile("tests/support/load_addon.lua")
local icons, W = ns.icons, ns.Widgets

local manifestIcon
for line in io.lines("GuildRaidRoster.toc") do
    manifestIcon = line:match("^## IconTexture:%s*(%S+)") or manifestIcon
    local module = line:match("^%s*([^#%s]+%.lua)%s*$")
    if module then
        local path = module:gsub("\\", "/")
        if path ~= "Data/Icons.lua" then
            for source in io.lines(path) do
                assert(not source:find("Interface\\\\", 1, true), "Move the artwork path in " .. path .. " to Data/Icons.lua")
            end
        end
    end
end
assert(manifestIcon == icons.addon, "Addon icon differs from the manifest")

-- Without Blizzard specialization data, every spec still needs a usable texture.
local texture = ui.widget()
for token, class in pairs(ns.classes) do
    W.ClassIcon(texture, token)
    assert(class.icon and texture.texture == class.icon, token)
    for _, spec in ipairs(class.specs) do
        W.ClassIcon(texture, token, spec)
        assert(spec[4] and texture.texture == spec[4], token .. " " .. spec[1])
    end
end
W.ClassIcon(texture, nil)
assert(texture.texture == icons.unknownClass)
for _, role in ipairs(ns.assignedRoles) do assert(icons.roles[role].texture, role) end
assert(icons.roles[ns.roleKey.ranged].texture == ns.SpecIcons("HUNTER").marksmanship)

print("Passed addon artwork, class and spec fallbacks, and shared role icons")
