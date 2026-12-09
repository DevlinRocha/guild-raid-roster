local _, ns = ...
local action = "GUILDRAIDROSTER_TOGGLE"
local defaultKey = "CTRL-J"

BINDING_HEADER_GUILDRAIDROSTER = "Guild Raid Roster"
_G["BINDING_NAME_" .. action] = "Toggle Guild Raid Roster"

local function applyDefault(database)
    if InCombatLockdown() then return false end

    local bindingSet = GetCurrentBindingSet()
    local scope
    if bindingSet == Enum.BindingSet.Account then
        scope = "account"
    elseif bindingSet == Enum.BindingSet.Character then
        scope = UnitGUID("player")
    end
    if not scope then return false end

    database.bindingDefaultsChecked = database.bindingDefaultsChecked or {}
    local checked = database.bindingDefaultsChecked
    if checked[scope] then return true end

    -- Only seed an unused key. Remember the check so clearing a binding stays intentional.
    local existingAction = GetBindingAction(defaultKey)
    if GetBindingKey(action) or (existingAction and existingAction ~= "") then
        checked[scope] = true
        return true
    end
    if not SetBinding(defaultKey, action) then return false end
    checked[scope] = true
    SaveBindings(bindingSet)
    return true
end

local function registerOptions(bindingIndex)
    local category = Settings.RegisterVerticalLayoutCategory(BINDING_HEADER_GUILDRAIDROSTER)
    -- Use the same native editor and binding action as the Keybindings menu.
    local entry = CreateKeybindingEntryInitializer(bindingIndex, true)
    entry:AddSearchTags(_G["BINDING_NAME_" .. action])
    entry:AddShownPredicate(function()
        local index = C_KeyBindings.GetBindingIndex(action)
        if not index then return false end
        entry.data.bindingIndex = index
        return true
    end)
    Settings.RegisterInitializer(category, entry)
    Settings.RegisterAddOnCategory(category)
end

function ns.InitializeBindings(database)
    local loader = CreateFrame("Frame")
    local registered = false
    local function initialize(frame)
        if not IsLoggedIn() then return end
        local bindingIndex = C_KeyBindings.GetBindingIndex(action)
        if not bindingIndex then return end

        if not registered then
            registerOptions(bindingIndex)
            registered = true
        end
        if applyDefault(database) then frame:UnregisterAllEvents() end
    end

    loader:SetScript("OnEvent", initialize)
    loader:RegisterEvent("PLAYER_LOGIN")
    loader:RegisterEvent("BINDINGS_LOADED")
    loader:RegisterEvent("PLAYER_REGEN_ENABLED")
    initialize(loader)
end
