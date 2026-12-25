-- Itsu:UI: mouse bars, started from JarsMouseActionBars
-- tiny copies of picked action slots riding next to the cursor. for healing: see whats
-- ready while staring at raid frames. display only, nothing here takes a click.
-- keyboard mode only. slots saved per character > spec > saved talent loadout

local _, ns = ...

ns.RegisterModule("mouseBars", "Mouse Bars  (keyboard mode)", function()
-- the controller has its own bars, this one is for mouse play
if ns.BarMode() ~= "bars" then return end

local NUM = 12
local GAP = 2
local UI = ns.UI

ns.char.mouseBars = ns.char.mouseBars or {}
local CDB = ns.char.mouseBars
CDB.layouts = CDB.layouts or {}
CDB.style = CDB.style or {}
local S = CDB.style
local DEFAULTS = {
    size = 16,
    perRow = 6,
    x = 20,
    y = -20,
    cdMode = "swipe", -- number, swipe, both, hide
    grey = false,
    count = true,
    pickFrom = "kb",  -- picker shows: kb = Itsu:UI keyboard bars, all = blizz bars 1-8
    showIn = "always", -- always, combat
    hidden = false,    -- flipped by the show / hide key
}
for k, v in pairs(DEFAULTS) do
    if S[k] == nil then S[k] = v end
end
-- rows always split 12 evenly
local PER_ROW = { 1, 2, 3, 4, 6, 12 }
local function SnapPerRow(v)
    local best = 1
    for _, n in ipairs(PER_ROW) do
        if n <= v then best = n end
    end
    return best
end
S.perRow = SnapPerRow(S.perRow)

-------------------------------------------------------------------------------
-- which layout: spec + saved loadout
-------------------------------------------------------------------------------
local cur = { spec = 0, loadout = 0 }
local slots = {}
local RefreshAll, PaintPicker, LayoutPicker
local picker, strip, ghost

local function SpecID()
    local idx = C_SpecializationInfo.GetSpecialization()
    return idx and C_SpecializationInfo.GetSpecializationInfo(idx) or 0
end

local function SpecName()
    local idx = C_SpecializationInfo.GetSpecialization()
    if not idx then return "No spec" end
    local _, name = C_SpecializationInfo.GetSpecializationInfo(idx)
    return name or "No spec"
end

-- 0 = starter build or nothing saved, those share one per spec fallback
local function LoadoutID(spec)
    if spec == 0 or not C_ClassTalents then return 0 end
    if C_ClassTalents.GetStarterBuildActive and C_ClassTalents.GetStarterBuildActive() then return 0 end
    return C_ClassTalents.GetLastSelectedSavedConfigID(spec) or 0
end

local function LoadoutName(id)
    if id == 0 then return "no saved loadout" end
    local info = C_Traits.GetConfigInfo(id)
    return info and info.name or ("loadout " .. id)
end

local function UseLayout(spec, loadout)
    CDB.layouts[spec] = CDB.layouts[spec] or {}
    local bySpec = CDB.layouts[spec]
    if not bySpec[loadout] then
        -- new loadout starts as a copy of the one we came from, so only the odd slot needs changing
        local from = (cur.spec == spec and slots[1] ~= nil and slots) or bySpec[0]
        if not from then
            for _, t in pairs(bySpec) do from = t break end
        end
        bySpec[loadout] = from and CopyTable(from) or {}
    end
    slots = bySpec[loadout]
    for i = 1, NUM do slots[i] = slots[i] or 0 end
    cur.spec, cur.loadout = spec, loadout
end

local function CheckLoadout()
    local spec = SpecID()
    local loadout = LoadoutID(spec)
    if spec == cur.spec and loadout == cur.loadout and slots[1] ~= nil then return end
    UseLayout(spec, loadout)
    RefreshAll()
    if PaintPicker then PaintPicker() end
end

-------------------------------------------------------------------------------
-- the icons
-------------------------------------------------------------------------------
-- remaining cooldown -> 1 ready / 0 cooling. the remaining time can be secret in combat,
-- curves and SetAlpha / SetDesaturation take secrets as is so nothing here reads it
local function StepCurve(atZero, after)
    local c = C_CurveUtil.CreateCurve()
    c:SetType(Enum.LuaCurveType.Step)
    c:AddPoint(0, atZero)
    c:AddPoint(0.05, after)
    return c
end
local readyCurve = StepCurve(1, 0)
local coolCurve = StepCurve(0, 1)

-- 4 thin edges just inside a frame
local function Outline(parent)
    local f = CreateFrame("Frame", nil, parent)
    f:SetAllPoints()
    f.edges = {}
    for i = 1, 4 do
        f.edges[i] = f:CreateTexture(nil, "OVERLAY")
        f.edges[i]:SetColorTexture(1, 1, 1, 1)
    end
    function f:Set(t, r, g, b, a)
        local e = self.edges
        e[1]:ClearAllPoints(); e[1]:SetPoint("TOPLEFT"); e[1]:SetPoint("TOPRIGHT"); e[1]:SetHeight(t)
        e[2]:ClearAllPoints(); e[2]:SetPoint("BOTTOMLEFT"); e[2]:SetPoint("BOTTOMRIGHT"); e[2]:SetHeight(t)
        e[3]:ClearAllPoints(); e[3]:SetPoint("TOPLEFT"); e[3]:SetPoint("BOTTOMLEFT"); e[3]:SetWidth(t)
        e[4]:ClearAllPoints(); e[4]:SetPoint("TOPRIGHT"); e[4]:SetPoint("BOTTOMRIGHT"); e[4]:SetWidth(t)
        for _, x in ipairs(e) do x:SetVertexColor(r, g, b, a) end
    end
    f:Hide()
    return f
end

local holder = CreateFrame("Frame", "ItsuUIMouseBars", UIParent)
holder:SetFrameStrata("TOOLTIP")
holder:SetSize(1, 1)
holder:EnableMouse(false)

-- shown = not hidden by the key, and in combat if it's combat only. the config page
-- shows it anyway so you can see what you're tuning
local inCombat = UnitAffectingCombat("player") and true or false
local UpdateShown

-- show / hide key. override binding, so not in combat
local keyOwner = CreateFrame("Frame")
local toggleBtn = CreateFrame("Button", "ItsuUIMouseBarsToggle", UIParent)
toggleBtn:RegisterForClicks("AnyDown")
toggleBtn:SetScript("OnClick", function()
    S.hidden = not S.hidden
    UpdateShown()
end)
local function BindKey()
    if InCombatLockdown() then return end
    ClearOverrideBindings(keyOwner)
    if S.toggleKey then SetOverrideBindingClick(keyOwner, false, S.toggleKey, "ItsuUIMouseBarsToggle") end
end

-- next key (with any shift / ctrl / alt held) becomes the toggle key, escape keeps the old one
local grab
local function PickKey(done)
    if InCombatLockdown() then return done() end
    if not grab then
        grab = CreateFrame("Frame", nil, UIParent)
        grab:SetAllPoints()
        grab:SetFrameStrata("TOOLTIP")
        grab:EnableKeyboard(true)
        grab:Hide()
        grab:SetScript("OnKeyDown", function(self, key)
            if key:match("^[LR]?SHIFT$") or key:match("^[LR]?CTRL$") or key:match("^[LR]?ALT$") or key:match("^[LR]?META$") then return end
            if key ~= "ESCAPE" then
                S.toggleKey = (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "")
                    .. (IsShiftKeyDown() and "SHIFT-" or "") .. key
                BindKey()
            end
            self:Hide()
        end)
        grab:SetScript("OnHide", function(self) if self.done then self.done() end end)
    end
    grab.done = done
    grab:Show()
end

local icons = {}
for i = 1, NUM do
    local b = CreateFrame("Frame", nil, holder)
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetPoint("TOPLEFT", -1, 1)
    b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    b.edge:SetColorTexture(0, 0, 0, 0.85)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)

    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetAllPoints()
    b.cd:SetDrawEdge(false)
    b.cd:SetDrawBling(false)
    -- "2m" then plain seconds, never "1:31"
    b.cd:SetCountdownAbbrevThreshold(0)
    b.cdText = b.cd:GetCountdownFontString()

    -- count + outline sit over the swipe
    b.over = CreateFrame("Frame", nil, b)
    b.over:SetAllPoints()
    b.over:SetFrameLevel(b.cd:GetFrameLevel() + 2)
    b.count = b.over:CreateFontString(nil, "OVERLAY")
    b.count:SetPoint("CENTER", 1, 0)
    b.count:SetShadowOffset(1, -1)
    b.count:SetShadowColor(0, 0, 0, 1)

    -- pressed / queued: steady white. procs get it too, thicker and gold
    b.ring = Outline(b.over)
    -- local pulse = b.ring:CreateAnimationGroup()
    -- pulse:SetLooping("BOUNCE")
    -- local a = pulse:CreateAnimation("Alpha")
    -- a:SetFromAlpha(1)
    -- a:SetToAlpha(0.3)
    -- a:SetDuration(0.45)
    -- b.pulse = pulse

    -- proc: fat gold halo outside the icon + a flash over it, breathing.
    -- frame level way up so it draws over the neighbours
    b.fx = CreateFrame("Frame", nil, b)
    b.fx:SetAllPoints()
    b.fx:SetFrameLevel(b.over:GetFrameLevel() + 10)
    b.halo = Outline(b.fx)
    for _, e in ipairs(b.halo.edges) do e:SetBlendMode("ADD") end
    b.halo:Show()
    b.wash = b.fx:CreateTexture(nil, "ARTWORK")
    b.wash:SetAllPoints()
    b.wash:SetColorTexture(1, 0.85, 0.3, 0.5)
    b.wash:SetBlendMode("ADD")
    local pulse = b.fx:CreateAnimationGroup()
    pulse:SetLooping("BOUNCE")
    local a = pulse:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(0.35)
    a:SetDuration(0.35)
    local sc = pulse:CreateAnimation("Scale")
    sc:SetScaleFrom(1, 1)
    sc:SetScaleTo(1.15, 1.15)
    sc:SetDuration(0.35)
    b.pulse = pulse
    b.fx:Hide()

    b.slot = 0
    b:Hide()
    icons[i] = b
