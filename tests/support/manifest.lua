-- Use the same file order for the loader and repository-wide convention checks.
local manifest = { modules = {} }
for line in io.lines("GuildRaidRoster.toc") do
    manifest.icon = line:match("^## IconTexture:%s*(%S+)") or manifest.icon
    local file = line:match("^%s*([^#%s]+%.lua)%s*$")
    if file then manifest.modules[#manifest.modules + 1] = file:gsub("\\", "/") end
end
assert(#manifest.modules > 0, "No Lua files found in the addon manifest")
return manifest
