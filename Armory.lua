local _, ns = ...
local Armory = {}
ns.Armory = Armory

local regions = { US = "us", EU = "eu", KR = "kr", TW = "tw" }
local characterPath = "https://worldofwarcraft.blizzard.com/en-us/forever/%s/armory/character"

local function encode(value)
    return (value:gsub("([^A-Za-z0-9._~%-])", function(character)
        return ("%%%02X"):format(character:byte())
    end))
end

local function withoutRealm(name)
    return name and name:match("^%s*([^%-]+)") or ""
end

local function splitName(name)
    return name:match("^(%S+)%s+(%S+)%s*$")
end

function Armory.GetCharacterLink(player)
    local region = GetCurrentRegionName and regions[GetCurrentRegionName()]
    if not region then return end

    local displayName = withoutRealm(player.name)
    local first, surname = splitName(withoutRealm(player.fullName))
    if not first then first, surname = splitName(displayName) end

    local path = characterPath:format(region)
    if first and surname then return path .. "/" .. encode((first .. "-" .. surname):lower()) end

    local query = displayName:match("^(.-)%s*$")
    if query ~= "" then return path .. "?q=" .. encode(query) end
end