end

local function Restyle()
    local size, per = S.size, S.perRow
    local font = ns.GetFont()
    local t = math.max(1, math.floor(size / 14 + 0.5))
    local cdNum = S.cdMode == "number" or S.cdMode == "both"
    local cdSwipe = S.cdMode == "swipe" or S.cdMode == "both"
    for i, b in ipairs(icons) do
        b:SetSize(size, size)
        b:ClearAllPoints()
        b:SetPoint("TOPLEFT", holder, "TOPLEFT", ((i - 1) % per) * (size + GAP), -math.floor((i - 1) / per) * (size + GAP))
        b.count:SetFont(font, math.max(7, math.floor(size * 0.7)), "THICKOUTLINE")
        if b.cdText then b.cdText:SetFont(font, math.max(7, math.floor(size * 0.6)), "THICKOUTLINE") end
        b.cd:SetDrawSwipe(cdSwipe)
        b.cd:SetHideCountdownNumbers(not cdNum)
        b.count:SetShown(S.count)
        b.thick = t
        local pad = math.max(3, math.floor(size / 4 + 0.5))
        b.halo:ClearAllPoints()
        b.halo:SetPoint("TOPLEFT", -pad, pad)
        b.halo:SetPoint("BOTTOMRIGHT", pad, -pad)
        b.halo:Set(pad, 1, 0.75, 0.1, 1)
        b.ringKind = nil
    end
    holder:SetSize(per * (size + GAP) - GAP, math.ceil(NUM / per) * (size + GAP) - GAP)
