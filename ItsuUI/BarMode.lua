-- Itsu:UI: keyboard bars or controller, one at a time.
-- both use the same action slots, so each mode keeps its own copy of what was in them.
-- every character remembers the mode it last played. log in under the other mode
-- (or switch, which reloads) and its slots get saved for the old mode and the new
-- mode's copy goes back in. nothing is touched when the mode didnt change

local _, ns = ...

-- pages 11-12 (121-144) are skyriding and possess, the game fills those itself
local function Slots()
    local s = {}
    for slot = 1, 180 do
        if slot < 121 or slot > 144 then s[#s + 1] = slot end
    end
    return s
end
local SLOTS = Slots()

function ns.BarMode()
    return ns.db.modules.controller and "controller" or "bars"
end

-- what a slot holds, in a form that still means the same thing after a relog
local function ReadSlot(slot)
    local kind, id, sub = GetActionInfo(slot)
    if not kind then return false end
    if kind == "macro" then
        -- macro indexes shift when macros are added, names dont
        local name = GetMacroInfo(id)
        return name and { kind = kind, name = name } or false
    elseif kind == "summonmount" then
        local _, spellID = C_MountJournal.GetMountInfoByID(id)
        return spellID and { kind = "spell", id = spellID } or false
    end
    return { kind = kind, id = id, sub = sub }
end

local function Same(a, b)
    if not a or not b then return not a and not b end
    return a.kind == b.kind and a.id == b.id and a.name == b.name
end

local function FlyoutSlot(flyoutID)
    local bank = Enum.SpellBookSpellBank.Player
    for i = 1, C_SpellBook.GetNumSpellBookSkillLines() do
        local line = C_SpellBook.GetSpellBookSkillLineInfo(i)
        for slot = line.itemIndexOffset + 1, line.itemIndexOffset + line.numSpellBookItems do
            local info = C_SpellBook.GetSpellBookItemInfo(slot, bank)
            if info and info.itemType == Enum.SpellBookItemType.Flyout and info.actionID == flyoutID then
                return slot
            end
        end
    end
end

local function PickupSaved(e)
    if e.kind == "spell" then
        C_Spell.PickupSpell(e.id)
    elseif e.kind == "item" then
        C_Item.PickupItem(e.id)
    elseif e.kind == "macro" then
        local idx = GetMacroIndexByName(e.name)
        if idx and idx > 0 then PickupMacro(idx) end
    elseif e.kind == "equipmentset" then
        C_EquipmentSet.PickupEquipmentSet(e.id)
    elseif e.kind == "summonpet" and C_PetJournal then
        C_PetJournal.PickupPet(e.id)
    elseif e.kind == "flyout" then
        local slot = FlyoutSlot(e.id)
        if slot then C_SpellBook.PickupSpellBookItem(slot, Enum.SpellBookSpellBank.Player) end
    end
end

-- retail keeps action bars per spec, so a copy per spec
local function SpecKey()
    local idx = C_SpecializationInfo.GetSpecialization()
    local specID = idx and C_SpecializationInfo.GetSpecializationInfo(idx)
    return tostring(specID or 0)
end

local function SaveLayout(mode)
    ns.char.layouts = ns.char.layouts or {}
    local byMode = ns.char.layouts[mode] or {}
    ns.char.layouts[mode] = byMode
    local t = {}
    for _, slot in ipairs(SLOTS) do t[slot] = ReadSlot(slot) end
    byMode[SpecKey()] = t
end

-- false when this mode has nothing saved yet, the slots just carry over then
local function RestoreLayout(mode)
    local byMode = ns.char.layouts and ns.char.layouts[mode]
    local saved = byMode and byMode[SpecKey()]
    if not saved then return false end
    ClearCursor()
    for _, slot in ipairs(SLOTS) do
        local want = saved[slot]
        if not Same(want, ReadSlot(slot)) then
            if want then
                PickupSaved(want)
                -- whatever was in the slot comes back on the cursor, drop it
                if GetCursorInfo() then PlaceAction(slot) end
            end
            -- should be empty, or the saved thing is gone (spell unlearned, macro deleted)
            if not Same(want, ReadSlot(slot)) and GetActionInfo(slot) then PickupAction(slot) end
            ClearCursor()
        end
    end
    return true
end

-- the mode each spec's bars were last laid out for. a spec not seen yet still has
-- whatever it had before tracking started (barModeStart)
local function SwapIfModeChanged()
    ns.RunWhenSafe("barmode", function()
        local mode, key = ns.BarMode(), SpecKey()
        local char = ns.char
        char.barModeBySpec = char.barModeBySpec or {}
        char.barModeStart = char.barModeStart or char.barMode or mode
        local last = char.barModeBySpec[key] or char.barModeStart
        if last ~= mode then
            SaveLayout(last)
            if RestoreLayout(mode) then
                print("|cffff8c00Itsu:UI|r " .. (mode == "controller" and "controller" or "keyboard") .. " action bars put back")
            end
        end
        char.barModeBySpec[key] = mode
        char.barMode = mode
    end)
end

-- the switch itself is just the module flags and a reload, the swap happens on the way back in
function ns.SetBarMode(mode)
    if mode == ns.BarMode() then return end
    if InCombatLockdown() then
        print("|cffff8c00Itsu:UI|r can't switch bars in combat")
        return
    end
    ns.db.modules.bars = mode == "bars"
    ns.db.modules.controller = mode == "controller"
    ReloadUI()
end

StaticPopupDialogs.JARFOREVER_BARMODE = {
    text = "Switch to %s? This reloads the UI. Each mode keeps its own action bar layout.",
    button1 = ACCEPT,
    button2 = CANCEL,
    OnAccept = function(_, data) ns.SetBarMode(data) end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

function ns.AskBarMode(mode)
    if mode == ns.BarMode() then return end
    StaticPopup_Show("JARFOREVER_BARMODE", mode == "controller" and "controller mode" or "keyboard bars", nil, mode)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
-- a spec (or dual spec group) swap loads that spec's own bars, they might still be the other mode's
ev:RegisterEvent("ACTIVE_PLAYER_SPECIALIZATION_CHANGED")
ev:RegisterEvent("ACTIVE_TALENT_GROUP_CHANGED")
ev:SetScript("OnEvent", function(self, event, isLogin, isReload)
    if event == "PLAYER_ENTERING_WORLD" then
        if not (isLogin or isReload) then return end
        self:UnregisterEvent("PLAYER_ENTERING_WORLD")
    end
    -- action slot info isnt always there right away, after a login or a swap
    C_Timer.After(2, SwapIfModeChanged)
end)

-------------------------------------------------------------------------------
-- target modes: who a slot casts at. the slot keeps the real spell and the click only fills in
-- the unit, so cooldowns and range still work and no macros get used. saved per bar mode, slot
-- and spell, another spec with something else in that slot is left alone
-------------------------------------------------------------------------------
local Aim = {}
ns.Aim = Aim

Aim.MODES = {
    { label = "Normal" },
    { key = "heal", label = "Healer target's target", color = { 0.15, 1, 0.15 },
        opts = "[help,nodead] target; [@targettarget,help,nodead] targettarget; none" },
    { key = "harm", label = "Enemy target's target", color = { 1, 0.12, 0.12 },
        opts = "[harm,nodead] target; [@targettarget,harm,nodead] targettarget; none" },
    { key = "self", label = "Self", color = { 1, 0.85, 0 }, opts = "player" },
}
local BY_KEY = {}
for _, m in ipairs(Aim.MODES) do
    if m.key then BY_KEY[m.key] = m end
end

function Aim.Next(key)
    for i, m in ipairs(Aim.MODES) do
        if m.key == key then return Aim.MODES[i % #Aim.MODES + 1].key end
    end
end

local aimCtl
local aimed, aimButtons = {}, {} -- aimed[slot] = what the secure side has right now

local function Saved()
    local aims = ns.char.aims
    if not aims then
        -- the first day only had the controller ones
        aims = { controller = ns.char.aim }
        ns.char.aims, ns.char.aim = aims, nil
    end
    local mode = ns.BarMode()
    aims[mode] = aims[mode] or {}
    return aims[mode]
end

-- name + id. saved by name so a new rank on forever keeps its setting
function Aim.BaseSpell(id)
    id = id and C_Spell.GetBaseSpell(id)
    if id then return C_Spell.GetSpellName(id), id end
end

function Aim.SlotSpell(slot)
    local kind, id = GetActionInfo(slot)
    if kind == "spell" then return Aim.BaseSpell(id) end
end

local function ButtonSlot(b)
    return tonumber(b:GetAttribute("action")) or 0
end

local function PaintAim(b)
    local m = BY_KEY[aimed[ButtonSlot(b)] or 0]
    b.aim:SetShown(m ~= nil)
    if not m then return end
    for _, t in ipairs(b.aim.parts) do t:SetVertexColor(m.color[1], m.color[2], m.color[3]) end
    -- same thickness on every bar no matter how small its scaled
    if not b.aim.round then b.aim:SetScale(UIParent:GetEffectiveScale()) end
end

function Aim.Refresh()
    ns.RunWhenSafe("aim", function()
        if not aimCtl then return end
        local saved = Saved()
        for slot = 1, 180 do
            local list = saved[slot]
            local spell = list and Aim.SlotSpell(slot)
            local key = spell and list[spell]
            if not BY_KEY[key or 0] then key = nil end
            if aimed[slot] ~= key then
                aimed[slot] = key
                aimCtl:SetAttribute("aim" .. slot, key and BY_KEY[key].opts or nil)
            end
        end
        for _, b in ipairs(aimButtons) do PaintAim(b) end
    end)
end

function Aim.Get(slot)
    local list, spell = Saved()[slot], Aim.SlotSpell(slot)
    return list and spell and list[spell] or nil
end

-- key nil = normal
function Aim.Set(slot, spell, key)
    if not spell then return end
    local saved = Saved()
    local list = saved[slot] or {}
    list[spell] = key
    saved[slot] = next(list) and list or nil
    Aim.Refresh()
end

local BORDER = 3
local function AddBorder(b, round)
    local f = CreateFrame("Frame", nil, b)
    f:SetAllPoints()
    f:SetFrameLevel(b:GetFrameLevel() + 6)
    f.parts, f.round = {}, round
    if round then
        -- two thin rings stacked
        for i = 0, 1 do
            local t = ns.Shape(f, "ring", "OVERLAY")
            t:SetPoint("TOPLEFT", -i, i)
            t:SetPoint("BOTTOMRIGHT", i, -i)
            f.parts[i + 1] = t
        end
    else
        f:SetIgnoreParentScale(true)
        for i, side in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
            { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
            local t = f:CreateTexture(nil, "OVERLAY")
            t:SetTexture("Interface\\Buttons\\WHITE8X8")
            t:SetPoint(side[1])
            t:SetPoint(side[2])
            if i <= 2 then t:SetHeight(BORDER) else t:SetWidth(BORDER) end
            f.parts[i] = t
        end
    end
    f:Hide()
    b.aim = f
end

-- any ActionBarButtonTemplate button. round = the controller face buttons
function Aim.Add(b, round)
    if b.aim then return end
    AddBorder(b, round)
    ns.RunWhenSafe("aim" .. b:GetName(), function()
        aimCtl = aimCtl or CreateFrame("Frame", "ItsuUIAimCtl", UIParent, "SecureHandlerStateTemplate")
        SecureHandlerWrapScript(b, "OnClick", aimCtl, [[
            local opts = owner:GetAttribute("aim" .. (self:GetAttribute("action") or 0))
            if not opts then
                self:SetAttribute("unit", nil)
                return
            end
            -- letting go sticks with whoever the press found
            local unit = not down and self:GetAttribute("aimunit") or SecureCmdOptionParse(opts)
            if unit == "none" then unit = nil end
            self:SetAttribute("aimunit", down and unit or nil)
            self:SetAttribute("unit", unit)
            -- nobody fits: no cast, same as the macro
            if not unit then return false end
        ]])
        -- a blocked click still flips the checked look
        b:HookScript("OnClick", function(self)
            if aimed[ButtonSlot(self)] then self:UpdateState() end
        end)
        b:HookScript("OnAttributeChanged", function(self, name)
            if name == "action" then PaintAim(self) end
        end)
        aimButtons[#aimButtons + 1] = b
        Aim.Refresh()
    end)
end

-- set target mode, keyboard bars. hover a button, press the key to walk the modes -----
local DEFAULT_KEY = "Q"
local setting, hovered, hint
local keyOwner = CreateFrame("Frame", "ItsuUIAimKeys", UIParent)

function Aim.Key()
    return ns.db.bars.aimKey or DEFAULT_KEY
end

local function Hex(c)
    return ("|cff%02x%02x%02x"):format(math.floor(c[1] * 255), math.floor(c[2] * 255), math.floor(c[3] * 255))
end

local function ModeText(key)
    local m = BY_KEY[key or 0]
    return m and Hex(m.color) .. m.label .. "|r" or "Normal"
end

local function ShowTip(b)
    local slot = ButtonSlot(b)
    local spell = Aim.SlotSpell(slot)
    -- owned by the cover, the bar button would put its own tooltip back
    GameTooltip:SetOwner(b.aimCover, "ANCHOR_RIGHT")
    if spell then
        GameTooltip:AddLine(spell, 1, 1, 1)
        GameTooltip:AddLine("Casts at: " .. ModeText(Aim.Get(slot)))
        GameTooltip:AddLine(GetBindingText(Aim.Key()) .. " or left click: next", 0.7, 0.7, 0.7)
        GameTooltip:AddLine("Right click: back to Normal", 0.7, 0.7, 0.7)
    else
        GameTooltip:AddLine("Only spells can have a target mode", 0.7, 0.7, 0.7)
    end
    GameTooltip:Show()
end

local function SetHovered(reset)
    if not hovered then return end
    local slot = ButtonSlot(hovered)
    local spell = Aim.SlotSpell(slot)
    if not spell then return end
    Aim.Set(slot, spell, not reset and Aim.Next(Aim.Get(slot)) or nil)
    ShowTip(hovered)
end

-- sits over a bar button while setting, so clicks dont cast or drag anything
local function Cover(b)
    if b.aimCover then return b.aimCover end
    local c = CreateFrame("Button", nil, b)
    c:SetAllPoints()
    c:SetFrameLevel(b:GetFrameLevel() + 600)
    c:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    c:SetHighlightTexture("Interface\\Buttons\\WHITE8X8", "ADD")
    c:GetHighlightTexture():SetVertexColor(1, 1, 1, 0.2)
    c:SetScript("OnEnter", function()
        hovered = b
        ShowTip(b)
    end)
    c:SetScript("OnLeave", function()
        hovered = nil
        GameTooltip:Hide()
    end)
    c:SetScript("OnClick", function(_, button) SetHovered(button == "RightButton") end)
    b.aimCover = c
    return c
end

local function BindKeys()
    ClearOverrideBindings(keyOwner)
    SetOverrideBindingClick(keyOwner, true, Aim.Key(), "ItsuUIAimCycle")
    SetOverrideBindingClick(keyOwner, true, "ESCAPE", "ItsuUIAimExit")
    hint.text:SetText(("Target mode: hover a button, press %s.   %s   %s   %s      Esc when done"):format(
        GetBindingText(Aim.Key()), ModeText("heal"), ModeText("harm"), ModeText("self")))
    hint:SetWidth(hint.text:GetStringWidth() + 44)
end

local function Build()
    local cycle = CreateFrame("Button", "ItsuUIAimCycle", UIParent)
    cycle:RegisterForClicks("AnyDown")
    cycle:SetScript("OnClick", function() SetHovered() end)
    local exit = CreateFrame("Button", "ItsuUIAimExit", UIParent)
    exit:RegisterForClicks("AnyDown")
    exit:SetScript("OnClick", function() Aim.SetMode(false) end)

    hint = CreateFrame("Frame", nil, UIParent)
    hint:SetPoint("TOP", 0, -90)
    hint:SetSize(400, 40)
    hint:SetFrameStrata("DIALOG")
    ns.Glass(hint, 0.85, "pill")
    hint.text = hint:CreateFontString(nil, "OVERLAY")
    hint.text:SetFont(ns.GetFont(), 14, "")
    hint.text:SetPoint("CENTER")
end

function Aim.Setting() return setting end

function Aim.SetMode(on)
    if (on or false) == (setting or false) then return end
    if on and InCombatLockdown() then
        print("|cffff8c00Itsu:UI|r can't set target modes in combat")
        return
    end
    setting = on
    if on then
        if not hint then Build() end
        BindKeys()
    else
        ClearOverrideBindings(keyOwner)
        GameTooltip:Hide()
        hovered = nil
    end
    hint:SetShown(on)
    for _, b in ipairs(aimButtons) do
        -- display only focus bars have the mouse off, leave those be
        if on and b:IsMouseEnabled() then
            Cover(b):Show()
        elseif b.aimCover then
            b.aimCover:Hide()
        end
    end
    if Aim.OnSetMode then Aim.OnSetMode(on) end
end

-- next key pressed becomes the cycle key, escape keeps the old one
local grab
function Aim.PickKey(done)
    if not grab then
        grab = CreateFrame("Frame", nil, UIParent)
        grab:SetAllPoints()
        grab:SetFrameStrata("TOOLTIP")
        grab:Hide()
        grab:EnableKeyboard(true)
        grab:SetScript("OnKeyDown", function(self, key)
            if key:match("^[LR]?SHIFT$") or key:match("^[LR]?CTRL$") or key:match("^[LR]?ALT$") or key:match("^[LR]?META$") then return end
            self:Hide()
            if key ~= "ESCAPE" then ns.db.bars.aimKey = key end
            if setting then BindKeys() end
        end)
        -- combat or a closed window ends it too
        grab:SetScript("OnHide", function(self) if self.done then self.done() end end)
    end
    if InCombatLockdown() then return done() end
    grab.done = done
    grab:Show()
end
function Aim.StopPick() if grab then grab:Hide() end end

local aimEv = CreateFrame("Frame")
aimEv:RegisterEvent("ACTIONBAR_SLOT_CHANGED")
aimEv:RegisterEvent("PLAYER_ENTERING_WORLD")
aimEv:RegisterEvent("PLAYER_REGEN_DISABLED")
local soon
aimEv:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        -- fires right before lockdown, bindings can still go back
        Aim.SetMode(false)
        Aim.StopPick()
        return
    end
    -- slot changes come in bursts
    if soon or not aimCtl then return end
    soon = true
    C_Timer.After(0.1, function()
        soon = nil
        Aim.Refresh()
    end)
end)
