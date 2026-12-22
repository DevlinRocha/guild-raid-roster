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
-- When run as a script, also check this suite's own UI lookups.
if arg and arg[0] and arg[0]:match("%.lua$") then
    dofile("tests/support/assert_label_lookups.lua")(ns, arg[0])
end
return ns