end

local function UpdateCooldown(b)
    if b.slot == 0 or not C_ActionBar.HasAction(b.slot) then
        b.cd:Clear()
        b.dur = nil
        return
    end
    -- gcd left out. a spell with charges has no cooldown here til the last one is gone,
    -- the recharge is its own duration (GetActionChargeDuration) and we skip it on purpose
    b.dur = C_ActionBar.GetActionCooldownDuration(b.slot, true)
    b.cd:SetCooldownFromDurationObject(b.dur)
end

-- same check blizzards own buttons do. pcall in case the id comes back secret
local function UpdateGlow(b)
    b.proc = false
    if b.slot == 0 then return end
    local kind, id = GetActionInfo(b.slot)
    if (kind == "spell" or kind == "macro") and id then
        local ok, on = pcall(function() return C_SpellActivationOverlay.IsSpellOverlayed(id) == true end)
        b.proc = ok and on
    end
end

local function SetRing(b, kind)
    if b.ringKind == kind then return end
    b.ringKind = kind
    b.pulse:Stop()
    b.fx:Hide()
    if kind == "proc" then
        b.ring:Set(b.thick + 1, 1, 0.82, 0.25, 1)
        b.ring:Show()
        b.fx:Show()
        b.pulse:Play()
    elseif kind == "current" then
        b.ring:Set(b.thick, 1, 1, 1, 0.85)
        b.ring:Show()
    else
        b.ring:Hide()
    end
