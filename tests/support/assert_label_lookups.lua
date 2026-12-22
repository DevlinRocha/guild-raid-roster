-- Look up controls by shared captions. Literal assertions about rendered output
-- and lookups by user-entered names (for example a custom view) remain valid.
return function(ns, path)
    local captions = dofile("tests/support/captions.lua")(ns)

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
