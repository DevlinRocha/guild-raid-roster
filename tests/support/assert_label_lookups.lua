-- Look up controls by shared captions. Literal assertions about rendered output
-- and lookups by user-entered names (for example a custom view) remain valid.
return function(ns, path)
    local captions = {}
    local function collect(values)
        for _, value in pairs(values) do
            if type(value) == "table" then
                collect(value)
            else
                captions[value] = true
            end
        end
    end
    collect(ns.labels)
    collect(ns.Coverage.presets)
    collect(ns.coverageStatus)
    for _, role in pairs(ns.roles) do captions[role.name] = true end
    for _, option in ipairs(ns.optionDefinitions) do captions[option.label] = true end

    local number = 0
    for line in io.lines(path) do
        number = number + 1
        if not line:match("^%s*%-%-") then
            for _, caption in line:gmatch("%[%s*([\"'])(.-)%1%s*%]") do
                if captions[caption] then
                    error(("%s:%d: use the shared caption for %q"):format(path, number, caption))
                end
            end
        end
    end
end
