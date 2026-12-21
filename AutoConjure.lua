-- AutoConjure 1.16.3 for WoW Forever (interface 16001)
-- Type /conjure out of combat, then scroll the mouse wheel down. Each scroll casts
-- the next thing you need: water, then food, then every mana gem you know,
-- then Arcane Intellect and your armor if they're missing or not your best rank.
-- Blizzard only lets a spell be cast from a key or mouse press, so the addon
-- cannot cast on its own: it points your mouse wheel at the right spell instead.

local ADDON, ns = ...
ns = ns or {}
local PREFIX = "|cff69ccf0AutoConjure:|r "

local DEFAULTS = {
    water = 30,          -- how many of your best water to keep
    food = 30,           -- how many of your best food to keep
    gems = true,         -- conjure every mana gem you know
    evo = "on",          -- "on", "off" or "auto" (auto = on in the open world, off in dungeons, raids, battlegrounds, arenas)
    instanceAlert = true, -- pop-up on entering a dungeon or raid: is Evocation on here?
    key = "MOUSEWHEELDOWN",
    drink = true,        -- drink your best water as the last step
    exact = false,       -- remove water/food above the target before the final drink
    loginAlert = true,   -- at login, offer to conjure if you have no conjured food or water
    gemSet = {},         -- per gem: false = don't make it (missing = make it)
    buffs = true,        -- master switch for the buff check (turn off if another addon handles buffs)
    int = true,          -- keep your best rank of Arcane Intellect up
    buffMinutes = 3,     -- recast a buff with less than this many minutes left
    buffAlways = false,  -- recast every buff once per run, however long is left
    groupBuff = true,    -- in a group, cast Arcane Brilliance instead of Arcane Intellect (once learned)
    groupAlways = false, -- in a group, recast every buff once per run (fresh for the pull)
    minimap = true,      -- show the minimap button
    minimapAngle = 200,  -- where the minimap button sits around the minimap (degrees)
    armor = "mage",      -- "mage", "ice", "frost" or "off" (always your best rank)
    learned = {},        -- spellID -> itemID, filled in as you conjure
}

-- Item names by spell rank. These are the names used by every 1.12-based game,
-- including Forever. If a name were ever different, the addon also learns the
-- real item from your bags after the first cast of each spell.
local WATER_ITEMS = {
    "Conjured Water", "Conjured Fresh Water", "Conjured Purified Water",
    "Conjured Spring Water", "Conjured Mineral Water", "Conjured Sparkling Water",
    "Conjured Crystal Water",
}
local FOOD_ITEMS = {
    "Conjured Muffin", "Conjured Bread", "Conjured Rye", "Conjured Pumpernickel",
    "Conjured Sourdough", "Conjured Sweet Roll", "Conjured Cinnamon Roll",
}
-- Trainer levels per rank, only used if the spellbook doesn't say which rank you have.
local WATER_LEVELS = { 4, 10, 20, 30, 40, 50, 60 }
local FOOD_LEVELS  = { 6, 12, 22, 32, 42, 52, 60 }

local ALL_WATER, ALL_FOOD = {}, {}
for _, n in ipairs(WATER_ITEMS) do ALL_WATER[n] = true end
for _, n in ipairs(FOOD_ITEMS) do ALL_FOOD[n] = true end
local BUFF_NAMES = { "Arcane Intellect", "Arcane Brilliance", "Mage Armor", "Ice Armor", "Frost Armor" }

local GEMS = { -- lowest to highest
    { spell = "Conjure Mana Agate",   item = "Mana Agate" },
    { spell = "Conjure Mana Jade",    item = "Mana Jade" },
    { spell = "Conjure Mana Citrine", item = "Mana Citrine" },
    { spell = "Conjure Mana Ruby",    item = "Mana Ruby" },
}

