-- Use the game's file order so tests cannot silently omit an extracted module.
-- Most suites provide their own startup stubs after loading the other files.
local includeCore = ...
local ns = {}
for line in io.lines("GuildRaidRoster.toc") do
    local file = line:match("^%s*([^#%s]+%.lua)%s*$")
    if file and (includeCore or file ~= "Core.lua") then
        local path = file:gsub("\\", "/")
        assert(loadfile(path))("GuildRaidRoster", ns)
    end
end
return ns