end

-- 10x a second: icon, count, tint, ring, cooldown look
local function Tick(b)
    local slot = b.slot
    if slot == 0 or not C_ActionBar.HasAction(slot) then
        b:Hide()
        return
    end
    local tex = C_ActionBar.GetActionTexture(slot)
    if tex ~= b.tex then
        b.icon:SetTexture(tex)
        b.tex = tex
    end
    b.count:SetText(C_ActionBar.GetActionDisplayCount(slot, 9999))

    local ready = 1
    if b.dur then ready = b.dur:EvaluateRemainingDuration(readyCurve) end
    -- count goes while the timer runs, the 0 would sit right on the countdown
    b.count:SetAlpha(ready)
    if S.cdMode == "hide" then
        b:SetAlpha(ready)
        b.icon:SetDesaturation(0)
    else
        b:SetAlpha(1)
        if S.grey and b.dur then
            b.icon:SetDesaturation(b.dur:EvaluateRemainingDuration(coolCurve))
        else
            b.icon:SetDesaturation(0)
        end
    end

    -- out of range wins, like the old one
    local usable, noMana = C_ActionBar.IsUsableAction(slot)
    local tint
    if C_ActionBar.IsActionInRange(slot) == false then
        tint = "range"
    elseif usable then
        tint = "ok"
    elseif noMana then
        tint = "mana"
    else
        tint = "no"
    end
    if tint ~= b.tint then
        b.tint = tint
        if tint == "range" then
            b.icon:SetVertexColor(1, 0.25, 0.25)
        elseif tint == "mana" then
            b.icon:SetVertexColor(0.5, 0.5, 1)
        elseif tint == "no" then
            b.icon:SetVertexColor(0.4, 0.4, 0.4)
        else
            b.icon:SetVertexColor(1, 1, 1)
        end
    end

    SetRing(b, b.proc and "proc" or (C_ActionBar.IsCurrentAction(slot) and "current") or nil)
    b:Show()
end

UpdateShown = function()
    local want = not S.hidden and (S.showIn ~= "combat" or inCombat or (picker and picker:IsVisible()) or false)
    if want == holder:IsShown() then return end
    holder:SetShown(want)
    if want then
        for _, b in ipairs(icons) do Tick(b) end
    end
end

RefreshAll = function()
    for i, b in ipairs(icons) do
        b.slot = slots[i] or 0
        b.tex = nil
        UpdateCooldown(b)
        UpdateGlow(b)
        Tick(b)
    end
end

-- follow the cursor every frame, the rest on a 0.1s tick
local lastX, lastY, tickT = nil, nil, 0
holder:SetScript("OnUpdate", function(self, elapsed)
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    x = math.floor(x / s + S.x + 0.5)
    y = math.floor(y / s + S.y + 0.5)
    if x ~= lastX or y ~= lastY then
        lastX, lastY = x, y
        self:ClearAllPoints()
        self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", x, y)
    end
    tickT = tickT + elapsed
    if tickT >= 0.1 then
        tickT = 0
        for _, b in ipairs(icons) do Tick(b) end
    end
end)

local cdDirty, glowDirty = false, false
local ev = CreateFrame("Frame")
for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "ACTIVE_PLAYER_SPECIALIZATION_CHANGED", "TRAIT_CONFIG_UPDATED",
    "SELECTED_LOADOUT_CHANGED", "ACTIVE_COMBAT_CONFIG_CHANGED", "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_UPDATE_COOLDOWN",
    "SPELL_UPDATE_COOLDOWN", "SPELL_UPDATE_CHARGES", "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW",
    "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE", "UPDATE_BONUS_ACTIONBAR", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED" }) do
    ev:RegisterEvent(e)
