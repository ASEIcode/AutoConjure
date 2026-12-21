-- AutoConjure minimap button and its quick-switch menu.
-- Plain frames only (no LibDBIcon, no Blizzard drop-down menus), so nothing can taint
-- Blizzard's own UI. The menu closes itself when you enter combat.
--   Left-click: conjure / stop Right-click: quick switches
--   Shift+right-click: options Middle-click: list the commands in chat
--   Drag: move it around the minimap

local ADDON, ns = ...
local function DB() return ns.GetDB() end

local button, menu

local function SetPosition()
    local angle = math.rad(DB().minimapAngle or 200)
    local r = (Minimap:GetWidth() / 2) + 5
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * r, math.sin(angle) * r)
end

---------------------------------------------------------------------------
-- Quick-switch menu (right-click)
---------------------------------------------------------------------------
local EVO_NEXT = { on = "auto", auto = "off", off = "on" }
local EVO_TEXT = { on = "always", auto = "not in dungeons/raids", off = "never" }

local ROWS = {
    { "Keep buffs up", function() return DB().buffs end, function() DB().buffs = not DB().buffs end },
    { "Mana gems", function() return DB().gems end, function() DB().gems = not DB().gems end },
    { "Drink at the end", function() return DB().drink end, function() DB().drink = not DB().drink end },
    { "Exact amounts", function() return DB().exact end, function() DB().exact = not DB().exact end },
    { "Recast buffs every time", function() return DB().buffAlways end, function() DB().buffAlways = not DB().buffAlways end },
    { "Arcane Brilliance in a group", function() return DB().groupBuff end, function() DB().groupBuff = not DB().groupBuff end },
    { "Login reminder", function() return DB().loginAlert end, function() DB().loginAlert = not DB().loginAlert end },
    { "Dungeon reminder", function() return DB().instanceAlert end, function() DB().instanceAlert = not DB().instanceAlert end },
    { function() return "Evocation: " .. EVO_TEXT[DB().evo] end, nil, function() DB().evo = EVO_NEXT[DB().evo] or "on" end },
}

local function RefreshMenu()
    for _, row in ipairs(menu.rows) do row.refresh() end
end

local function MakeMenu()
    menu = CreateFrame("Frame", nil, UIParent, "BasicFrameTemplateWithInset")
    menu:SetFrameStrata("DIALOG")
    menu:SetClampedToScreen(true)
    menu:EnableMouse(true)
    menu:SetSize(240, 40 + #ROWS * 22 + 28)
    menu.title = menu:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    menu.title:SetPoint("TOP", 0, -6)
    menu.title:SetText("AutoConjure")
    menu.rows = {}
    for i, def in ipairs(ROWS) do
        local row = CreateFrame("Button", nil, menu)
        row:SetSize(216, 20)
        row:SetPoint("TOPLEFT", 12, -28 - (i - 1) * 22)
        row:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight", "ADD")
        local check = row:CreateTexture(nil, "ARTWORK")
        check:SetSize(18, 18)
        check:SetPoint("LEFT", 0, 0)
        local text = row:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        text:SetPoint("LEFT", 22, 0)
        text:SetJustifyH("LEFT")
        row.refresh = function()
            if def[2] then
                check:Show()
                check:SetTexture(def[2]() and "Interface\\Buttons\\UI-CheckBox-Check" or "Interface\\Buttons\\UI-CheckBox-Up")
                text:SetText(def[1])
            else
                check:Hide()
                text:SetText(type(def[1]) == "function" and def[1]() or def[1])
            end
        end
        row:SetScript("OnClick", function()
            def[3]()
            RefreshMenu()
        end)
        menu.rows[i] = row
    end
    local more = CreateFrame("Button", nil, menu, "UIPanelButtonTemplate")
    more:SetSize(120, 22)
    more:SetPoint("BOTTOM", 0, 10)
    more:SetText("All options")
    more:SetScript("OnClick", function()
        menu:Hide()
        ns.OpenOptions()
    end)
end

local function ToggleMenu()
    if not menu then MakeMenu() end
    if menu:IsShown() then menu:Hide() return end
    menu:ClearAllPoints()
    menu:SetPoint("TOPRIGHT", button, "BOTTOMLEFT", 0, 0)
    RefreshMenu()
    menu:Show()
end

function ns.CloseMinimapMenu()
    if menu then menu:Hide() end
end

---------------------------------------------------------------------------
-- The button
---------------------------------------------------------------------------
local function OnClick(self, which)
    if which == "LeftButton" then
        ns.CloseMinimapMenu()
        if ns.IsRunning() then ns.StopRun() else ns.Start("stock") end
    elseif which == "RightButton" then
        if InCombatLockdown() then ns.Toast("Not in combat.") return end
        if IsShiftKeyDown() then
            ns.CloseMinimapMenu()
            ns.OpenOptions()
        else
            ToggleMenu()
        end
    elseif which == "MiddleButton" then
        ns.ShowHelp()
    end
end

local function MakeButton()
    button = CreateFrame("Button", "AutoConjureMinimapButton", Minimap)
    button:SetSize(31, 31)
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)
    button:RegisterForClicks("LeftButtonUp", "RightButtonUp", "MiddleButtonUp")
    button:RegisterForDrag("LeftButton")
    button:SetHighlightTexture("Interface\\Minimap\\UI-Minimap-ZoomButton-Highlight")
    local icon = button:CreateTexture(nil, "BACKGROUND")
    icon:SetSize(20, 20)
    icon:SetPoint("TOPLEFT", 7, -5)
    local tex = C_Spell and C_Spell.GetSpellTexture and C_Spell.GetSpellTexture(10138)
    icon:SetTexture(tex or "Interface\\Icons\\INV_Drink_18")
    local border = button:CreateTexture(nil, "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT")
    border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    button:SetScript("OnClick", OnClick)
    button:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function()
            local mx, my = Minimap:GetCenter()
            local cx, cy = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            DB().minimapAngle = math.deg(math.atan2(cy / scale - my, cx / scale - mx))
            SetPosition()
        end)
    end)
    button:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
    button:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:AddLine("AutoConjure " .. (ns.VERSION or ""), 1, 1, 1)
        GameTooltip:AddLine(ns.IsRunning() and "Left-click: stop and give the mouse wheel back"
            or "Left-click: conjure (then scroll the mouse wheel)", nil, nil, nil, true)
        GameTooltip:AddLine("Right-click: quick switches", nil, nil, nil, true)
        GameTooltip:AddLine("Shift+right-click: all options", nil, nil, nil, true)
        GameTooltip:AddLine("Middle-click: list commands in chat", nil, nil, nil, true)
        GameTooltip:AddLine("Drag: move this button", 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

function ns.UpdateMinimapButton()
    if not Minimap then return end
    if DB().minimap then
        if not button then MakeButton() end
        SetPosition()
        button:Show()
    elseif button then
        button:Hide()
        ns.CloseMinimapMenu()
    end
end
