-- AutoConjure setup wizard (/conjure setup) and tabbed options window (/conjure options).
-- Both are built from the same sections, so a setting looks the same in each.
-- Setup: 1 welcome, 2 supplies, 3 buffs, 4 mana, 5 in a group, 6 extras, 7 summary.

local ADDON, ns = ...

local W                -- the setup window
local O                -- the options window
local pages = {}       -- setup pages
local tabs = {}        -- options tabs
local current = 1
local LAST = 7

local function DB() return ns.GetDB() end

local NUM_STEP = 2      -- arrow step for water and food (Shift = 10)

---------------------------------------------------------------------------
-- Small widget helpers (plain frames and Blizzard textures only)
---------------------------------------------------------------------------
local function Text(parent, font, x, y, text, width)
    local fs = parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlight")
    fs:SetPoint("TOPLEFT", x, y)
    fs:SetJustifyH("LEFT")
    if width then fs:SetWidth(width) end
    fs:SetText(text or "")
    return fs
end

local function Tooltip(widget, title, body)
    widget:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:AddLine(title, 1, 1, 1)
        if body then GameTooltip:AddLine(body, nil, nil, nil, true) end
        GameTooltip:Show()
    end)
    widget:SetScript("OnLeave", function() GameTooltip:Hide() end)
end

local function Button(parent, text, width, onClick)
    local b = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    b:SetSize(width or 120, 24)
    b:SetText(text)
    b:SetScript("OnClick", onClick)
    return b
end

