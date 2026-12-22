-- Use the game's file order so tests cannot silently omit an extracted module.
-- Most suites provide their own startup stubs after loading the other files.
local includeCore = ...
local ns = {}
for _, path in ipairs(dofile("tests/support/manifest.lua").modules) do
    if includeCore or path ~= "Core.lua" then assert(loadfile(path))("GuildRaidRoster", ns) end
end
-- When run as a script, also check this suite's own UI lookups.
if arg and arg[0] and arg[0]:match("%.lua$") then
    dofile("tests/support/assert_label_lookups.lua")(ns, arg[0])
end
return ns