end
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" or event == "PLAYER_REGEN_ENABLED" then
        inCombat = event == "PLAYER_REGEN_DISABLED"
        UpdateShown()
        -- a key picked or cleared right as combat started gets bound now
        if not inCombat then BindKey() end
        return
    end
    if event == "PLAYER_ENTERING_WORLD" then BindKey() end
    if event == "PLAYER_ENTERING_WORLD" or event == "ACTIVE_PLAYER_SPECIALIZATION_CHANGED"
        or event == "TRAIT_CONFIG_UPDATED" or event == "SELECTED_LOADOUT_CHANGED" or event == "ACTIVE_COMBAT_CONFIG_CHANGED" then
        -- the picked loadout settles a frame after these
        C_Timer.After(0, CheckLoadout)
    elseif event == "ACTIONBAR_SLOT_CHANGED" or event == "UPDATE_BONUS_ACTIONBAR" then
        cdDirty, glowDirty = true, true
        -- bar copy follows paging + new spells while its open
        C_Timer.After(0, function()
            if picker and picker:IsVisible() then
                LayoutPicker()
                PaintPicker()
            end
        end)
    elseif event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" or event == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" then
        glowDirty = true
    else
        cdDirty = true
    end
end)
-- bursts of cooldown events, do the work once a frame
ev:SetScript("OnUpdate", function()
    if cdDirty then
        cdDirty = false
        for _, b in ipairs(icons) do UpdateCooldown(b) end
    end
    if glowDirty then
        glowDirty = false
        for _, b in ipairs(icons) do UpdateGlow(b) end
    end
end)

Restyle()
UpdateShown()

-------------------------------------------------------------------------------
-- config: pick slots off a copy of your bars
-------------------------------------------------------------------------------
local PICK_H = 200
local STRIP_TILE = 34
-- blizz bar number -> first slot
local ALL_BARS = { 1, 61, 49, 25, 37, 145, 157, 169 }

local drag, armed

