local addonName, ns = ...
local OptionKey = ns.optionKey
local database, window
local rosterRequestInterval = 2 -- seconds
local requestTime
local lastKey, lastFallback
local waitingForRoster, currentScope

local function refreshGuild(event, canRequestRoster)
    if not database then return end
    local rosterUpdate = event == "GUILD_ROSTER_UPDATE"
    local request = not rosterUpdate or canRequestRoster == true
    local key, name, fallback = ns.Guild.Identity()
    if key == fallback and fallback and fallback == lastFallback then key = lastKey end
    if key then lastKey, lastFallback = key, fallback end

    local scope = ns.Database.GetScope(database, key, fallback)
    local changedGuild = name and currentScope and currentScope ~= scope
    currentScope = scope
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
    ns.GuildPlans.SetRoster(name and key, scope, members)
    if window then window:SetRoster(key, name, scope, members, byId, onlineCount) end

    local now = GetTime()
    if request and (rosterUpdate or changedGuild or not requestTime or now - requestTime >= rosterRequestInterval) then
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
        refreshGuild()
    end
end

local function handleSlashCommand(message)
    local command, action = (message or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if command == "invites" then
        local batch = window and window.invites
        if not batch then
            print("GRR has no active invitations.")
        elseif action == "stop" then
            window.dialogs.raid:StopInvites()
        else
            print("GRR" .. ns.separator .. batch.title .. ns.separator .. batch.status .. "  /grr invites stop")
        end
        return
    end
    if command ~= "validate" then return GuildRaidRoster_Toggle() end

    if action == "" then
        -- A one-time check ignores the saved build and leaves automatic checks alone.
        ns.Coverage.CheckSpellIDs({})
    elseif action == "on" then
        if type(database.devSpellCheck) ~= "table" then database.devSpellCheck = {} end
        print("GRR automatic spell validation is on.")
        ns.Coverage.CheckSpellIDs(database.devSpellCheck)
    elseif action == "off" then
        database.devSpellCheck = nil
        print("GRR automatic spell validation is off.")
    else
        print("Use /grr validate, /grr validate on, or /grr validate off.")
    end
end

local events = CreateFrame("Frame")
events:RegisterEvent("ADDON_LOADED")
events:SetScript("OnEvent", function(self, event, arg)
    if event == "ADDON_LOADED" then
        if arg ~= addonName then return end
        self:UnregisterEvent("ADDON_LOADED")
        local saved = GuildRaidRosterDB
        if saved == nil then saved = RaidRosterDB end
        local problem
        database, problem = ns.Database.Initialize(saved)
        if not database then
            print(ns.labels.title .. " could not load. " .. problem .. " Saved data was left unchanged.")
            return
        end
        if GuildRaidRosterDB == nil then RaidRosterDB = nil end
        GuildRaidRosterDB = database
        SLASH_GUILDRAIDROSTER1 = "/grr"
        SLASH_GUILDRAIDROSTER2 = "/guildraidroster"
        SLASH_GUILDRAIDROSTER3 = "/rr"
        SlashCmdList.GUILDRAIDROSTER = handleSlashCommand
        ns.InitializeOptions(database, function(key)
            if key == OptionKey.rememberFilters then
                if not database.options[OptionKey.rememberFilters] then
                    for _, scope in pairs(database.scopes) do scope.rosterFilters = nil end
                elseif window then
                    window.guildList.filters:Remember(window.scope)
                end
            end
            if window and window.frame:IsShown() then
                window.options:Refresh()
                if key == OptionKey.placeOnJoin then
                    local raid = window.dialogs.raid
                    if raid.mode == ns.raidAction.invite and window.dialogs.overlay.active == raid then
                        raid:RefreshPreview()
                    end
                end
                if key == OptionKey.showSpecIcons or key == OptionKey.expandTooltips then window:Refresh() end
            end
        end)
        ns.GuildPlans.Start(function()
            if window then window:RefreshGuildPlans() end
        end)
        if type(database.devSpellCheck) == "table" then self:RegisterEvent("PLAYER_LOGIN") end
        self:RegisterEvent("PLAYER_ENTERING_WORLD")
        self:RegisterEvent("PLAYER_GUILD_UPDATE")
        self:RegisterEvent("GUILD_ROSTER_UPDATE")
        self:RegisterEvent("DISPLAY_SIZE_CHANGED")
        self:RegisterEvent("UI_SCALE_CHANGED")
    elseif event == "PLAYER_LOGIN" then
        ns.Coverage.CheckSpellIDs(database.devSpellCheck)
    elseif event == "DISPLAY_SIZE_CHANGED" or event == "UI_SCALE_CHANGED" then
        if window and window.frame:IsShown() then window:Fit() end
    elseif event ~= "PLAYER_GUILD_UPDATE" or not arg or arg == "player" then
        refreshGuild(event, arg)
    end
end)
