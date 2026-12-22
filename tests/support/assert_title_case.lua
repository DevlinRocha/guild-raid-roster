-- Only for English captions written by GRR. Player names and game text keep their own casing.
local connectors = {
    a = true, an = true, the = true, ["and"] = true, ["or"] = true, as = true,
    at = true, by = true, ["for"] = true, from = true, ["in"] = true, of = true,
    on = true, to = true, with = true,
}

return function(caption)
    assert(type(caption) == "string" and caption ~= "", "Missing caption")
    for first, word, after in caption:gmatch("()(%a+)()") do
        local lower = word:lower()
        if first > 1 and after <= #caption and connectors[lower] then
            assert(word == lower, "Expected lowercase " .. lower .. " in " .. caption)
        else
            assert(word:match("^%u"), "Expected title case in " .. caption)
        end
    end
end
