-- The manifest loads before Lua, so its icon must agree with the runtime catalog.
local ui = dofile("tests/support/ui.lua")
local ns = dofile("tests/support/load_addon.lua")
local icons, W = ns.icons, ns.Widgets

local manifest = dofile("tests/support/manifest.lua")
assert(manifest.icon == icons.addon, "Addon icon differs from the manifest")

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
