-- Check source conventions in the modules WoW actually loads. Fixture data, protocol
-- compatibility tests and independent expectations in tests/ can still use literals.
local ns = dofile("tests/support/load_addon.lua")
local manifest = dofile("tests/support/manifest.lua")
local captions = dofile("tests/support/captions.lua")(ns)
local profileSuffix = { Spec = true, Role = true, Talents = true }

local function check(path, line)
    if line:match("^%s*%-%-") then return end
    if path ~= "Data/Icons.lua" and line:find("Interface\\\\", 1, true) then return "use ns.icons" end
    if path:match("^UI/Style/") then return end

    for _, value in line:gmatch([=[(["'])(.-)%1]=]) do
        if value:match("^GameFont") or value == "GameTooltipText" then return "use style.fonts" end
        if value:match("Template$") then return "use style.templates" end
        if value:find("|cff", 1, true) then return "use style.ColorEscape" end
        if path:match("^UI/") and captions[value] then return "use the shared caption for " .. value end
        if path ~= "Data/Keys.lua" and ns.optionKey[value] then return "use ns.optionKey" end
    end
    for suffix in line:gmatch([=[%.%.%s*["'](%a+)["']]=]) do
        if profileSuffix[suffix] then return "use ns.profileFields" end
    end
    if not path:match("^UI/") then return end

    -- Ignore prose and array indices. Zero, unit offsets and arithmetic (e.g. 2 * inset)
    -- are intentional. Direct arguments and local constants should name their source.
    local code = line:gsub([=[(["']).-%1]=], ""):gsub("%-%-.*", ""):gsub("%[%d+%]", "")
    local colorCall = code:find("Color") or code:find("W%.Fill") or code:find(":AddLine") or code:find(":AddDoubleLine")
    if (colorCall or code:find("{")) and code:match("%d[.%d]*%s*,%s*%d[.%d]*%s*,%s*%d") then
        return "use style.colors or the icon crop catalog"
    end
    if code:match(":SetAlpha%(%s*0?%.%d") then return "use style.opacity" end
    if code:match(":SetTexCoord%(%s*0?%.%d") then return "use ns.icons.crop" end
    if code:match(":Set%w+%(") or code:match("W%.%w+%(") or code:match("Dialogs%.%w+%(")
        or code:match("^%s*local%s+[%w_, ]+%s*=%s*%-?%d") then
        for number in (code .. ","):gmatch("[%(,=]%s*(%-?%d+)%s*%f[,%)]") do
            if math.abs(tonumber(number)) > 1 then return "use named dimensions, spacing or limits" end
        end
    end
end

local function reject(example)
    assert(check("UI/Example.lua", example), "A convention check missed " .. example)
end
reject('label:SetPoint("LEFT", 8, 0)')
reject('local width = 100')
reject('row:SetTextColor(1, 0, 0)')
reject('button:SetAlpha(0.4)')
reject('W.Text(panel, "GameFontNormal")')
reject(('local label = "%s"'):format(ns.labels.duplicate))
reject('player[choice .. "Spec"]')
assert(not check("UI/Example.lua", "row:SetWidth(width - 2 * inset)"))

for _, path in ipairs(manifest.modules) do
    local number = 0
    for line in io.lines(path) do
        number = number + 1
        local problem = check(path, line)
        if problem then error(("%s:%d: %s\n%s"):format(path, number, problem, line)) end
    end
end
print("Passed style, icon, caption and identifier conventions")
