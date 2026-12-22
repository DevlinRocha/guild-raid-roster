-- UI source checks and test selectors use the same set of known captions.
return function(ns)
    local captions = {}
    local function collect(values)
        for _, value in pairs(values) do
            if type(value) == "table" then collect(value) else captions[value] = true end
        end
    end
    collect(ns.labels)
    for _, role in pairs(ns.roles) do captions[role.name] = true end
    for _, option in ipairs(ns.optionDefinitions) do captions[option.label] = true end
    return captions
end
