local addonName, ns = ...
local database, window
local requestTime
local lastKey, lastFallback
local waitingForRoster

function ns.RefreshGuild(request)
    if not window or not window.frame:IsShown() then return end
    local key, name, fallback = ns.Guild.Identity()
    if key == fallback and fallback and fallback == lastFallback then key = lastKey end
    if key then lastKey, lastFallback = key, fallback end

    local scope = ns.Plans.GetScope(database, key, fallback)
    local changedGuild = name and window.scope and window.scope ~= scope
    if not request or not name then
        waitingForRoster = false
    elseif changedGuild then
        -- After changing guilds, the client can briefly return the previous guild's members.
        waitingForRoster = true
    end
    local members, byId, onlineCount
    if name and scope and not waitingForRoster then
        members, byId, onlineCount = ns.Guild.Read(scope)
    end
    window:SetRoster(key, name, scope, members, byId, onlineCount)

    local now = GetTime()
    if request and (changedGuild or not requestTime or now - requestTime >= 2) then
        requestTime = now
        ns.Guild.Request()
    end
end

function GuildRaidRoster_Toggle()
    if not database then return end
    window = window or ns.CreateWindow(database)
    if window.frame:IsShown() then
        window.frame:Hide()
    else
        window:Fit()
        window.frame:Show()
        ns.RefreshGuild(true)
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, arg)
    if event == "ADDON_LOADED" then
        if arg ~= addonName then return end
        GuildRaidRosterDB = ns.Plans.Initialize(GuildRaidRosterDB or RaidRosterDB)
        RaidRosterDB = nil
        database = GuildRaidRosterDB
        SLASH_GUILDRAIDROSTER1 = "/grr"
        SLASH_GUILDRAIDROSTER2 = "/guildraidroster"
        SLASH_GUILDRAIDROSTER3 = "/rr"
        SlashCmdList.GUILDRAIDROSTER = GuildRaidRoster_Toggle
        ns.InitializeBindings(database)
        self:UnregisterEvent("ADDON_LOADED")
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:RegisterEvent("PLAYER_GUILD_UPDATE")
        self:RegisterEvent("GUILD_ROSTER_UPDATE")
        self:RegisterEvent("DISPLAY_SIZE_CHANGED")
        self:RegisterEvent("UI_SCALE_CHANGED")
    elseif event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then
        if window and window.frame:IsShown() then window:Fit() end
    elseif event ~= "PLAYER_GUILD_UPDATE" or not arg or arg == "player" then
        ns.RefreshGuild(event ~= "GUILD_ROSTER_UPDATE")
    end
end)