-- the keyboard bars as they sit on screen, in their own units
local function KeyboardTiles()
    local main = _G.JG13_MainFrame
    if not main or not main:GetLeft() then return end
    local list = {}
    local minX, minY, maxX, maxY = math.huge, math.huge, -math.huge, -math.huge
    for i = 1, 24 do
        local btn = _G["JG13_Button" .. i]
        if btn and btn:IsShown() and btn:GetLeft() then
            local x, y, w = btn:GetLeft() - main:GetLeft(), main:GetTop() - btn:GetTop(), btn:GetWidth()
            local key = btn.HotKey and btn.HotKey:GetText()
            if key == RANGE_INDICATOR then key = nil end
            list[#list + 1] = { slot = btn.action or tonumber(btn:GetAttribute("action")) or 0, x = x, y = y, w = w, key = key }
            minX, minY = math.min(minX, x), math.min(minY, y)
            maxX, maxY = math.max(maxX, x + w), math.max(maxY, y + w)
        end
    end
    if #list == 0 then return end
    for _, t in ipairs(list) do
        t.x, t.y = t.x - minX, t.y - minY
    end
    return list, maxX - minX, maxY - minY
end

local function AllTiles()
    local list = {}
    for r, first in ipairs(ALL_BARS) do
        for c = 1, 12 do
            list[#list + 1] = { slot = first + c - 1, x = 16 + (c - 1) * 30, y = (r - 1) * 30, w = 27, row = c == 1 and r }
        end
    end
    return list, 16 + 12 * 30 - 3, 8 * 30 - 3
end

local function TipSlot(owner, slot)
    GameTooltip:SetOwner(owner, "ANCHOR_RIGHT")
    if slot > 0 and C_ActionBar.HasAction(slot) then
        GameTooltip:SetAction(slot)
    else
        GameTooltip:SetText("Empty")
    end
    if slot > 0 then GameTooltip:AddLine("Action slot " .. slot, 0.6, 0.6, 0.64) end
    GameTooltip:Show()
end

local function Changed()
    RefreshAll()
    PaintPicker()
end

local function Drop()
    if not drag then return end
    local target
    for i, t in ipairs(strip.tiles) do
        if t:IsMouseOver() then target = i end
    end
    if drag.from then
        if target then
            slots[drag.from], slots[target] = slots[target], slots[drag.from]
        else
            -- dragged off the strip = gone
            slots[drag.from] = 0
        end
    elseif target then
        slots[target] = drag.slot
    end
    drag = nil
    ghost:Hide()
    Changed()
end

local function StartDrag(info, tex)
    drag = info
    ghost.icon:SetTexture(tex or 134400)
    ghost:Show()
end

local function NewTile(parent)
    local t = CreateFrame("Button", nil, parent)
    t:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    t:RegisterForDrag("LeftButton")
    t.edge = t:CreateTexture(nil, "BACKGROUND")
    t.edge:SetPoint("TOPLEFT", -1, 1)
    t.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    t.edge:SetColorTexture(0, 0, 0, 0.6)
    t.fill = t:CreateTexture(nil, "BORDER")
    t.fill:SetAllPoints()
    t.fill:SetColorTexture(1, 1, 1, 0.05)
    t.icon = t:CreateTexture(nil, "ARTWORK")
    t.icon:SetAllPoints()
    t.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    t.key = t:CreateFontString(nil, "OVERLAY")
    t.key:SetPoint("TOPRIGHT", -1, -1)
    t.key:SetTextColor(0.85, 0.85, 0.88)
    t.ring = Outline(t)
    t:SetScript("OnLeave", function() GameTooltip:Hide() end)
    t:SetScript("OnDragStop", Drop)
    return t
end

local function PaintTile(t, slot)
    local tex = slot > 0 and C_ActionBar.HasAction(slot) and C_ActionBar.GetActionTexture(slot)
    t.icon:SetTexture(tex or nil)
    t.icon:SetShown(tex and true or false)
end

-- mouse slots in their rows: row number over each group, orange bar between rows
local function LayoutStrip()
    if not strip then return end
    local per = S.perRow
    local groups = NUM / per
    local div = groups - 1
    local size = math.min(STRIP_TILE, math.floor((strip:GetWidth() - (NUM - 1 - div) * 6 - div * 14) / NUM))
    local x = 0
    for i, t in ipairs(strip.tiles) do
        local g = math.floor((i - 1) / per) + 1
        local first = (i - 1) % per == 0
        if i > 1 then
            if first then
                local bar = strip.bars[g - 1]
                bar:ClearAllPoints()
                bar:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", x + 6, 2)
                bar:SetSize(2, size + 4)
                bar:Show()
                x = x + 14
            else
                x = x + 6
            end
        end
        t:SetSize(size, size)
        t:ClearAllPoints()
        t:SetPoint("BOTTOMLEFT", strip, "BOTTOMLEFT", x, 4)
        if first then
            local lbl = strip.labels[g]
            lbl:SetText(g == 1 and "Row 1" or g)
            lbl:ClearAllPoints()
            lbl:SetPoint("BOTTOMLEFT", t, "TOPLEFT", 0, 4)
            lbl:Show()
        end
        x = x + size
    end
    for g = groups + 1, NUM do strip.labels[g]:Hide() end
    for k = groups, NUM - 1 do strip.bars[k]:Hide() end
end

-- bar copy at the top
LayoutPicker = function()
    local list, w, h
    if S.pickFrom == "kb" then list, w, h = KeyboardTiles() end
    local all = not list
    if all then list, w, h = AllTiles() end
    picker.missing:SetShown(all and S.pickFrom == "kb")
    local box = picker:GetWidth()
    local top = all and S.pickFrom == "kb" and 18 or 0
    local scale = math.min(box / w, (PICK_H - top) / h, 1.4)
    local offX = (box - w * scale) / 2
    for i, info in ipairs(list) do
        local t = picker.tiles[i]
        if not t then
            t = NewTile(picker)
            t:SetScript("OnEnter", function(self) TipSlot(self, self.slot) end)
            t:SetScript("OnClick", function(self, button)
                if button ~= "LeftButton" then return end
                armed = armed ~= self.slot and self.slot or nil
                PaintPicker()
            end)
            t:SetScript("OnDragStart", function(self) StartDrag({ slot = self.slot }, self.icon:GetTexture()) end)
            picker.tiles[i] = t
        end
        local size = info.w * scale
        t.slot = info.slot
        t:SetSize(size, size)
        t:ClearAllPoints()
        t:SetPoint("TOPLEFT", picker, "TOPLEFT", offX + info.x * scale, -(top + info.y * scale))
        t.key:SetFont(ns.GetFont(), math.max(7, math.floor(size * 0.22)), "OUTLINE")
        t.key:SetText(info.key or "")
        t:Show()
        local lbl = picker.rows[info.row or 0]
        if info.row then
            if not lbl then
                lbl = picker:CreateFontString(nil, "OVERLAY")
                lbl:SetFont(ns.GetFont(), 11, "")
                lbl:SetTextColor(unpack(UI.textDim))
                picker.rows[info.row] = lbl
            end
            lbl:SetText(info.row)
            lbl:ClearAllPoints()
            lbl:SetPoint("RIGHT", t, "LEFT", -6, 0)
            lbl:Show()
        end
    end
    for i = #list + 1, #picker.tiles do picker.tiles[i]:Hide() end
    if not all then
        for _, lbl in pairs(picker.rows) do lbl:Hide() end
    end
end

PaintPicker = function()
    if not picker or not picker:IsVisible() then return end
    local used = {}
    for i = 1, NUM do used[slots[i] or 0] = true end
    for _, t in ipairs(picker.tiles) do
        if t:IsShown() then
            PaintTile(t, t.slot)
            if t.slot == armed then
                t.ring:Set(2, 1, 0.6, 0.18, 1)
                t.ring:Show()
            elseif used[t.slot] then
                t.ring:Set(1, 1, 0.6, 0.18, 0.55)
                t.ring:Show()
            else
                t.ring:Hide()
            end
        end
    end
    for i, t in ipairs(strip.tiles) do
        PaintTile(t, slots[i] or 0)
        t.ring:SetShown(armed ~= nil)
    end
    if picker.title then picker.title:SetText(SpecName() .. ":  " .. LoadoutName(cur.loadout)) end
end

local function Look(key, after)
    return function() return S[key] end,
        function(v)
            S[key] = v
            if after then after() end
            Restyle()
            RefreshAll()
        end
end

ns.RegisterPanel(20.4, "Mouse Bars", function(b)
    b:Text("Small copies of action slots that follow your mouse. Made for healing on raid frames.")
    b:Text("Display only. Off in controller mode.")

    b:Header("Slots")
    local title = b:Text("")
    title.label:SetTextColor(unpack(UI.accent))
    b:Toggle("Pick from", { { "Keyboard bars", "kb" }, { "Bars 1-8", "all" } },
        function() return S.pickFrom end,
        function(v)
            S.pickFrom = v
            armed = nil
            LayoutPicker()
            PaintPicker()
        end)

    picker = b:Custom(PICK_H + 8)
    picker.tiles, picker.rows = {}, {}
    picker.title = title.label
    picker.missing = picker:CreateFontString(nil, "OVERLAY")
    picker.missing:SetFont(ns.GetFont(), 11, "")
    picker.missing:SetTextColor(unpack(UI.textDim))
    picker.missing:SetPoint("TOPLEFT", 0, 0)
    picker.missing:SetText("Keyboard bars are off, showing Blizzard bars 1-8 by slot instead.")
    picker.missing:Hide()
    picker:SetScript("OnShow", function()
        LayoutPicker()
        PaintPicker()
        UpdateShown()
    end)
    picker:SetScript("OnHide", function()
        armed = nil
        UpdateShown()
    end)

    -- b:Text("On your mouse, left to right:")
    b:Text("On your mouse:")
    strip = b:Custom(STRIP_TILE + 26)
    strip.tiles, strip.labels, strip.bars = {}, {}, {}
    for i = 1, NUM do
        local lbl = strip:CreateFontString(nil, "OVERLAY")
        lbl:SetFont(ns.GetFont(), 11, "")
        lbl:SetTextColor(unpack(UI.textDim))
        strip.labels[i] = lbl
        if i < NUM then
            local bar = strip:CreateTexture(nil, "ARTWORK")
            bar:SetColorTexture(1, 0.55, 0, 1)
            strip.bars[i] = bar
        end
        local t = NewTile(strip)
        t.ring:Set(1, 1, 0.6, 0.18, 0.7)
        t:SetScript("OnEnter", function(self) TipSlot(self, slots[i] or 0) end)
        t:SetScript("OnClick", function(_, button)
            if button == "RightButton" then
                slots[i] = 0
            elseif armed then
                slots[i] = armed
                armed = nil
            end
            Changed()
        end)
        t:SetScript("OnDragStart", function(self)
            if (slots[i] or 0) > 0 then StartDrag({ from = i }, self.icon:GetTexture()) end
        end)
        strip.tiles[i] = t
    end
    strip:SetScript("OnShow", LayoutStrip)
    b:Note("Drag an icon onto a mouse slot, or click it then click a mouse slot. Drag between mouse slots to swap them. Right-click one, or drag it off, to clear it. Saved per spec and talent loadout, a new loadout starts as a copy of the last one.")
    b:Buttons({ { "Clear all", function()
        for i = 1, NUM do slots[i] = 0 end
        Changed()
    end, 120 } })

    b:Header("Show")
    b:Toggle("Show", { { "Always", "always" }, { "In combat", "combat" } },
        function() return S.showIn end,
        function(v)
            S.showIn = v
            UpdateShown()
        end)
    local function KeyText() return S.toggleKey and GetBindingText(S.toggleKey) or "No key set" end
    b:Text("Show / hide key", UI.text)
    local keyRow
    keyRow = b:Buttons({
        { KeyText(), function()
            keyRow.pick.label:SetText("Press a key...")
            PickKey(function() keyRow.pick.label:SetText(KeyText()) end)
        end, 200, key = "pick" },
        { "Clear key", function()
            if InCombatLockdown() then return end
            S.toggleKey = nil
            S.hidden = false
            BindKey()
            UpdateShown()
            keyRow.pick.label:SetText(KeyText())
        end, 120 },
    })
    b:OnRefresh(function() keyRow.pick.label:SetText(KeyText()) end)
    keyRow:HookScript("OnHide", function() if grab then grab:Hide() end end)
    b:Note("Click the key button, then press the key you want, Shift / Ctrl / Alt combos work. Esc keeps the old one. The key flips the bars off and on and it sticks through a reload. In combat only, the key still hides them in combat. They show while this page is open either way.")

    b:Header("Look")
    b:Slider("Icon size", 10, 48, 1, Look("size"))
    -- b:Slider("Icons per row", 1, 12, 1, Look("perRow"))
    b:Slider("Icons per row", 1, #PER_ROW, 1,
        function()
            for i, n in ipairs(PER_ROW) do
                if n == S.perRow then return i end
            end
            return 1
        end,
        function(i)
            S.perRow = PER_ROW[i]
            Restyle()
            RefreshAll()
            LayoutStrip()
        end,
        function(i) return tostring(PER_ROW[i]) end)
    b:Slider("Offset from cursor, X", -100, 100, 1, Look("x"))
    b:Slider("Offset from cursor, Y", -100, 100, 1, Look("y"))
    b:Check("Show charges / stack count", Look("count"))

    b:Header("Cooldown")
    b:Toggle("On cooldown", { { "Number", "number" }, { "Swipe", "swipe" }, { "Both", "both" }, { "Hide", "hide" } }, Look("cdMode"))
    b:Check("Grey out while cooling down", Look("grey"))
    b:Note("Number counts down as 2m, then 59, 58 ... Hide takes the icon away until it's ready, its spot stays empty. A spell with charges only cools down once the last charge is used.")
end, "Action Bars")

-- the drag icon under the cursor
ghost = CreateFrame("Frame", nil, UIParent)
ghost:SetFrameStrata("TOOLTIP")
ghost:SetSize(30, 30)
ghost:EnableMouse(false)
ghost.icon = ghost:CreateTexture(nil, "ARTWORK")
ghost.icon:SetAllPoints()
ghost.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
ghost:SetAlpha(0.85)
ghost:Hide()
ghost:SetScript("OnUpdate", function(self)
    local x, y = GetCursorPosition()
    local s = UIParent:GetEffectiveScale()
    self:ClearAllPoints()
    self:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x / s, y / s)
end)

end)
