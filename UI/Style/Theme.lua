local _, ns = ...

-- Style modules populate these defaults before any widgets load.
local style = {}
ns.style = style

-- Blizzard templates determine the native artwork and built-in controls.
style.templates = {
    window = "DefaultPanelTemplate", close = "UIPanelCloseButtonDefaultAnchors", inset = "InsetFrameTemplate",
    button = "UIPanelButtonTemplate", checkbox = "UICheckButtonTemplate",
    dropdown = "WowStyle1DropdownTemplate", compactDropdown = "WowStyle1FilterDropdownTemplate",
    input = "InputBoxTemplate", search = "SearchBoxNineSliceTemplate",
    scrollFrame = "UIPanelScrollFrameTemplate", scrollbar = "MinimalScrollBar",
}

-- Strata and offsets relative to the parent frame level.
style.layers = {
    window = "HIGH", dialog = "DIALOG", drag = "TOOLTIP",
    titleControls = 1, scrollbar = 2, teamDropZone = 3,
}

-- Dimensions use WoW UI units. Only scale the finished layout to fit the screen.
function style.WindowSize()
    local frame = style.window
    local width = frame.rosterWidth + frame.boardWidth + frame.summaryWidth + 2 * (frame.padding + frame.paneGap)
    return width, frame.height
end

function style.FitScale(screenWidth, screenHeight, width, height)
    local margin = 2 * style.window.screenInset
    return math.min(1, (screenWidth - margin) / width, (screenHeight - margin) / height)
end

-- Inline tooltip text and FontStrings should use the same RGB definition.
local function byte(channel) return math.floor(channel * 255 + 0.5) end

function style.ColorEscape(rgb)
    return ("|cff%02x%02x%02x"):format(byte(rgb[1]), byte(rgb[2]), byte(rgb[3]))
end