-- A checkbox. get() returns the current value; set(v) saves it. enabled() optional.
local function Check(page, x, y, label, get, set, tip, enabled)
    local cb = CreateFrame("CheckButton", nil, page)
    cb:SetSize(24, 24)
    cb:SetPoint("TOPLEFT", x, y)
    cb:SetNormalTexture("Interface\\Buttons\\UI-CheckBox-Up")
    cb:SetPushedTexture("Interface\\Buttons\\UI-CheckBox-Down")
    cb:SetHighlightTexture("Interface\\Buttons\\UI-CheckBox-Highlight", "ADD")
    cb:SetCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check")
    cb:SetDisabledCheckedTexture("Interface\\Buttons\\UI-CheckBox-Check-Disabled")
    local fs = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    fs:SetPoint("LEFT", cb, "RIGHT", 4, 0)
    fs:SetText(label)
    cb:SetScript("OnClick", function(self)
        set(self:GetChecked() and true or false)
        page.Refresh()
    end)
    if tip then Tooltip(cb, label, tip) end
    page.refreshers[#page.refreshers + 1] = function()
        cb:SetChecked(get() and true or false)
        local on = not enabled or enabled()
        if on then cb:Enable(); fs:SetFontObject("GameFontHighlight") else cb:Disable(); fs:SetFontObject("GameFontDisable") end
    end
    return cb
end

-- A group of round choices. options = { { value, label, tip, enabled() }, ... }
local function Radio(page, x, y, options, get, set)
    for i, o in ipairs(options) do
        local cb = CreateFrame("CheckButton", nil, page)
        cb:SetSize(20, 20)
        cb:SetPoint("TOPLEFT", x, y - (i - 1) * 24)
        cb:SetNormalTexture("Interface\\Buttons\\UI-RadioButton")
        cb:GetNormalTexture():SetTexCoord(0, 0.25, 0, 1)
        cb:SetCheckedTexture("Interface\\Buttons\\UI-RadioButton")
        cb:GetCheckedTexture():SetTexCoord(0.25, 0.5, 0, 1)
        cb:SetHighlightTexture("Interface\\Buttons\\UI-RadioButton", "ADD")
        cb:GetHighlightTexture():SetTexCoord(0.5, 0.75, 0, 1)
        local fs = page:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        fs:SetPoint("LEFT", cb, "RIGHT", 4, 0)
        fs:SetText(o[2])
        cb:SetScript("OnClick", function()
            set(o[1])
            page.Refresh()
        end)
        if o[3] then Tooltip(cb, o[2], o[3]) end
        page.refreshers[#page.refreshers + 1] = function()
            cb:SetChecked(get() == o[1])
            local on = not o[4] or o[4]()
            if on then cb:Enable(); fs:SetFontObject("GameFontHighlight") else cb:Disable(); fs:SetFontObject("GameFontDisable") end
        end
    end
end

-- A number with - and + arrows (Shift-click for steps of 10). Click the number to type one.
-- The typing box only takes the keyboard while you click into it, and lets go on Enter,
-- Escape, clicking elsewhere, closing the window or entering combat.
local editBoxes = {}
local function Stepper(page, x, y, label, get, set, min, max, tip, step)
    step = step or NUM_STEP
    Text(page, "GameFontHighlight", x, y - 4, label)
    local minus = Button(page, "-", 28)
    minus:SetPoint("TOPLEFT", x + 170, y)
    local box = CreateFrame("EditBox", nil, page)
    box:SetSize(46, 24)
    box:SetPoint("LEFT", minus, "RIGHT", 6, 0)
    box:SetAutoFocus(false)
    box:SetNumeric(true)
    box:SetMaxLetters(3)
    box:SetFontObject("GameFontNormalLarge")
    box:SetJustifyH("CENTER")
    local bg = box:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.5)
    local function apply(v)
        v = tonumber(v)
        if v then set(math.max(min, math.min(max, math.floor(v)))) end
    end
    box:SetScript("OnEnterPressed", function(self) self:ClearFocus() end)
    box:SetScript("OnEscapePressed", function(self) self.cancel = true; self:ClearFocus() end)
    box:SetScript("OnEditFocusLost", function(self)
        if not self.cancel then apply(self:GetText()) end
        self.cancel = nil
        page.Refresh()
    end)
    box:SetScript("OnHide", function(self) self:ClearFocus() end)
    Tooltip(box, label, ("Click to type an exact number (%d to %d), then press Enter."):format(min, max))
    editBoxes[#editBoxes + 1] = box
    local plus = Button(page, "+", 28)
    plus:SetPoint("LEFT", box, "RIGHT", 6, 0)
    local function change(dir)
        local n = IsShiftKeyDown() and 10 or step
        apply(get() + dir * n)
        page.Refresh()
    end
    minus:SetScript("OnClick", function() change(-1) end)
    plus:SetScript("OnClick", function() change(1) end)
    if tip then Tooltip(plus, label, tip); Tooltip(minus, label, tip) end
    page.refreshers[#page.refreshers + 1] = function()
        if not (box.HasFocus and box:HasFocus()) then box:SetText(tostring(get())) end
    end
end

function ns.ClearEditFocus()
    for _, b in ipairs(editBoxes) do b:ClearFocus() end
end

local function NewPage(parent, list, title, intro, left, top)
    local page = CreateFrame("Frame", nil, parent)
    page:SetPoint("TOPLEFT", left or 16, top or -30)
    page:SetPoint("BOTTOMRIGHT", -16, 44)
    page.refreshers = {}
    page.Refresh = function()
        for _, r in ipairs(page.refreshers) do r() end
    end
    Text(page, "GameFontNormalLarge", 0, 0, title)
    if intro then Text(page, "GameFontHighlightSmall", 0, -24, intro, 500) end
    page:Hide()
    list[#list + 1] = page
    return page
end

---------------------------------------------------------------------------
-- Settings text for the "recommended" tooltip and the summary page
---------------------------------------------------------------------------
local function DefaultsText()
    local d = ns.DEFAULTS
    return table.concat({
        ("Water: %d (your best rank)"):format(d.water),
        ("Food: %d (your best rank)"):format(d.food),
        "Mana gems: all you know",
        "Buffs: Arcane Intellect and Mage Armor (best rank)",
        ("Recast buffs with under %d minutes left"):format(d.buffMinutes),
        "Evocation: on everywhere, when you run out of mana",
        "Drink at the end: on",
        "Exact amounts (delete extras): off",
        "In a group: Arcane Brilliance once learned",
        "Reminders: at login and entering a dungeon or raid",
        "Minimap button: on",
        "Key: mouse wheel down",
    }, "\n")
end

local KEEP = { learned = true, minimapAngle = true, wizScale = true, optScale = true }
local function ApplyDefaults()
    local db = DB()
    for k, v in pairs(ns.DEFAULTS) do
        if not KEEP[k] then db[k] = type(v) == "table" and {} or v end
    end
    if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
end

local GROUP_DEFAULTS = { groupBuff = true, groupAlways = false }

local function Known(name) return ns.known[name] ~= nil end

---------------------------------------------------------------------------
-- Sections (used by both the setup pages and the options tabs)
---------------------------------------------------------------------------
local Section = {}

function Section.supplies(p)
    Text(p, "GameFontHighlightSmall", 0, -24, "How much to keep in your bags, always your best rank. Click a number to type it, or use the arrows (Shift-click: 10 at a time).", 500)
    Stepper(p, 0, -64, "Water to keep", function() return DB().water end, function(v) DB().water = v end, 0, 200,
        "0 = never conjure water.")
    Stepper(p, 0, -96, "Food to keep", function() return DB().food end, function(v) DB().food = v end, 0, 200,
        "0 = never conjure food.")
    Check(p, 0, -134, "Conjure mana gems", function() return DB().gems end, function(v) DB().gems = v end,
        "Untick to never make gems. You can carry one of each.")
    for i, g in ipairs(ns.GEMS) do
        Check(p, 24, -134 - i * 26, g.item,
            function() return DB().gemSet[g.item] ~= false end,
            function(v) DB().gemSet[g.item] = v end,
            Known(g.spell) and nil or "You haven't learned this one yet.",
            function() return DB().gems and Known(g.spell) end)
    end
end

function Section.buffs(p)
    Text(p, "GameFontHighlightSmall", 0, -24, "Cast after conjuring. Turn this off if another addon handles your buffs.", 500)
    Check(p, 0, -48, "Keep my buffs up", function() return DB().buffs end, function(v) DB().buffs = v end)
    Check(p, 24, -74, "Arcane Intellect (best rank)", function() return DB().int end, function(v) DB().int = v end, nil,
        function() return DB().buffs and Known("Arcane Intellect") end)
    Text(p, "GameFontNormal", 24, -104, "Armor")
    Radio(p, 24, -122, {
        { "mage", "Mage Armor", "Mana regeneration while casting.", function() return DB().buffs and Known("Mage Armor") end },
        { "ice", "Ice Armor (Frost Armor until you learn it)", "Armor and slows attackers.", function() return DB().buffs and (Known("Ice Armor") or Known("Frost Armor")) end },
        { "frost", "Frost Armor", nil, function() return DB().buffs and Known("Frost Armor") end },
        { "off", "No armor", nil, function() return DB().buffs end },
    }, function() return DB().armor end, function(v) DB().armor = v end)
    Text(p, "GameFontNormal", 0, -226, "When to recast")
    Check(p, 0, -244, "Every time I conjure, however long is left", function() return DB().buffAlways end,
        function(v) DB().buffAlways = v end,
        "Each buff is recast once per /conjure, so it's at full length before a fight.",
        function() return DB().buffs end)
    Stepper(p, 0, -274, "Otherwise, with under (minutes)", function() return DB().buffMinutes end,
        function(v) DB().buffMinutes = v end, 0, 30, "Recast a buff when it has less than this many minutes left. 0 = only when it's gone.", 1)
end

function Section.mana(p)
    Text(p, "GameFontHighlightSmall", 0, -24, "What to do when you run out of mana while conjuring, and at the end.", 500)
    Text(p, "GameFontNormal", 0, -64, "Use Evocation when out of mana")
    Radio(p, 0, -84, {
        { "on", "Always (recommended)" },
        { "auto", "Not in dungeons and raids", "Saves Evocation for fights in dungeons, raids and PvP." },
        { "off", "Never (drink instead)" },
    }, function() return DB().evo end, function(v) DB().evo = v end)
    Check(p, 0, -164, "Drink at the end to top up mana", function() return DB().drink end, function(v) DB().drink = v end,
        "The last scroll drinks your best conjured water. For 3 seconds you can scroll up for Evocation instead.")
    Check(p, 0, -192, "Exact amounts (delete extras)", function() return DB().exact end, function(v) DB().exact = v end,
        "Food comes in batches, so you can end up a little over your target. This deletes the extras before the final drink, one stack per scroll.")
end

local function GroupChecks(p, y)
    Check(p, 0, y, "Cast Arcane Brilliance instead of Arcane Intellect",
        function() return DB().groupBuff end, function(v) DB().groupBuff = v end,
        "Buffs your whole party at once. Forever teaches it at level 56 from the Tome of Arcane Brilliance; until you learn it, Arcane Intellect is used." ..
        (Known("Arcane Brilliance") and "" or "\n\nYou haven't learned it yet."),
        function() return DB().buffs and DB().int end)
    Check(p, 0, y - 28, "Recast my buffs every time I conjure",
        function() return DB().groupAlways end, function(v) DB().groupAlways = v end,
        "In a group only: buffs are always fresh before a pull, however long was left.",
        function() return DB().buffs end)
end

function Section.group(p, wizard)
    Text(p, "GameFontHighlightSmall", 0, -24, "These only apply while you're in a party or raid.", 500)
    if not wizard then
        GroupChecks(p, -56)
        return
    end
    local opts = CreateFrame("Frame", nil, p)
    opts:SetAllPoints()
    opts.refreshers, opts.Refresh = p.refreshers, p.Refresh
    local def = Button(p, "Use group defaults", 200, function()
        for k, v in pairs(GROUP_DEFAULTS) do DB()[k] = v end
        current = current + 1
        ns.ShowWizardPage()
    end)
    def:SetPoint("TOPLEFT", 0, -56)
    Tooltip(def, "Group defaults", "Arcane Brilliance once you've learned it (level 56, from a tome)\nBuffs recast like when you're solo")
    local custom = Button(p, "Customise", 200, function() opts:Show() end)
    custom:SetPoint("TOPLEFT", 0, -88)
    GroupChecks(opts, -132)
    p:SetScript("OnShow", function() opts:Hide() end)
end

function Section.extras(p)
    Check(p, 0, -32, "At login, ask me to conjure if I have no conjured food or water",
        function() return DB().loginAlert end, function(v) DB().loginAlert = v end)
    Check(p, 0, -60, "When I enter a dungeon or raid, ask whether to use Evocation there",
        function() return DB().instanceAlert end, function(v) DB().instanceAlert = v end,
        "A small pop-up tells you if AutoConjure will cast Evocation in there, with buttons to keep it on or switch it off for dungeons and raids. It closes by itself if a fight starts.")
    Check(p, 0, -88, "Show the minimap button",
        function() return DB().minimap end,
        function(v) DB().minimap = v; if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end end,
        "Left-click: conjure. Right-click: quick switches. Shift+right-click: options. Middle-click: list commands in chat. Drag it to move it around the minimap.")
    Text(p, "GameFontNormal", 0, -126, "Scroll direction that conjures")
    Radio(p, 0, -146, {
        { "MOUSEWHEELDOWN", "Mouse wheel down" },
        { "MOUSEWHEELUP", "Mouse wheel up" },
    }, function() return DB().key end, function(v) DB().key = v end)
end

local function SummaryText()
    local d = DB()
    local gems = {}
    if d.gems then
        for _, g in ipairs(ns.GEMS) do
            if Known(g.spell) and d.gemSet[g.item] ~= false then gems[#gems + 1] = g.item end
        end
    end
    local armor = ({ mage = "Mage Armor", ice = "Ice Armor", frost = "Frost Armor", off = "none" })[d.armor]
    return table.concat({
        ("Water %d, food %d"):format(d.water, d.food),
        "Mana gems: " .. (#gems > 0 and table.concat(gems, ", ") or "none"),
        "Buffs: " .. (d.buffs and ((d.int and "Arcane Intellect, " or "") .. armor) or "off"),
        "Recast buffs: " .. (d.buffAlways and "every time" or ("under " .. d.buffMinutes .. " minutes left")),
        "Evocation: " .. ({ auto = "not in dungeons and raids", on = "always", off = "never" })[d.evo],
        "Drink at the end: " .. (d.drink and "on" or "off") .. ";  exact amounts: " .. (d.exact and "on" or "off"),
        "In a group: Arcane Brilliance " .. (d.groupBuff and "on" or "off") .. ", recast every time " .. (d.groupAlways and "on" or "off"),
        "Reminders: login " .. (d.loginAlert and "on" or "off") .. ", dungeon " .. (d.instanceAlert and "on" or "off") ..
            ";  minimap button " .. (d.minimap and "on" or "off"),
        "",
        "To conjure: type /conjure (or click the minimap button), then scroll the mouse wheel " .. (d.key == "MOUSEWHEELUP" and "up" or "down") .. ".",
        "Change these any time with /conjure options.",
    }, "\n")
end

---------------------------------------------------------------------------
-- Setup pages
---------------------------------------------------------------------------
local function BuildPages()
    -- 1: welcome
    local p = NewPage(W, pages, "Welcome to AutoConjure",
        "AutoConjure conjures your food, water and mana gems, keeps your buffs up and tops up your mana. You just scroll the mouse wheel down.\n\nPick the recommended settings, or customise each option. You can come back here any time with /conjure setup.")
    local rec = Button(p, "Use recommended settings", 220, function()
        ApplyDefaults()
        current = LAST
        ns.ShowWizardPage()
    end)
    rec:SetPoint("TOPLEFT", 100, -130)
    Tooltip(rec, "Recommended settings", DefaultsText())
    local custom = Button(p, "Customise", 220, function()
        current = 2
        ns.ShowWizardPage()
    end)
    custom:SetPoint("TOPLEFT", 100, -166)
    Tooltip(custom, "Customise", "Walk through each option: supplies, buffs, mana, groups and extras.")
    Text(p, "GameFontDisableSmall", 0, -210, "Hover over a button to see what it does.", 420)

    Section.supplies(NewPage(W, pages, "Supplies"))
    Section.buffs(NewPage(W, pages, "Buffs"))
    Section.mana(NewPage(W, pages, "Mana"))
    Section.group(NewPage(W, pages, "In a group"), true)
    Section.extras(NewPage(W, pages, "Extras"))

    -- 7: summary
    p = NewPage(W, pages, "All set", nil)
    local summary = Text(p, "GameFontHighlight", 0, -32, "", 420)
    p.refreshers[#p.refreshers + 1] = function() summary:SetText(SummaryText()) end
    local go = Button(p, "Finish and conjure now", 200, function()
        DB().setupDone = true
        W.finishing = true
        W:Hide()
        W.finishing = nil
        ns.Start("stock")
    end)
    go:SetPoint("BOTTOMLEFT", 0, 0)
end

---------------------------------------------------------------------------
-- Shared window parts
---------------------------------------------------------------------------
local function ScaleGrip(frame, baseWidth, key)
    local grip = CreateFrame("Button", nil, frame)
    grip:SetSize(16, 16)
    grip:SetPoint("BOTTOMRIGHT", -3, 3)
    grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
    grip:SetHighlightTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Highlight")
    grip:SetPushedTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Down")
    grip:SetScript("OnMouseDown", function()
        local startX = GetCursorPosition()
        local startScale = frame:GetScale()
        grip:SetScript("OnUpdate", function()
            local x = GetCursorPosition()
            local s = startScale + (x - startX) / (baseWidth * UIParent:GetEffectiveScale())
            s = math.max(0.6, math.min(1.8, s))
            frame:SetScale(s)
            DB()[key] = s
        end)
    end)
    grip:SetScript("OnMouseUp", function() grip:SetScript("OnUpdate", nil) end)
    Tooltip(grip, "Drag to resize")
end

-- Not added to UISpecialFrames: that taints the Escape menu (1.15.0 bug). Close with the X.
local function BaseWindow(name, width, height, title, scaleKey)
    local f = CreateFrame("Frame", name, UIParent, "BasicFrameTemplateWithInset")
    f:SetSize(width, height)
    f:SetPoint("CENTER")
    f:SetFrameStrata("DIALOG")
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetScale(DB()[scaleKey] or 1)
    ScaleGrip(f, width, scaleKey)
    f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    f.title:SetPoint("TOP", 0, -6)
    f.title:SetText(title)
    return f
end

---------------------------------------------------------------------------
-- Setup window
---------------------------------------------------------------------------
local function SetupClosedEarly(reason)
    local msg
    if reason == "combat" then
        msg = "Setup closed because a fight started."
    else
        msg = "Setup closed before you finished it."
    end
    msg = msg .. " Changes you made are saved. Type /conjure setup to finish it when you're ready."
    ns.Toast(msg)
    ns.Print(msg)
end

local function MakeWindow()
    W = BaseWindow("AutoConjureWizard", 520, 440, "AutoConjure " .. (ns.VERSION or "") .. " setup", "wizScale")
    W.step = W:CreateFontString(nil, "OVERLAY", "GameFontDisableSmall")
    W.step:SetPoint("BOTTOM", 0, 18)

    W.back = Button(W, "Back", 90, function()
        current = math.max(2, current - 1)
        ns.ShowWizardPage()
    end)
    W.back:SetPoint("BOTTOMLEFT", 14, 12)
    W.next = Button(W, "Next", 90, function()
        if current == LAST then
            DB().setupDone = true
            W.finishing = true
            W:Hide()
            W.finishing = nil
            ns.Toast("AutoConjure is set up. Type /conjure, then scroll the mouse wheel.")
            return
        end
        current = current + 1
        ns.ShowWizardPage()
    end)
    W.next:SetPoint("BOTTOMRIGHT", -24, 12)

    -- Closing with the X never counts as done: only Finish or "Finish and conjure now" do.
    W:SetScript("OnHide", function()
        ns.ClearEditFocus()
        if not W.finishing then SetupClosedEarly(W.combatClose and "combat" or "closed") end
    end)
    BuildPages()
end

function ns.ShowWizardPage()
    for i, page in ipairs(pages) do
        if i == current then page:Show(); page.Refresh() else page:Hide() end
    end
    W.back:SetShown(current > 2)
    W.next:SetShown(current > 1)
    W.next:SetText(current == LAST and "Finish" or "Next")
    W.step:SetText(current > 1 and current < LAST and ("Step %d of %d"):format(current - 1, LAST - 2) or "")
end

function ns.CloseWizard()
    if W and W:IsShown() then
        W.combatClose = true
        W:Hide()
        W.combatClose = nil
    end
end

function ns.OpenWizard(page)
    if InCombatLockdown() then
        ns.Print("Not in combat.")
        return
    end
    ns.ScanSpellbook()
    if O and O:IsShown() then O:Hide() end
    if not W then MakeWindow() end
    current = page or 1
    W:Show()
    ns.ShowWizardPage()
end

---------------------------------------------------------------------------
-- Options window: main sections down the left side, their parts as tabs along the top.
-- Food for friends gets its own side tab when that feature is built.
---------------------------------------------------------------------------
local TREE = {
    { "Myself", "Your own supplies, buffs and mana.", {
        { "Supplies", Section.supplies },
        { "Buffs", Section.buffs },
        { "Mana", Section.mana },
        { "Extras", Section.extras },
    } },
    { "Group", "Only used while you're in a party or raid.", {
        { "Buffs", Section.group },
    } },
}
local SIDE_W = 140
local sideButtons, topButtons = {}, {}
local currentSide, currentTop = 1, 1

local function ShowTab(side, top)
    currentSide, currentTop = side or currentSide, top or 1
    local branch = TREE[currentSide]
    for i, b in ipairs(sideButtons) do
        if i == currentSide then b:LockHighlight() else b:UnlockHighlight() end
    end
    O.sideInfo:SetText(branch[2])
    for i, b in ipairs(topButtons) do
        local leaf = branch[3][i]
        if leaf then
            b:SetText(leaf[1])
            b:Show()
            if i == currentTop then b:LockHighlight() else b:UnlockHighlight() end
        else
            b:Hide()
        end
    end
    for _, page in ipairs(tabs) do
        if page.side == currentSide and page.top == currentTop then page:Show(); page.Refresh() else page:Hide() end
    end
end

local function MakeOptions()
    -- Roughly a page of paper: most of the screen's height, about 3/4 as wide.
    local h = math.floor(math.min(900, math.max(560, (UIParent:GetHeight() or 768) * 0.85)))
    local w = math.floor(math.max(720, h * 0.8))
    O = BaseWindow("AutoConjureOptions", w, h, "AutoConjure " .. (ns.VERSION or "") .. " options", "optScale")

    -- Side tabs
    local side = CreateFrame("Frame", nil, O)
    side:SetPoint("TOPLEFT", 10, -28)
    side:SetPoint("BOTTOMLEFT", 10, 44)
    side:SetWidth(SIDE_W)
    local sideBg = side:CreateTexture(nil, "BACKGROUND")
    sideBg:SetAllPoints()
    sideBg:SetColorTexture(0, 0, 0, 0.25)
    for i, branch in ipairs(TREE) do
        local b = Button(side, branch[1], SIDE_W - 12, function() ShowTab(i, 1) end)
        b:SetHeight(30)
        b:SetPoint("TOP", 0, -8 - (i - 1) * 36)
        sideButtons[i] = b
    end
    local soon = Text(side, "GameFontDisableSmall", 8, -16 - #TREE * 36, "Food for friends:\ncoming in a later version", SIDE_W - 16)
    soon:SetJustifyH("CENTER")

    -- Top tabs (relabelled for each side tab)
    local most = 0
    for _, branch in ipairs(TREE) do most = math.max(most, #branch[3]) end
    for i = 1, most do
        local b = Button(O, "", 120, function() ShowTab(currentSide, i) end)
        b:SetPoint("TOPLEFT", SIDE_W + 24 + (i - 1) * 126, -30)
        topButtons[i] = b
    end
    O.sideInfo = Text(O, "GameFontHighlightSmall", SIDE_W + 26, -60, "", w - SIDE_W - 60)

    -- Pages
    for si, branch in ipairs(TREE) do
        for ti, leaf in ipairs(branch[3]) do
            local page = NewPage(O, tabs, leaf[1], nil, SIDE_W + 26, -84)
            page.side, page.top = si, ti
            leaf[2](page)
        end
    end

    local setup = Button(O, "Run setup again", 150, function() ns.OpenWizard(1) end)
    setup:SetPoint("BOTTOMLEFT", 14, 12)
    local rec = Button(O, "Recommended settings", 170, function()
        ApplyDefaults()
        ShowTab(currentSide, currentTop)
        ns.Print("Recommended settings applied.")
    end)
    rec:SetPoint("BOTTOMRIGHT", -24, 12)
    Tooltip(rec, "Recommended settings", DefaultsText())
    O:SetScript("OnHide", function() ns.ClearEditFocus() end)
end

function ns.OpenOptions(side, top)
    if InCombatLockdown() then
        ns.Print("Not in combat.")
        return
    end
    ns.ScanSpellbook()
    if W and W:IsShown() then W.finishing = true; W:Hide(); W.finishing = nil end
    if not O then MakeOptions() end
    O:Show()
    ShowTab(side or currentSide, top or currentTop)
end

function ns.CloseOptions()
    if O and O:IsShown() then O:Hide() end
end