local DB
local mode = "stock"       -- "stock" (normal /conjure), "trim" (/conjure bagspace) or "setup" (/conjure test)
local trimFood, trimWater  -- /conjure bagspace numbers (nil = remove all)
local testCondition        -- "A" (empty) or "B" (partly stocked) while a test is set up or running
local testStage            -- nil, "setup", "ready" (waiting for /conjure), "running"
local testStartBags        -- text snapshot of conjured items when the test run started
local known = {}          -- spell name -> { id = spellID, rank = n }
local active = false
local casting, channeling, waitingBag = false, false, false
local currentSpell = false -- what the button casts now (false = nothing)
local lastNotice
local snapshot             -- bag contents when a conjure cast started
local pendingLearn         -- spellID whose result we want to learn
local castingTask          -- the conjure spell being cast right now
local drinking = false     -- the final drink is going
local drinkDone = false    -- the final drink (or Evocation instead) has happened this run
local drinkStart = 0
local pauseUntil = 0       -- mid-run drink: wheel paused until this time
local resumeHint = false   -- after a mid-run drink pause, remind to scroll when mana is full
local evoWindowUntil = 0   -- final drink: Evocation offer runs out at this time
local refreshQueued = false
local gcdUntil = 0         -- after an instant buff, wait out the global cooldown
local altBound = false     -- the other wheel direction is bound to Evocation while drinking
local endAfterCombat = false
local lastProgress = 0     -- GetTime() of the last cast, used to give the wheel back if you walk away
local IDLE_RELEASE = 45    -- seconds without a cast before the wheel is given back
local ticker
local oom = false          -- set when the game says "Not enough mana"
local evoBlocked = false   -- Evocation failed (cooldown we couldn't see): stop offering it this run

local owner = CreateFrame("Frame", "AutoConjureFrame", UIParent)
-- A do-nothing button. While a cast or Evocation is going, the scroll key points here,
-- so extra scrolls can't interrupt anything.
local noop = CreateFrame("Button", "AutoConjureNoop", UIParent)

-- Runs one non-spell step (delete a stack, remove a buff) per scroll. Deleting an
-- item needs a real key or mouse press, which a scroll bound to this button is.
local pendingAction
local lastActionAt = 0
local action = CreateFrame("Button", "AutoConjureAction", UIParent)
action:SetSize(1, 1)
action:SetPoint("TOPLEFT", UIParent, "TOPLEFT", -10, 10)
action:RegisterForClicks("AnyDown", "AnyUp")
action:SetScript("OnClick", function()
    if GetTime() - lastActionAt < 0.25 then return end -- one scroll can arrive as press + release
    lastActionAt = GetTime()
    if pendingAction then pendingAction() end
end)

-- Small on-screen line so you can see what the next scroll does.
local label = UIParent:CreateFontString("AutoConjureLabel", "OVERLAY", "GameFontNormalLarge")
label:SetJustifyH("CENTER")
label:SetPoint("TOP", UIParent, "TOP", 0, -140)
label:Hide()

---------------------------------------------------------------------------
-- Helpers (modern client API first, older names as a fallback)
---------------------------------------------------------------------------
local history = {} -- everything AutoConjure printed this session, for /conjure copy

local function Print(msg)
    DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
    local plain = tostring(msg):gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    history[#history + 1] = date("%H:%M:%S ") .. plain
    if #history > 600 then table.remove(history, 1) end
end

-- A window with all of AutoConjure's output, ready to copy (Ctrl+A, Ctrl+C).
local copyFrame
local function ShowCopyWindow(text, title)
    if not copyFrame then
        local f = CreateFrame("Frame", "AutoConjureCopyFrame", UIParent, "BasicFrameTemplateWithInset")
        f:SetSize(640, 420)
        f:SetPoint("CENTER")
        f:SetFrameStrata("DIALOG")
        f:SetMovable(true)
        f:EnableMouse(true)
        f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving)
        f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f.title = f:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        f.title:SetPoint("TOP", 0, -6)
        local scroll = CreateFrame("ScrollFrame", nil, f, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 12, -32)
        scroll:SetPoint("BOTTOMRIGHT", -32, 12)
        local edit = CreateFrame("EditBox", nil, scroll)
        edit:SetMultiLine(true)
        edit:SetAutoFocus(true)
        edit:SetFontObject(ChatFontNormal)
        edit:SetWidth(580)
        edit:SetScript("OnEscapePressed", function() f:Hide() end)
        scroll:SetScrollChild(edit)
        f.edit = edit
        copyFrame = f
    end
    text = text or table.concat(history, "\n")
    copyFrame.title:SetText((title or "AutoConjure log") .. ": press Ctrl+A then Ctrl+C to copy")
    if DB then DB.lastLog = text end
    copyFrame.edit:SetText(text)
    copyFrame:Show()
    copyFrame.edit:SetFocus()
    copyFrame.edit:HighlightText()
end

-- Short message in the middle of the screen (like "Not enough mana"); it fades by itself.
local function Toast(msg)
    if UIErrorsFrame and UIErrorsFrame.AddMessage then
        UIErrorsFrame:AddMessage(msg, 0.41, 0.8, 0.94)
    else
        DEFAULT_CHAT_FRAME:AddMessage(PREFIX .. msg)
    end
end

local logging = false -- /conjure log on; off again after a reload or logout
local lastLog
local function Log(msg)
    if not logging or msg == lastLog then return end -- skip repeats
    lastLog = msg
    Print("|cff999999[log]|r " .. msg)
end

local function Notice(msg)
    if msg ~= lastNotice then
        lastNotice = msg
        Toast(msg)
        Log(msg)
    end
end

local function GetItemNameByID(itemID)
    if C_Item and C_Item.GetItemNameByID then return C_Item.GetItemNameByID(itemID) end
    if GetItemInfo then return (GetItemInfo(itemID)) end
end

local function ItemCount(itemID)
    local n
    if C_Item and C_Item.GetItemCount then n = C_Item.GetItemCount(itemID) else n = GetItemCount(itemID) end
    if issecretvalue and issecretvalue(n) then n = nil end
    return n or 0
end

local NUM_BAGS = NUM_TOTAL_EQUIPPED_BAG_SLOTS or NUM_BAG_SLOTS or 4

local function NumSlots(bag)
    if C_Container then return C_Container.GetContainerNumSlots(bag) or 0 end
    return GetContainerNumSlots(bag) or 0
end

local function SlotItem(bag, slot)
    if C_Container then
        local info = C_Container.GetContainerItemInfo(bag, slot)
        if info then return info.itemID, info.stackCount end
        return
    end
    local _, count, _, _, _, _, _, _, _, itemID = GetContainerItemInfo(bag, slot)
    return itemID, count
end

local function FreeSlots()
    local free = 0
    for bag = 0, NUM_BAGS do
        local n
        if C_Container then n = C_Container.GetContainerNumFreeSlots(bag)
        else n = GetContainerNumFreeSlots(bag) end
        free = free + (n or 0)
    end
    return free
end

-- itemID -> count for everything in your bags
local function BagSnapshot()
    local counts = {}
    for bag = 0, NUM_BAGS do
        for slot = 1, NumSlots(bag) do
            local itemID, count = SlotItem(bag, slot)
            if issecretvalue and (issecretvalue(itemID) or issecretvalue(count)) then itemID = nil end
            if itemID then counts[itemID] = (counts[itemID] or 0) + (count or 1) end
        end
    end
    return counts
end

local function CountByName(name)
    local total = 0
    for itemID, count in pairs(BagSnapshot()) do
        if GetItemNameByID(itemID) == name then total = total + count end
    end
    return total
end

-- Forever (like Midnight) hides some numbers from addons as "secret values",
-- even out of combat: your mana is one. Comparing a secret value is an error,
-- so every number from the game that might be secret goes through Plain().
local function Plain(v)
    if issecretvalue and issecretvalue(v) then return nil end
    return v
end

-- true = the game says you lack mana, false = it says you have enough, nil = it won't say.
local function GameSaysNoMana(spellID)
    if not (C_Spell and C_Spell.IsSpellUsable) then return nil end
    local ok, _, noMana = pcall(C_Spell.IsSpellUsable, spellID)
    if not ok then return nil end
    noMana = Plain(noMana)
    if noMana == nil then return nil end
    return noMana and true or false
end

local function SpellReady(spellID)
    local ok, start, duration = pcall(function()
        if C_Spell and C_Spell.GetSpellCooldown then
            local cd = C_Spell.GetSpellCooldown(spellID)
            if not cd then return 0, 0 end
            return cd.startTime, cd.duration
        end
        return GetSpellCooldown(spellID)
    end)
    if not ok then return true end
    start, duration = Plain(start), Plain(duration)
    if not start or not duration then return true end -- can't tell: try it, and the game will say if it isn't ready
    if start == 0 or duration <= 1.5 then return true end
    return (start + duration - GetTime()) <= 0
end

local function EvoAllowed()
    if DB.evo == "on" then return true end
    if DB.evo == "off" then return false end
    local inInstance, kind = IsInInstance()
    return not (inInstance and kind ~= "none")
end

---------------------------------------------------------------------------
-- Spellbook: find the highest rank you know of each spell
---------------------------------------------------------------------------
local WANTED = { ["Conjure Water"] = true, ["Conjure Food"] = true, ["Evocation"] = true,
    ["Arcane Intellect"] = true, ["Arcane Brilliance"] = true,
    ["Mage Armor"] = true, ["Ice Armor"] = true, ["Frost Armor"] = true }
local recastDone = {} -- buffs already recast this run (for "recast every time")
for _, g in ipairs(GEMS) do WANTED[g.spell] = true end

local function Consider(name, spellID, subName)
    if not (name and spellID and WANTED[name]) then return end
    if (not subName or subName == "") and C_Spell and C_Spell.GetSpellSubtext then
        subName = C_Spell.GetSpellSubtext(spellID)
    elseif (not subName or subName == "") and GetSpellSubtext then
        subName = GetSpellSubtext(spellID)
    end
    local rank = subName and tonumber(subName:match("(%d+)")) or 0
    local cur = known[name]
    if not cur or rank > cur.rank or (rank == cur.rank and spellID > cur.id) then
        known[name] = { id = spellID, rank = rank }
    end
end

local function ScanSpellbook()
    wipe(known)
    if C_SpellBook and C_SpellBook.GetNumSpellBookSkillLines then
        local bank = Enum.SpellBookSpellBank.Player
        for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
            local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
            if info then
                for i = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                    local item = C_SpellBook.GetSpellBookItemInfo(i, bank)
                    if item and item.spellID and not item.isPassive then
                        Consider(item.name, item.spellID, item.subName)
                    end
                end
            end
        end
    elseif GetNumSpellTabs then
        for tab = 1, GetNumSpellTabs() do
            local _, _, offset, num = GetSpellTabInfo(tab)
            for i = offset + 1, offset + num do
                local name, subName = GetSpellBookItemName(i, BOOKTYPE_SPELL)
                local _, spellID = GetSpellBookItemInfo(i, BOOKTYPE_SPELL)
                Consider(name, spellID, subName)
            end
        end
    end
    -- If the spellbook gave no rank, work it out from your level.
    local level = UnitLevel("player")
    for name, levels in pairs({ ["Conjure Water"] = WATER_LEVELS, ["Conjure Food"] = FOOD_LEVELS }) do
        local k = known[name]
        if k and k.rank == 0 then
            for r, lvl in ipairs(levels) do if level >= lvl then k.rank = r end end
        end
    end
end

---------------------------------------------------------------------------
-- What still needs conjuring
---------------------------------------------------------------------------
-- 1 if you have this exact spell (this rank) on you with more than 3 minutes left, else 0.
local function HasBuff(spellID)
    local aura
    if C_UnitAuras and C_UnitAuras.GetPlayerAuraBySpellID then
        local ok, a = pcall(C_UnitAuras.GetPlayerAuraBySpellID, spellID)
        if ok then aura = a end
    end
    if not aura then return 0 end
    local always = DB.buffAlways or (DB.groupAlways and IsInGroup and IsInGroup())
    if always and not recastDone[spellID] then return 0 end
    local ok, left = pcall(function()
        local exp = Plain(aura.expirationTime)
        if not exp or exp == 0 then return nil end
        return exp - GetTime()
    end)
    if ok and left and left < (tonumber(DB.buffMinutes) or 3) * 60 then return 0 end
    return 1
end

local function ArmorSpell()
    if DB.armor == "off" then return nil end
    if DB.armor == "frost" then return known["Frost Armor"] and "Frost Armor" end
    if DB.armor == "ice" then
        return known["Ice Armor"] and "Ice Armor" or known["Frost Armor"] and "Frost Armor"
    end
    -- Mage Armor, or Frost Armor until you learn it at 34
    return known["Mage Armor"] and "Mage Armor" or known["Frost Armor"] and "Frost Armor"
end

-- Counts every stack in your bags that is the same item, by name or by the item
-- the addon saw this spell make. Takes the highest of the counts, so an item that
-- exists under two item IDs, or under a name the addon didn't expect, still counts.
local function AuraByName(name)
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return nil end
    local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
    return ok and aura or nil
end

local function CountNames(names)
    local total = 0
    for id, count in pairs(BagSnapshot()) do
        local n = GetItemNameByID(id)
        if n and names[n] then total = total + count end
    end
    return total
end

local function TaskCount(task)
    if task.delete then return CountNames(task.names) end
    if task.cancel then return AuraByName(task.label) and 1 or 0 end
    if task.buff then return HasBuff(task.spellID) end
    local best = 0
    local itemID = DB.learned[task.spellID]
    if itemID and task.item and GetItemNameByID(itemID) ~= task.item then itemID = nil end
    if itemID then best = math.max(best, ItemCount(itemID)) end
    -- What this spell really makes (seen in your bags) beats the name table.
    local names = {}
    local learnedName = itemID and GetItemNameByID(itemID)
    if learnedName then names[learnedName] = true
    elseif task.item then names[task.item] = true end
    local byName = 0
    for id, count in pairs(BagSnapshot()) do
        local n = GetItemNameByID(id)
        if n and names[n] then byName = byName + count end
    end
    return math.max(best, byName)
end

local function DeleteTask(label, names, target)
    return { label = label, verb = "remove", delete = true, names = names, target = target }
end

local function Only(name) return name and { [name] = true } or {} end
local function Except(all, name)
    local t = {}
    for n in pairs(all) do if n ~= name then t[n] = true end end
    return t
end

local function BuildStockTasks()
    local tasks = {}
    local w, f = known["Conjure Water"], known["Conjure Food"]
    if w and DB.water > 0 then
        tasks[#tasks + 1] = { label = "water", verb = "conjure", spellID = w.id, item = WATER_ITEMS[w.rank], target = DB.water }
    end
    if f and DB.food > 0 then
        tasks[#tasks + 1] = { label = "food", verb = "conjure", spellID = f.id, item = FOOD_ITEMS[f.rank], target = DB.food }
    end
    if DB.gems then
        for _, g in ipairs(GEMS) do
            local k = known[g.spell]
            if k and DB.gemSet[g.item] ~= false then
                tasks[#tasks + 1] = { label = g.item, verb = "conjure", spellID = k.id, item = g.item, target = 1 }
            end
        end
    end
    for _, t in ipairs(tasks) do t.conjure = true end
    if not DB.buffs then return tasks end
    if DB.int then
        local int = "Arcane Intellect"
        if DB.groupBuff and IsInGroup and IsInGroup() and known["Arcane Brilliance"] then int = "Arcane Brilliance" end
        if known[int] then
            tasks[#tasks + 1] = { label = int, verb = "cast", spellID = known[int].id, target = 1, buff = true, group = int == "Arcane Brilliance" }
        end
    end
    local armor = ArmorSpell()
    if armor then
        tasks[#tasks + 1] = { label = armor, verb = "cast", spellID = known[armor].id, target = 1, buff = true }
    end
    return tasks
end

-- Exact mode: after stocking, remove anything above the target.
local function BuildExactTasks(tasks)
    local w, f = known["Conjure Water"], known["Conjure Food"]
    if w and DB.water > 0 and WATER_ITEMS[w.rank] then
        tasks[#tasks + 1] = DeleteTask("extra water", Only(WATER_ITEMS[w.rank]), DB.water)
    end
    if f and DB.food > 0 and FOOD_ITEMS[f.rank] then
        tasks[#tasks + 1] = DeleteTask("extra food", Only(FOOD_ITEMS[f.rank]), DB.food)
    end
end

-- /conjure bagspace: remove all conjured items, or trim food and water to the numbers given.
-- Older ranks of food and water are always removed.
local function BuildTrimTasks()
    local tasks = {}
    local w, f = known["Conjure Water"], known["Conjure Food"]
    local bestW = w and WATER_ITEMS[w.rank]
    local bestF = f and FOOD_ITEMS[f.rank]
    if trimFood == nil and trimWater == nil then
        tasks[#tasks + 1] = DeleteTask("conjured water", ALL_WATER, 0)
        tasks[#tasks + 1] = DeleteTask("conjured food", ALL_FOOD, 0)
        for _, g in ipairs(GEMS) do tasks[#tasks + 1] = DeleteTask(g.item, Only(g.item), 0) end
        return tasks
    end
    tasks[#tasks + 1] = DeleteTask("older water", Except(ALL_WATER, bestW), 0)
    tasks[#tasks + 1] = DeleteTask("older food", Except(ALL_FOOD, bestF), 0)
    if bestW then tasks[#tasks + 1] = DeleteTask("extra water", Only(bestW), trimWater or 0) end
    if bestF then tasks[#tasks + 1] = DeleteTask("extra food", Only(bestF), trimFood or 0) end
    return tasks
end

-- /conjure test: set up starting condition A (empty) or B (partly stocked).
-- B = half your water and food targets, every gem except your highest, Arcane Intellect on, armor off.
local function BuildSetupTasks()
    local tasks = {}
    local B = testCondition == "B"
    -- buffs first
    for _, name in ipairs(BUFF_NAMES) do
        if not (B and name == "Arcane Intellect") then
            tasks[#tasks + 1] = { label = name, verb = "remove", cancel = true, target = 0 }
        end
    end
    if B and known["Arcane Intellect"] then
        tasks[#tasks + 1] = { label = "Arcane Intellect", verb = "cast", spellID = known["Arcane Intellect"].id, target = 1, buff = true }
    end
    local w, f = known["Conjure Water"], known["Conjure Food"]
    local bestW = w and WATER_ITEMS[w.rank]
    local bestF = f and FOOD_ITEMS[f.rank]
    tasks[#tasks + 1] = DeleteTask("older water", Except(ALL_WATER, bestW), 0)
    tasks[#tasks + 1] = DeleteTask("older food", Except(ALL_FOOD, bestF), 0)
    local wantW = B and math.max(1, math.floor(DB.water / 2)) or 0
    local wantF = B and math.max(1, math.floor(DB.food / 2)) or 0
    if bestW then
        if wantW > 0 then
            tasks[#tasks + 1] = { label = "water", verb = "conjure", spellID = w.id, item = bestW, target = wantW, conjure = true }
        end
        tasks[#tasks + 1] = DeleteTask("water", Only(bestW), wantW)
    end
    if bestF then
        if wantF > 0 then
            tasks[#tasks + 1] = { label = "food", verb = "conjure", spellID = f.id, item = bestF, target = wantF, conjure = true }
        end
        tasks[#tasks + 1] = DeleteTask("food", Only(bestF), wantF)
    end
    local highest
    for _, g in ipairs(GEMS) do if known[g.spell] then highest = g end end
    for _, g in ipairs(GEMS) do
        local k = known[g.spell]
        if B and k and g ~= highest then
            tasks[#tasks + 1] = { label = g.item, verb = "conjure", spellID = k.id, item = g.item, target = 1, conjure = true }
        else
            tasks[#tasks + 1] = DeleteTask(g.item, Only(g.item), 0)
        end
    end
    return tasks
end

local function BuildTasks()
    if mode == "trim" then return BuildTrimTasks() end
    if mode == "setup" then return BuildSetupTasks() end
    local tasks = BuildStockTasks()
    if DB.exact then BuildExactTasks(tasks) end
    return tasks
end

-- True if this task still needs doing.
local function Needed(task, have)
    if task.delete or task.cancel then return have > task.target end
    return have < task.target
end

local drinkPhase = false -- set once everything is stocked; drinking uses water, so don't top up again
local function NextTask()
    if drinkPhase then return nil end
    for _, task in ipairs(BuildTasks()) do
        local have = TaskCount(task)
        if Needed(task, have) then return task, have end
    end
end

local function IsOurSpell(spellID)
    spellID = Plain(spellID)
    if not spellID then return false end
    for _, task in ipairs(BuildTasks()) do
        if task.conjure and task.spellID == spellID then return true end
    end
end

---------------------------------------------------------------------------
-- Button and binding (only ever changed out of combat)
---------------------------------------------------------------------------
local function SpellName(spellID)
    if C_Spell and C_Spell.GetSpellName then return C_Spell.GetSpellName(spellID) end
    return (GetSpellInfo(spellID))
end

-- Point the scroll key straight at a spell, the same way a normal key binding
-- casts a spell. (v1.0 used a secure button, which Forever ignored for wheel scrolls.)
-- spec is a spell ID, "item:<id>" to use an item, or nil for "do nothing".
-- Buffs always go on you: a plain spell binding would cast on whatever friendly
-- target you have (NPCs included), so buffs are cast through a one-line macro,
-- "/cast [@player] Arcane Intellect", kept in your character macros as "AutoConjure".
local MACRO_NAME = "AutoConjure"
local SELF_BUFFS = { ["Arcane Intellect"] = true, ["Mage Armor"] = true, ["Ice Armor"] = true, ["Frost Armor"] = true }
local macroWarned = false
local function SelfCastMacro(spellName)
    if InCombatLockdown() or not (CreateMacro and GetMacroIndexByName) then return false end
    local body = "#showtooltip\n/cast [@player] " .. spellName
    local ok = pcall(function()
        local idx = GetMacroIndexByName(MACRO_NAME)
        if idx and idx > 0 then
            EditMacro(idx, MACRO_NAME, nil, body)
        else
            local made = pcall(CreateMacro, MACRO_NAME, 134400, body, true) -- character macro
            if not made or (GetMacroIndexByName(MACRO_NAME) or 0) == 0 then
                CreateMacro(MACRO_NAME, 134400, body, false)              -- or a general one
            end
        end
    end)
    return ok and (GetMacroIndexByName(MACRO_NAME) or 0) > 0
end

-- True if a plain spell binding would land on someone else (a friendly target that isn't you).
local function FriendlyOtherTarget()
    return UnitExists("target") and not UnitIsUnit("target", "player") and UnitIsFriend("player", "target")
end

local function SetButton(spec)
    if currentSpell == (spec or false) then return end
    currentSpell = spec or false
    local ok, err = pcall(function()
        if type(spec) == "string" and spec:find("^act:") then
            SetOverrideBindingClick(owner, true, DB.key, "AutoConjureAction")
            Log("wheel now does: " .. spec:sub(5))
        elseif type(spec) == "string" then
            SetOverrideBindingItem(owner, true, DB.key, spec)
            Log("wheel now uses " .. spec)
        elseif spec and SpellName(spec) and (SELF_BUFFS[SpellName(spec)] or SpellName(spec) == "Arcane Brilliance") then
            if SelfCastMacro(SpellName(spec)) then
                SetOverrideBinding(owner, true, DB.key, "MACRO " .. MACRO_NAME)
                Log("wheel now casts " .. SpellName(spec) .. " on you (macro)")
            elseif FriendlyOtherTarget() then
                -- No macro slot free: never let the buff land on someone else.
                SetOverrideBindingClick(owner, true, DB.key, "AutoConjureNoop")
                currentSpell = "blocked"
                if not macroWarned then
                    macroWarned = true
                    Print("Couldn't make the AutoConjure macro (macro slots full?). Clear your target to cast your buffs.")
                end
            else
                SetOverrideBindingSpell(owner, true, DB.key, SpellName(spec))
                Log("wheel now casts " .. SpellName(spec))
            end
        elseif spec and SpellName(spec) then
            SetOverrideBindingSpell(owner, true, DB.key, SpellName(spec))
            Log("wheel now casts " .. SpellName(spec))
        else
            SetOverrideBindingClick(owner, true, DB.key, "AutoConjureNoop")
            Log("wheel now does nothing")
        end
    end)
    if not ok then
        Print("|cffff4040Error setting the scroll key:|r " .. tostring(err))
    end
end

local function AltKey()
    return DB.key == "MOUSEWHEELUP" and "MOUSEWHEELDOWN" or "MOUSEWHEELUP"
end

-- While drinking, the other wheel direction casts Evocation (if allowed and ready).
local function SetAltEvocation(on)
    if on == altBound then return end
    altBound = on
    if on then
        SetOverrideBindingSpell(owner, true, AltKey(), SpellName(known["Evocation"].id))
    else
        SetOverrideBinding(owner, true, AltKey(), nil)
    end
end

local function DrinkingNow()
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return false end
    for _, name in ipairs({ "Drink", "Refreshment" }) do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataBySpellName, "player", name, "HELPFUL")
        if ok and aura then return true end
    end
    return false
end

-- Your best conjured water in your bags, as "item:<id>", for the final drink.
local function BestWater()
    local w = known["Conjure Water"]
    if not w then return nil end
    local id = DB.learned[w.id]
    if id and ItemCount(id) > 0 then return "item:" .. id end
    local name = WATER_ITEMS[w.rank]
    for itemID in pairs(BagSnapshot()) do
        if GetItemNameByID(itemID) == name then return "item:" .. itemID end
    end
end

local Finished -- forward declaration
local wizardWhenResting = false
local ShowTestChoice, ShowTestReady, ShowLoginAlert, ShowInstanceAlert, HideAllWindows -- pop-ups (defined further down)
local function Stop(msg, finished)
    active = false
    pendingAction = nil
    altBound, drinking = false, false
    if ticker then ticker:Cancel(); ticker = nil end
    casting, channeling, waitingBag = false, false, false
    lastNotice = nil
    label:Hide()

    if InCombatLockdown() then
        endAfterCombat = true
    else
        ClearOverrideBindings(owner)
        currentSpell = false
    end
    if msg then Toast(msg); Log(msg) end
    if Finished then Finished(finished) end
end

local function KeyText()
    if DB.key == "MOUSEWHEELDOWN" then return "Scroll the mouse wheel down" end
    if DB.key == "MOUSEWHEELUP" then return "Scroll the mouse wheel up" end
    return "Press " .. DB.key
end

local function Prompt(action, second)
    local text = ("%s to %s"):format(KeyText(), action)
    if second then text = text .. "\n|cffffffff" .. second .. "|r" end
    label:SetText(text)
end

-- Delete one stack (or part of one) of the given items, so the total drops toward target.
local function DeleteOne(names, excess)
    local pick
    for bag = 0, NUM_BAGS do
        for slot = 1, NumSlots(bag) do
            local id, count = SlotItem(bag, slot)
            if id and names[GetItemNameByID(id) or ""] and (not pick or count < pick.count) then
                pick = { bag = bag, slot = slot, count = count, id = id }
            end
        end
    end
    if not pick then return end
    ClearCursor()
    if pick.count <= excess then
        C_Container.PickupContainerItem(pick.bag, pick.slot)
    else
        C_Container.SplitContainerItem(pick.bag, pick.slot, excess)
    end
    if CursorHasItem() then
        DeleteCursorItem()
        Log(("deleted %d x %s"):format(math.min(pick.count, excess), tostring(GetItemNameByID(pick.id))))
    else
        Log("could not pick up the item to delete")
    end
end

local function CancelBuffByName(name)
    for i = 1, 40 do
        local ok, aura = pcall(C_UnitAuras.GetAuraDataByIndex, "player", i, "HELPFUL")
        if not ok or not aura then return end
        if Plain(aura.name) == name then
            CancelUnitBuff("player", i)
            Log("removed " .. name)
            return
        end
    end
end

local Refresh -- defined below
local function RefreshSoon()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0.5, function() refreshQueued = false; Refresh() end)
end

local function EvoAvailable()
    local evo = known["Evocation"]
    return evo and EvoAllowed() and not evoBlocked and SpellReady(evo.id)
end

local function WarnSound()
    pcall(PlaySound, SOUNDKIT and SOUNDKIT.RAID_WARNING or 8959, "Master")
end

local function RefreshInner()
    if not active or InCombatLockdown() then return end
    if casting or channeling or waitingBag then
        Log(("waiting: casting %s, channeling %s, bag update %s"):format(tostring(casting), tostring(channeling), tostring(waitingBag)))
        SetButton(nil) -- scrolling now would do nothing or cut Evocation short
        SetAltEvocation(false)
        return
    end
    local now = GetTime()
    if gcdUntil > now then
        SetButton(nil) -- scrolling during the global cooldown just fails
        RefreshSoon()
        return
    end
    if pauseUntil > now then
        -- Drinking mid-run: the wheel does nothing for a few seconds so you don't stand up by accident.
        SetButton(nil)
        label:SetText(("Drinking: stop scrolling until your mana is full\n|cffffffff%d|r"):format(math.ceil(pauseUntil - now)))
        RefreshSoon()
        return
    end
    local task, have = NextTask()
    if not task then
        -- Last step: drink to top up mana.
        if drinking then
            SetButton(nil)
            if EvoAvailable() and evoWindowUntil > now then
                SetAltEvocation(true)
                label:SetText(("Drinking. Scroll the mouse wheel %s to cast Evocation instead\n|cffffffff%d|r")
                    :format(AltKey() == "MOUSEWHEELUP" and "up" or "down", math.ceil(evoWindowUntil - now)))
                RefreshSoon()
                return
            end
            Stop("All done. Stay seated until your mana is full.", true)
            return
        end
        local water = mode == "stock" and not drinkDone and DB.drink and BestWater()
        if water then
            drinkPhase = true
            SetButton(water)
            Prompt("drink", "Tops up your mana")
            return
        end
        Stop(mode == "trim" and "Bag space cleared." or mode == "setup" and "Test set-up done." or "All done.", true)
        return
    end
    -- Delete a stack or remove a buff: no mana needed.
    if task.delete or task.cancel then
        local t = task
        pendingAction = function()
            if InCombatLockdown() then return end
            if t.delete then
                DeleteOne(t.names, TaskCount(t) - t.target)
                waitingBag = true
                C_Timer.After(1.5, function() if waitingBag then waitingBag = false; Refresh() end end)
            else
                CancelBuffByName(t.label)
            end
            Refresh()
        end
        SetButton("act:" .. t.verb .. " " .. t.label)
        Log(("next: %s %s, have %s, want %d"):format(t.verb, t.label, tostring(have), t.target))
        if t.delete then
            Prompt("remove " .. t.label, ("%d / %d"):format(have, t.target))
        else
            Prompt("remove " .. t.label)
        end
        return
    end
    local evo = known["Evocation"]
    local noMana = GameSaysNoMana(task.spellID)
    if noMana == false then oom = false end
    if oom or noMana then
        if mode == "stock" and evo and EvoAllowed() and not evoBlocked and SpellReady(evo.id) then
            SetButton(evo.id)
            Prompt("cast Evocation", "Out of mana")
            Notice("Out of mana. Next scroll casts Evocation.")
        else
            local water = DB.drink and BestWater()
            if water then
                SetButton(water)
                Prompt("drink", "Out of mana")
                if lastNotice ~= "oomdrink" then WarnSound() end
                Notice("Out of mana. Next scroll drinks your water.")
                lastNotice = "oomdrink"
            else
                SetButton(task.spellID) -- once you have mana again, the next scroll just works
                Prompt(task.verb .. " " .. task.label, "Out of mana: drink or wait first")
                Notice("Out of mana. Drink or wait, then keep scrolling.")
            end
        end
        return
    end
    if lastNotice and lastNotice:find("mana") then lastNotice = nil end
    if task.target > 1 and FreeSlots() == 0 then
        Notice("Your bags look full. Make space if the cast fails.")
    end
    SetButton(task.spellID)
    Log(("next: %s %s, have %s of %d"):format(task.verb, task.label, tostring(have), task.target))
    if task.buff and currentSpell == "blocked" then
        Prompt("cast " .. task.label, "Clear your target first (no macro slot free)")
    elseif resumeHint then
        Prompt(task.verb .. " " .. task.label, "when your mana is full")
    elseif task.target > 1 then
        Prompt(task.verb .. " " .. task.label, ("%d / %d"):format(have, task.target))
    else
        Prompt(task.verb .. " " .. task.label)
    end
end

function Refresh()
    local ok, err = pcall(RefreshInner)
    if not ok then Print("|cffff4040Error:|r " .. tostring(err) .. "  (please report this at github.com/ASEIcode/AutoConjure/issues)") end
end

local function Start(newMode)
    mode = newMode or "stock"
    if InCombatLockdown() then
        Toast("You're in combat. Try /conjure again once combat ends.")
        return
    end
    local _, class = UnitClass("player")
    if class ~= "MAGE" then
        Toast("Only mages can conjure.")
        return
    end
    ScanSpellbook()
    drinking, drinkDone, altBound, drinkPhase = false, false, false, false
    wipe(recastDone)
    pauseUntil, evoWindowUntil, resumeHint = 0, 0, false
    for _, task in ipairs(BuildTasks()) do
        if task.target > 1 then
            local have = TaskCount(task)
            Log(("%s: you have %d, target %d%s"):format(task.label:gsub("^%l", string.upper), have, task.target,
                have >= task.target and " (nothing to do)" or (", will make about %d more"):format(task.target - have)))
        end
    end
    if not NextTask() then
        if mode == "stock" then
            Toast("You are fully stocked and buffed. Nothing to do.")
        elseif mode == "trim" then
            Toast("Nothing to remove.")
        end
        if Finished then Finished(true, true) end
        return
    end
    active = true
    casting, channeling, waitingBag = false, false, false
    lastNotice = nil
    endAfterCombat = false
    ClearOverrideBindings(owner)
    currentSpell = nil -- force the binding to be set
    oom, evoBlocked = false, false
    lastProgress = GetTime()
    if ticker then ticker:Cancel() end
    ticker = C_Timer.NewTicker(5, function()
        if drinking and GetTime() - drinkStart > 3 and not DrinkingNow() then
            drinking, drinkDone = false, true -- drink finished (or never showed as a buff)
            Refresh()
            return
        end
        if active and not channeling and not casting and not drinking and GetTime() - lastProgress > IDLE_RELEASE then
            Stop("Mouse wheel back to normal (no cast for a while). Type /conjure to carry on.")
        end
    end)
    label:Show()
    Log("started")
    Refresh()
end

---------------------------------------------------------------------------
-- Events
---------------------------------------------------------------------------
owner:RegisterEvent("ADDON_LOADED")
owner:RegisterEvent("PLAYER_REGEN_DISABLED")
owner:RegisterEvent("PLAYER_REGEN_ENABLED")
owner:RegisterEvent("BAG_UPDATE_DELAYED")
owner:RegisterEvent("SPELL_UPDATE_COOLDOWN")
owner:RegisterEvent("SPELL_UPDATE_USABLE")
owner:RegisterEvent("UI_ERROR_MESSAGE")
owner:RegisterUnitEvent("UNIT_SPELLCAST_START", "player")
owner:RegisterUnitEvent("UNIT_SPELLCAST_STOP", "player")
owner:RegisterUnitEvent("UNIT_SPELLCAST_FAILED", "player")
owner:RegisterUnitEvent("UNIT_SPELLCAST_INTERRUPTED", "player")
owner:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
owner:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_START", "player")
owner:RegisterUnitEvent("UNIT_SPELLCAST_CHANNEL_STOP", "player")
owner:RegisterUnitEvent("UNIT_AURA", "player")
owner:RegisterEvent("PLAYER_TARGET_CHANGED")
owner:RegisterEvent("PLAYER_ENTERING_WORLD")

-- The item a conjure spell should make, from the name table (nil if unknown).
local function ExpectedItem(spellID)
    for _, task in ipairs(BuildTasks()) do
        if task.spellID == spellID then return task.item end
    end
end

-- Returns true once the conjured item has really landed in your bags.
-- Forever can fire the "bags changed" event before a new stack appears,
-- so we keep waiting until the count of the right item goes up.
local function LearnFromBags()
    if not (pendingLearn and snapshot) then return true end
    local expected = ExpectedItem(pendingLearn)
    local found
    for itemID, count in pairs(BagSnapshot()) do
        if count > (snapshot[itemID] or 0) then
            local n = GetItemNameByID(itemID) or ""
            if expected then
                if n == expected then found = itemID end
            elseif n:find("^Conjured") or n:find("^Mana ") then
                found = itemID
            end
        end
    end
    if not found then
        Log(("bag check after spell %s: %s not in bags yet, still waiting"):format(tostring(pendingLearn), tostring(expected)))
        return false
    end
    DB.learned[pendingLearn] = found
    Log(("bag check after spell %s: got %s (%s)"):format(tostring(pendingLearn), tostring(found), tostring(GetItemNameByID(found))))
    pendingLearn, snapshot = nil, nil
    return true
end

owner:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        if ... ~= ADDON then return end
        AutoConjureDB = AutoConjureDB or {}
        if not AutoConjureCharDB then
            -- 1.15: settings are now saved per character; start from the old shared settings
            AutoConjureCharDB = {}
            for k in pairs(DEFAULTS) do
                local v = AutoConjureDB[k]
                if type(v) == "table" then
                    local copy = {}
                    for a, b in pairs(v) do copy[a] = b end
                    v = copy
                end
                AutoConjureCharDB[k] = v
            end
            for _, k in ipairs({ "v17", "v18", "v19", "v20" }) do AutoConjureCharDB[k] = AutoConjureDB[k] end
        end
        DB = AutoConjureCharDB
        for k, v in pairs(DEFAULTS) do
            if DB[k] == nil then DB[k] = type(v) == "table" and {} or v end
        end
        if DB.evo == true then DB.evo = "on" elseif DB.evo == false then DB.evo = "off" end
        DB.log = nil -- logging is no longer saved between sessions
        if not DB.v19 then -- 1.10 could learn a late-arriving item for the wrong spell
            DB.learned = {}
            DB.v19 = true
        end
        if not DB.v18 then -- earlier versions could learn the wrong item
            DB.learned = {}
            DB.v18 = true
        end
        if not DB.v20 then -- 1.16.2: Evocation is on everywhere by default; "off in instances" is opt-in
            if DB.evo == "auto" then DB.evo = "on" end
            if DB.instanceAlert == nil then DB.instanceAlert = true end
            DB.v20 = true
        end
        DB.v17 = true -- 1.7 used to lower food 30 -> 20 here; removed in 1.16.2 (default is 30 again)
        return
    end

    if event == "PLAYER_ENTERING_WORLD" then
        local isLogin, isReload = ...
        if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
        if not isReload then
            C_Timer.After(4, function()
                local _, class = UnitClass("player")
                if class ~= "MAGE" or InCombatLockdown() or not DB.instanceAlert then return end
                local inside, kind = IsInInstance()
                if inside and (kind == "party" or kind == "raid") and known["Evocation"] then
                    ShowInstanceAlert()
                end
            end)
        end
        if isLogin then
            C_Timer.After(5, function()
                local _, class = UnitClass("player")
                if class ~= "MAGE" or InCombatLockdown() then return end
                if not DB.setupDone then
                    -- Only pop the setup window up somewhere safe (inn or city); otherwise wait for one.
                    if IsResting() then
                        if ns.OpenWizard then ns.OpenWizard(1) end
                    else
                        wizardWhenResting = true
                        owner:RegisterEvent("PLAYER_UPDATE_RESTING")
                        Toast("Setup opens next time you're in an inn or city (or type /conjure setup).")
                    end
                elseif DB.loginAlert and CountNames(ALL_WATER) + CountNames(ALL_FOOD) == 0 then
                    ShowLoginAlert()
                end
            end)
        end
        return
    end

    if event == "PLAYER_UPDATE_RESTING" then
        if wizardWhenResting and IsResting() and not InCombatLockdown() then
            wizardWhenResting = false
            owner:UnregisterEvent("PLAYER_UPDATE_RESTING")
            if not DB.setupDone and ns.OpenWizard then ns.OpenWizard(1) end
        end
        return
    end

    if event == "PLAYER_REGEN_DISABLED" then
        -- Close every AutoConjure window and pop-up so nothing sits on screen in a fight.
        if HideAllWindows then HideAllWindows() end
        if copyFrame then copyFrame:Hide() end
        -- Bindings can still be changed during this event, just before combat lockdown starts.
        if active then
            ClearOverrideBindings(owner)
            currentSpell = false
            Stop("AutoConjure stopped: you entered combat.")
        end
        return
    elseif event == "PLAYER_REGEN_ENABLED" then
        if endAfterCombat then
            endAfterCombat = false
            ClearOverrideBindings(owner)
            currentSpell = false
        end
        return
    end

    if testStage == "mana" and event == "UNIT_SPELLCAST_SUCCEEDED" and not InCombatLockdown() then
        -- the one pre-test drink was used: further scrolls do nothing
        SetOverrideBindingClick(owner, true, DB.key, "AutoConjureNoop")
        label:SetText("Drinking\n|cffffffffWait until your mana is full, then click Start test|r")
        return
    end
    if not active then return end

    if event == "UI_ERROR_MESSAGE" then
        local _, message = ...
        local text = Plain(message)
        local isMana = false
        if type(text) == "string" then
            isMana = (ERR_OUT_OF_MANA and text == ERR_OUT_OF_MANA) or text:lower():find("mana") ~= nil
        end
        local evo = known["Evocation"]
        if isMana then
            oom = true
        elseif evo and currentSpell == evo.id then
            evoBlocked = true -- e.g. Evocation still on cooldown
            Notice("Evocation isn't ready. Drink or wait, then keep scrolling.")
        end
        Refresh()
        return
    end

    if event == "UNIT_AURA" and not NextTask() then
        local now = DrinkingNow()
        if now and not drinking then
            drinking, drinkStart = true, GetTime()
            lastProgress = GetTime()
            Log("drinking started")
        elseif drinking and not now and GetTime() - drinkStart > 1 then
            drinking, drinkDone = false, true
            Log("drinking ended")
        end
    end

    local unit, castGUID, spellID = ...
    spellID = Plain(spellID)
    if event:find("SPELLCAST") then
        Log(("%s spell %s, wheel set to %s"):format(event:gsub("UNIT_SPELLCAST_", ""), tostring(spellID), tostring(currentSpell)))
    elseif event == "BAG_UPDATE_DELAYED" then
        Log("bags changed, waiting for result: " .. tostring(waitingBag))
    end

    if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START"
        or event == "UNIT_SPELLCAST_SUCCEEDED" or event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        lastProgress = GetTime()
    end

    if event == "UNIT_SPELLCAST_START" then
        casting = true
        resumeHint = false
        -- Credit the cast to whatever the scroll key was set to. The game can report a
        -- different spell ID (another rank) than the spellbook, so don't rely on it.
        local task = (currentSpell and IsOurSpell(currentSpell) and currentSpell) or (IsOurSpell(spellID) and spellID)
        castingTask = task or nil
        if task then
            snapshot = BagSnapshot()
            pendingLearn = task
        end
    elseif event == "UNIT_SPELLCAST_SUCCEEDED" then
        casting = false
        oom = false
        if type(currentSpell) == "number" and not IsOurSpell(currentSpell) then
            recastDone[currentSpell] = true
            -- an instant buff: the next spell has to wait for the global cooldown
            local wait = 1.5
            local ok, cd = pcall(C_Spell.GetSpellCooldown, 61304)
            if ok and cd then
                local st, du = Plain(cd.startTime), Plain(cd.duration)
                if st and du and st > 0 then wait = math.max(0.1, st + du - GetTime()) end
            end
            gcdUntil = GetTime() + wait
        end
        if type(currentSpell) == "string" and currentSpell:find("^item:") and not drinking then
            if drinkPhase then
                -- final drink: offer Evocation for 3 seconds, then hand the wheel back
                drinking, drinkStart = true, GetTime()
                evoWindowUntil = GetTime() + 3
                Log("final drink used")
            else
                -- mid-run drink: pause the wheel for 5 seconds
                oom = false
                pauseUntil = GetTime() + 5
                resumeHint = true
                WarnSound()
                Toast("Drinking. Stop scrolling until your mana is full, then scroll to carry on.")
                Log("mid-run drink used")
            end
        end
        local task = castingTask or (IsOurSpell(spellID) and spellID)
        castingTask = nil
        if task then
            waitingBag = true
            -- Safety net in case the bag update never arrives.
            C_Timer.After(3, function()
                if waitingBag then
                    Log("bag check gave up waiting after 3 seconds")
                    waitingBag, pendingLearn, snapshot = false, nil, nil
                    Refresh()
                end
            end)
        end
    elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_FAILED"
        or event == "UNIT_SPELLCAST_INTERRUPTED" then
        casting = false
        if event ~= "UNIT_SPELLCAST_STOP" then castingTask = nil end
    elseif event == "UNIT_SPELLCAST_CHANNEL_START" then
        channeling = true
    elseif event == "UNIT_SPELLCAST_CHANNEL_STOP" then
        channeling = false
        oom = false
        if drinking or not NextTask() then
            -- Evocation instead of (or after) the final drink: we're topped up.
            drinking, drinkDone = false, true
        end
    elseif event == "BAG_UPDATE_DELAYED" then
        if waitingBag and LearnFromBags() then
            waitingBag = false
        end
    end
    Refresh()
end)

-- Close the chat input after a /conjure command so the next Enter can't repeat it.
local function CloseChatBox()
    C_Timer.After(0, function()
        local eb = ChatEdit_GetActiveWindow and ChatEdit_GetActiveWindow()
        if not eb then return end
        if ChatEdit_DeactivateChat then
            ChatEdit_DeactivateChat(eb)
        elseif ChatFrameUtil and ChatFrameUtil.DeactivateChat then
            ChatFrameUtil.DeactivateChat(eb)
        else
            eb:SetText("")
            eb:ClearFocus()
        end
    end)
end

---------------------------------------------------------------------------
-- Slash commands
---------------------------------------------------------------------------
local function StatusText()
    local evoText = DB.evo == "auto" and "off in dungeons and raids" or DB.evo
    return ("AutoConjure " .. ns.VERSION .. ". Water %d, food %d, mana gems %s, buff check %s (Arcane Intellect %s, armor %s), Evocation %s, drink at end %s, exact %s, key %s."):format(
        DB.water, DB.food, DB.gems and "on" or "off", DB.buffs and "on" or "off", DB.int and "on" or "off",
        DB.armor, evoText, DB.drink and "on" or "off", DB.exact and "on" or "off", DB.key)
        .. (" Recast buffs: %s. In a group: Arcane Brilliance %s, recast every time %s. Minimap button %s."):format(
            DB.buffAlways and "every time" or ("under " .. DB.buffMinutes .. " min left"),
            DB.groupBuff and "on" or "off", DB.groupAlways and "on" or "off", DB.minimap and "on" or "off")
end

local function ShowStatus() Print(StatusText()) end

---------------------------------------------------------------------------
-- Test mode and bug reports
---------------------------------------------------------------------------
local historyMark = 1

local function Version()
    local get = (C_AddOns and C_AddOns.GetAddOnMetadata) or GetAddOnMetadata
    local ok, v = pcall(get, ADDON, "Version")
    return ok and v or "?"
end

local function BagsAndBuffsText()
    local lines = {}
    for id, count in pairs(BagSnapshot()) do
        local n = GetItemNameByID(id) or ""
        if n:find("^Conjured") or n:find("^Mana ") then lines[#lines + 1] = ("  %s x%d (item %d)"):format(n, count, id) end
    end
    table.sort(lines)
    if #lines == 0 then lines[1] = "  (no conjured items)" end
    local buffs = {}
    for _, name in ipairs(BUFF_NAMES) do if AuraByName(name) then buffs[#buffs + 1] = name end end
    lines[#lines + 1] = "  Buffs: " .. (#buffs > 0 and table.concat(buffs, ", ") or "none")
    return table.concat(lines, "\n")
end

local function BuildReport(fromMark)
    ScanSpellbook()
    local _, build, _, iface = GetBuildInfo()
    local out = {
        ("AutoConjure %s report, %s"):format(Version(), date("%Y-%m-%d %H:%M")),
        ("Client build %s, interface %s. Level %d mage."):format(tostring(build), tostring(iface), UnitLevel("player")),
        "Settings: " .. StatusText(),
        "Spells found:",
    }
    for name, k in pairs(known) do out[#out + 1] = ("  %s: spell %d, rank %d"):format(name, k.id, k.rank) end
    if testCondition then out[#out + 1] = "Test starting condition: " .. (testCondition == "A" and "A (empty)" or "B (partly stocked)") end
    if testStartBags then out[#out + 1] = "Bags and buffs at the start of the run:\n" .. testStartBags end
    out[#out + 1] = "Bags and buffs now:\n" .. BagsAndBuffsText()
    out[#out + 1] = "Log:"
    for i = fromMark or 1, #history do out[#out + 1] = "  " .. history[i] end
    return table.concat(out, "\n")
end

local function ShowReport(fromMark)
    ShowCopyWindow(BuildReport(fromMark), "AutoConjure report")
end

-- Own pop-up windows. Blizzard's StaticPopup system and UISpecialFrames are not used:
-- touching them from an addon taints the Escape menu and key bindings (1.15 bug).
local dialogs = {}
local function HideDialog(key)
    if dialogs[key] then dialogs[key]:Hide() end
end
local function ShowDialog(key, text, buttons)
    local d = dialogs[key]
    if not d then
        d = CreateFrame("Frame", nil, UIParent, "BasicFrameTemplateWithInset")
        d:SetSize(380, 200)
        d:SetPoint("CENTER", 0, 120)
        d:SetFrameStrata("DIALOG")
        d:SetMovable(true)
        d:SetResizable(true)
        if d.SetResizeBounds then d:SetResizeBounds(300, 150, 800, 500) end
        d:EnableMouse(true)
        d:RegisterForDrag("LeftButton")
        d:SetScript("OnDragStart", d.StartMoving)
        d:SetScript("OnDragStop", d.StopMovingOrSizing)
        d.text = d:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        d.text:SetPoint("TOPLEFT", 16, -32)
        d.text:SetPoint("BOTTOMRIGHT", -16, 44)
        d.text:SetJustifyH("LEFT")
        d.text:SetJustifyV("TOP")
        local grip = CreateFrame("Button", nil, d)
        grip:SetSize(16, 16)
        grip:SetPoint("BOTTOMRIGHT", -3, 3)
        grip:SetNormalTexture("Interface\\ChatFrame\\UI-ChatIM-SizeGrabber-Up")
        grip:SetScript("OnMouseDown", function() d:StartSizing("BOTTOMRIGHT") end)
        grip:SetScript("OnMouseUp", function() d:StopMovingOrSizing() end)
        d.buttons = {}
        dialogs[key] = d
    end
    d.text:SetText(text)
    for _, b in ipairs(d.buttons) do b:Hide() end
    local width = 110
    local total = #buttons * width + (#buttons - 1) * 8
    for i, info in ipairs(buttons) do
        local b = d.buttons[i]
        if not b then
            b = CreateFrame("Button", nil, d, "UIPanelButtonTemplate")
            b:SetSize(width, 24)
            d.buttons[i] = b
        end
        b:ClearAllPoints()
        b:SetPoint("BOTTOMLEFT", d, "BOTTOM", -total / 2 + (i - 1) * (width + 8), 14)
        b:SetText(info[1])
        b:SetScript("OnClick", function() d:Hide(); if info[2] then info[2]() end end)
        b:Show()
    end
    d:Show()
end
HideAllWindows = function()
    for _, d in pairs(dialogs) do d:Hide() end
    if ns.CloseWizard then ns.CloseWizard() end
    if ns.CloseOptions then ns.CloseOptions() end
    if ns.CloseMinimapMenu then ns.CloseMinimapMenu() end
end

local function BeginTestSetup(cond)
    HideDialog("test")
    testCondition, testStage, testStartBags = cond, "setup", nil
    logging = true
    Toast(("Test set-up %s: scroll the mouse wheel down until it says the test is ready."):format(cond))
    Start("setup")
end

local function BeginTestRun()
    HideDialog("testready")
    testStage = "running"
    testStartBags = BagsAndBuffsText()
    historyMark = #history + 1
    logging = true
    Log("test run started, condition " .. tostring(testCondition))
    Toast("Test started: scroll the mouse wheel down.")
    Start("stock")
end

Finished = function(finished, nothingToDo)
    if mode == "setup" then
        if finished then
            -- Mana can't be read by addons, so ask the player to top up and confirm.
            testStage = "mana"
            local water = BestWater()
            if water and not InCombatLockdown() then
                SetOverrideBindingItem(owner, true, DB.key, water)
                label:SetText("Test set-up done\n|cffffffffScroll down once to drink, wait until your mana is full, then click Start test|r")
            else
                label:SetText("Test set-up done\n|cffffffffRest or drink until your mana is full, then click Start test|r")
            end
            label:Show()
            ShowTestReady()
        else
            testStage = nil
            Toast("Test set-up stopped.")
        end
    elseif mode == "stock" and testStage == "running" then
        testStage = nil
        logging = false
        Toast("Test finished. Copy the report and post it on the AutoConjure GitHub issues page.")
        ShowReport(historyMark)
    end
end

ShowTestChoice = function()
    ShowDialog("test", "AutoConjure test mode\n\nPick a starting condition. The addon sets it up as you scroll the mouse wheel down (it removes buffs, conjures and deletes conjured items), then tells you when to start.\n\nEmpty: no conjured items, no buffs.\nPartly stocked: half your water and food, every gem but your best, Arcane Intellect on, armor off.",
        { { "Empty", function() BeginTestSetup("A") end },
          { "Partly stocked", function() BeginTestSetup("B") end },
          { "Cancel" } })
    dialogs.test:SetHeight(260)
end

ShowTestReady = function()
    ShowDialog("testready", "AutoConjure test: set-up done.\n\nYour bags now match the starting condition. For a fair test, start with full mana: drink or rest until your mana bar is full, then click Start test and scroll the mouse wheel down.",
        { { "Start test", function() BeginTestRun() end },
          { "Cancel", function()
                testStage = nil
                if not InCombatLockdown() then ClearOverrideBindings(owner) end
                label:Hide()
                Toast("Test cancelled.")
            end } })
end

local function ShowHelp()
    Print("Commands:")
    Print("/conjure  start (out of combat), then scroll the mouse wheel down")
    Print("/conjure stop  cancel and give the wheel back")
    Print("/conjure water 40  set how much water to keep (0 = skip)")
    Print("/conjure food 20  set how much food to keep (0 = skip)")
    Print("/conjure gems on | off  conjure mana gems")
    Print("/conjure buffs on | off  turn the whole buff check on or off")
    Print("/conjure int on | off  keep Arcane Intellect up")
    Print("/conjure drink on | off  drink your best water as the last step")
    Print("/conjure armor mage | ice | frost | off  which armor to keep up (best rank)")
    Print("/conjure evo on | off | auto  use Evocation when out of mana (auto = not in dungeons and raids)")
    Print("/conjure instancealert on | off  ask about Evocation when you enter a dungeon or raid")
    Print("/conjure key MOUSEWHEELUP  use a different key or wheel direction")
    Print("/conjure exact on | off  delete extra water and food above your targets before the final drink")
    Print("/conjure bagspace  remove all conjured items (scroll down); /conjure bagspace 20 20 keeps 20 food and 20 water")
    Print("/conjure test  guided test run with a copyable report; /conjure report  bug report window")
    Print("/conjure setup  run the setup wizard again; /conjure options  options window")
    Print("/conjure refresh 5 | always  when to recast buffs (minutes left, or every time)")
    Print("/conjure group on | off  Arcane Brilliance instead of Arcane Intellect in a group")
    Print("/conjure minimap on | off  show or hide the minimap button")
    Print("/conjure status  show settings")
    Print("/conjure copy  open everything AutoConjure printed, ready to copy")
    Print("/conjure reset  back to defaults")
end

ShowInstanceAlert = function()
    local here = DB.evo == "on"
    local text = here
        and "AutoConjure: you're in a dungeon or raid.\n\nAutoConjure will cast Evocation here if you run out of mana while conjuring. Keep it on, or save Evocation for fights?"
        or "AutoConjure: you're in a dungeon or raid.\n\nAutoConjure will NOT cast Evocation here (it drinks instead). Turn it on for here?"
    ShowDialog("instance", text, {
        { here and "Keep on" or "Turn on", function()
            DB.evo = "on"; Toast("Evocation on, everywhere.") end },
        { here and "Off in dungeons" or "Keep off", function()
            if DB.evo ~= "off" then DB.evo = "auto" end
            Toast("Evocation off in dungeons and raids, on in the open world.") end },
        { "Don't ask again", function()
            DB.instanceAlert = false
            Print("Dungeon reminder off. Turn it back on with /conjure instancealert on.") end },
    })
    dialogs.instance:SetSize(420, 190)
end

ShowLoginAlert = function()
    ShowDialog("login", "AutoConjure\n\nYou have no conjured food or water. Conjure now?\n\n(Then scroll the mouse wheel down.)",
        { { "Conjure", function() Start("stock") end }, { "Not now" } })
end

-- Shared with Setup.lua (the setup wizard / options window).
ns.VERSION = "1.16.3"
ns.ShowHelp = ShowHelp
ns.IsRunning = function() return active end
ns.StopRun = function() if active then Stop("AutoConjure stopped.") return true end end
ns.HideDialog = HideDialog
ns.GetDB = function() return DB end
ns.DEFAULTS = DEFAULTS
ns.GEMS = GEMS
ns.known = known
ns.ScanSpellbook = ScanSpellbook
ns.Start = Start
ns.Print = Print
ns.Toast = Toast
ns.StatusText = StatusText
ns.dialogs = dialogs

SLASH_AUTOCONJURE1 = "/conjure"
SlashCmdList["AUTOCONJURE"] = function(msg)
    CloseChatBox()
    local cmd, arg = (msg or ""):lower():match("^%s*(%S*)%s*(.-)%s*$")
    if cmd == "" or cmd == "start" then
        if testStage == "mana" then BeginTestRun() return end
        Start("stock")
    elseif cmd == "test" then
        if InCombatLockdown() then Print("Not in combat.") return end
        if arg == "a" or arg == "empty" then BeginTestSetup("A")
        elseif arg == "b" or arg == "partly" or arg == "partial" then BeginTestSetup("B")
        else ShowTestChoice() end
    elseif cmd == "setup" then
        ns.OpenWizard(1)
    elseif cmd == "options" or cmd == "config" then
        ns.OpenOptions()
    elseif cmd == "minimap" then
        if arg == "on" then DB.minimap = true elseif arg == "off" then DB.minimap = false else DB.minimap = not DB.minimap end
        if ns.UpdateMinimapButton then ns.UpdateMinimapButton() end
        Print("Minimap button " .. (DB.minimap and "on." or "off. Turn it back on with /conjure minimap on."))
    elseif cmd == "refresh" then
        local n = tonumber(arg)
        if arg == "always" then DB.buffAlways = true
        elseif n and n >= 0 and n <= 30 then DB.buffAlways = false; DB.buffMinutes = math.floor(n)
        else Print("Usage: /conjure refresh 5 (recast buffs with under 5 minutes left) or /conjure refresh always") return end
        Print(DB.buffAlways and "Buffs are recast every time you conjure." or ("Buffs are recast with under %d minutes left."):format(DB.buffMinutes))
    elseif cmd == "group" then
        if arg == "on" then DB.groupBuff = true elseif arg == "off" then DB.groupBuff = false else DB.groupBuff = not DB.groupBuff end
        Print("Arcane Brilliance in a group " .. (DB.groupBuff and "on (once you've learned it)." or "off."))
    elseif cmd == "report" then
        ShowReport(1)
    elseif cmd == "exact" then
        if arg == "on" then DB.exact = true elseif arg == "off" then DB.exact = false else DB.exact = not DB.exact end
        Print("Exact mode " .. (DB.exact and "on: extra water and food above your targets are deleted before the final drink." or "off."))
    elseif cmd == "bagspace" then
        local text = arg:lower()
        local f = tonumber(text:match("food%s*(%d+)"))
        local w = tonumber(text:match("water%s*(%d+)"))
        if not f and not w then
            local a, b = text:match("(%d+)%D+(%d+)")
            if a then f, w = tonumber(a), tonumber(b) else f = tonumber(text:match("(%d+)")) end
        end
        trimFood, trimWater = f, w
        if f or w then
            Toast(("Bag space: scroll down to trim food to %d and water to %d."):format(f or 0, w or 0))
        else
            Toast("Bag space: scroll down to remove all conjured food, water and gems.")
        end
        Start("trim")
    elseif cmd == "stop" then
        if active then Stop("AutoConjure stopped.") else Print("Not running.") end
    elseif cmd == "water" or cmd == "food" then
        local n = tonumber(arg)
        if not n or n < 0 or n > 200 then
            Print(("Usage: /conjure %s <0-200>"):format(cmd))
        else
            DB[cmd] = math.floor(n)
            Print(("Will keep %d %s%s."):format(DB[cmd], cmd, DB[cmd] == 0 and " (skipped)" or ""))
            if active then Refresh() end
        end
    elseif cmd == "buffs" or cmd == "buff" then
        if arg == "on" then DB.buffs = true elseif arg == "off" then DB.buffs = false else DB.buffs = not DB.buffs end
        Print("Buff check " .. (DB.buffs and "on (Arcane Intellect and armor)." or "off. AutoConjure only conjures now."))
        if active then Refresh() end
    elseif cmd == "drink" then
        if arg == "on" then DB.drink = true elseif arg == "off" then DB.drink = false else DB.drink = not DB.drink end
        Print("Drink at the end " .. (DB.drink and "on." or "off."))
    elseif cmd == "int" then
        if arg == "on" then DB.int = true elseif arg == "off" then DB.int = false else DB.int = not DB.int end
        Print("Arcane Intellect " .. (DB.int and "on." or "off."))
        if active then Refresh() end
    elseif cmd == "armor" or cmd == "armour" then
        if arg == "mage" or arg == "ice" or arg == "frost" or arg == "off" then
            DB.armor = arg
            ScanSpellbook()
            local spell = ArmorSpell()
            if DB.armor == "off" then Print("Armor check off.")
            elseif spell then Print(("Armor: %s (your best rank)."):format(spell))
            else Print("You don't know that armor yet.") end
            if active then Refresh() end
        else
            local list = {}
            ScanSpellbook()
            for _, n in ipairs({ "Mage Armor", "Ice Armor", "Frost Armor" }) do
                if known[n] then list[#list + 1] = n end
            end
            Print("Usage: /conjure armor mage | ice | frost | off. You know: " .. (#list > 0 and table.concat(list, ", ") or "none"))
        end
    elseif cmd == "gems" then
        if arg == "on" then DB.gems = true elseif arg == "off" then DB.gems = false else DB.gems = not DB.gems end
        Print("Mana gems " .. (DB.gems and "on." or "off."))
        if active then Refresh() end
    elseif cmd == "instancealert" then
        DB.instanceAlert = (arg == "on") or (arg ~= "off" and not DB.instanceAlert)
        Print("Dungeon and raid Evocation reminder " .. (DB.instanceAlert and "on." or "off."))
    elseif cmd == "evo" or cmd == "evocation" then
        if arg == "on" or arg == "off" or arg == "auto" then DB.evo = arg
        else DB.evo = (DB.evo == "off") and "on" or "off" end
        Print(DB.evo == "auto" and "Evocation off in dungeons and raids, on in the open world." or ("Evocation " .. DB.evo .. "."))
        if active then Refresh() end
    elseif cmd == "key" then
        if active then Print("Stop first (/conjure stop), then change the key.") return end
        if arg == "" then Print("Usage: /conjure key MOUSEWHEELDOWN (or MOUSEWHEELUP, F, SHIFT-F ...)") return end
        DB.key = arg:upper()
        Print("Key set to " .. DB.key .. ".")
    elseif cmd == "alert" then
        if arg == "on" then DB.loginAlert = true elseif arg == "off" then DB.loginAlert = false else DB.loginAlert = not DB.loginAlert end
        Print("Login alert " .. (DB.loginAlert and "on." or "off."))
    elseif cmd == "status" then
        ShowStatus()
    elseif cmd == "copy" then
        ShowCopyWindow()
    elseif cmd == "log" then
        if arg == "on" then logging = true elseif arg == "off" then logging = false else logging = not logging end
        Print("Logging " .. (logging and "on until you reload or log out." or "off."))
    elseif cmd == "manatest" then
        -- Finds out which ways of reading your mana Forever lets addons use.
        local function Probe(label, fn)
            local ok, v, v2 = pcall(fn)
            if not ok then Print(label .. ": error " .. tostring(v)) return end
            local secret = issecretvalue and issecretvalue(v)
            local secret2 = v2 ~= nil and issecretvalue and issecretvalue(v2)
            Print(("%s: %s%s"):format(label, secret and "SECRET" or tostring(v),
                v2 ~= nil and (", " .. (secret2 and "SECRET" or tostring(v2))) or ""))
        end
        Probe("UnitPower", function() return UnitPower("player", 0) end)
        Probe("UnitPowerMax", function() return UnitPowerMax("player", 0) end)
        Probe("UnitPowerPercent", function() return UnitPowerPercent and UnitPowerPercent("player", 0) end)
        ScanSpellbook()
        for _, name in ipairs({ "Conjure Water", "Arcane Intellect", "Evocation" }) do
            local k = known[name]
            if k then
                Probe(name .. " usable, no mana", function() return C_Spell.IsSpellUsable(k.id) end)
                Probe(name .. " cost", function()
                    local c = C_Spell.GetSpellPowerCost(k.id)
                    return c and c[1] and c[1].cost
                end)
                Probe(name .. " cooldown start", function() return C_Spell.GetSpellCooldown(k.id).startTime end)
            end
        end
        Probe("Mana bar value", function()
            local bar = PlayerFrame and PlayerFrame.manabar
            return bar and bar:GetValue(), bar and select(2, bar:GetMinMaxValues())
        end)
        Probe("Drinking aura", function()
            local a = C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName and C_UnitAuras.GetAuraDataBySpellName("player", "Drink", "HELPFUL")
            return a and a.name or "none"
        end)
    elseif cmd == "debug" then
        ScanSpellbook()
        for name, k in pairs(known) do
            Print(("%s: spell %d, rank %d, name in game '%s'"):format(name, k.id, k.rank, tostring(SpellName(k.id))))
        end
        for _, task in ipairs(BuildTasks()) do
            Print(("%s: have %s of %d (item %s, learned %s), game says no mana: %s"):format(task.label,
                tostring(TaskCount(task)), task.target, tostring(task.item), tostring(DB.learned[task.spellID]),
                tostring(GameSaysNoMana(task.spellID))))
        end
        for id, count in pairs(BagSnapshot()) do
            local n = GetItemNameByID(id)
            if n and (n:find("Conjured") or n:find("Mana ")) then
                Print(("In bags: %s (item %d) x%d, game total %d"):format(n, id, count, ItemCount(id)))
            end
        end
        Print(("Running: %s. Wanted: %s. Game says %s does: %s"):format(tostring(active),
            currentSpell and tostring(SpellName(currentSpell)) or "nothing", DB.key,
            tostring(GetBindingAction and GetBindingAction(DB.key, true))))
    elseif cmd == "reset" then
        if active then Stop() end
        for k, v in pairs(DEFAULTS) do DB[k] = type(v) == "table" and {} or v end
        Print("Settings reset.")
        ShowStatus()
    else
        ShowHelp()
    end
end
