local _, ns = ...
local action = "GUILDRAIDROSTER_TOGGLE"
local Bindings = { label = "Toggle " .. ns.labels.title, defaultKey = "CTRL-J" }
ns.Bindings = Bindings

BINDING_HEADER_GUILDRAIDROSTER = ns.labels.title
_G["BINDING_NAME_" .. action] = Bindings.label

local function context()
    return C_KeyBindings.GetBindingContextForAction(action)
end

function Bindings.GetKeys()
    return GetBindingKey(action, nil, context())
end

local function occupied(key, allowed)
    local bindingContext = context()
    local binding = GetBindingAction(key, nil, bindingContext) or ""
    local override = GetBindingAction(key, true, bindingContext) or ""
    return (binding ~= "" and binding ~= allowed) or (override ~= "" and override ~= allowed)
end

-- WoW appends keys. When editing the first slot, put the second back after it.
local function replaceKeys(slot, before, after)
    local bindingContext = context()
    for i = slot, #before do
        if not SetBinding(before[i], nil, bindingContext) then return false end
    end
    for i = slot, #after do
        if not SetBinding(after[i], action, bindingContext) then return false end
    end
    return true
end

local function saveKeys(slot, keys, desired)
    if not replaceKeys(slot, keys, desired) then
        replaceKeys(slot, { Bindings.GetKeys() }, keys)
        return false, "WoW could not change that shortcut."
    end
    SaveBindings(GetCurrentBindingSet())
    return true
end

function Bindings.SetKey(slot, key)
    if InCombatLockdown() then return false, "Shortcuts cannot be changed in combat." end
    local keys = { Bindings.GetKeys() }
    if keys[slot] == key then return true end
    if key and occupied(key) then return false, "That shortcut is already in use." end

    slot = math.min(slot, #keys + 1)
    local desired = { unpack(keys) }
    if key then desired[slot] = key else table.remove(desired, slot) end
    return saveKeys(slot, keys, desired)
end

-- An explicit reset replaces both GRR slots together, even if the default is in slot two.
function Bindings.RestoreDefault()
    local keys = { Bindings.GetKeys() }
    if keys[1] == Bindings.defaultKey and not keys[2] then return true end
    if InCombatLockdown() then return false, "Shortcuts unchanged during combat." end
    if occupied(Bindings.defaultKey, action) then
        return false, GetBindingText(Bindings.defaultKey) .. " is already in use. Shortcuts unchanged."
    end
    return saveKeys(1, keys, { Bindings.defaultKey })
end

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

    local checked = database.bindingDefaultsChecked
    if checked[scope] then return true end

    -- Only seed an unused key. Remember the check so clearing a binding stays intentional.
    checked[scope] = true
    if Bindings.GetKeys() or occupied(Bindings.defaultKey) then return true end
    if Bindings.SetKey(1, Bindings.defaultKey) then return true end
    checked[scope] = nil
    return false
end

local function registerBinding(category, bindingIndex)
    -- Use the same native editor and binding action as the Keybindings menu.
    local entry = CreateKeybindingEntryInitializer(bindingIndex, true)
    entry:AddSearchTags(Bindings.label)
    entry:AddShownPredicate(function()
        local index = C_KeyBindings.GetBindingIndex(action)
        if not index then return false end
        entry.data.bindingIndex = index
        return true
    end)
    Settings.RegisterInitializer(category, entry)
end

function Bindings.Initialize(database, category)
    local loader = CreateFrame("Frame")
    local registered = false
    local function initialize(frame)
        if not IsLoggedIn() then return end
        local bindingIndex = C_KeyBindings.GetBindingIndex(action)
        if not bindingIndex then return end

        if not registered then
            registerBinding(category, bindingIndex)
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
