-- Itsu:UI: prog auras, rebuilt from JarsEasyTracker
-- homemade auras for stuff the game wont tell you about. count stacks off your own
-- casts, show a buff thru blizzards aura container, or track a cooldown. icon or bar.
-- timers are duration objects so the game ticks the text + bars, no OnUpdate in here.
-- this is the engine, the settings window is ProgAuras/Window.lua

local _, ns = ...

ns.RegisterModule("progAuras", "Prog Auras", function()

local IsSecret = issecretvalue or function() return false end

ns.char.progAuras = ns.char.progAuras or {}
local DB = ns.char.progAuras
DB.elements = DB.elements or {}
DB.groups = DB.groups or {}
DB.nextId = DB.nextId or 1
DB.nextGroupId = DB.nextGroupId or 1

-------------------------------------------------------------------------------
-- constants
-------------------------------------------------------------------------------
-- fixed order, the old dropdown went thru pairs() and shuffled
local TRIGGERS = {
    { "Spell casts", "spellcast" },
    { "Buff / debuff", "aura" },
    { "Cooldown", "cooldown" },
}

local CLASSES = {
    { "DEATHKNIGHT", "Death Knight", 6 }, { "DEMONHUNTER", "Demon Hunter", 12 }, { "DRUID", "Druid", 11 },
    { "EVOKER", "Evoker", 13 }, { "HUNTER", "Hunter", 3 }, { "MAGE", "Mage", 8 }, { "MONK", "Monk", 10 },
    { "PALADIN", "Paladin", 2 }, { "PRIEST", "Priest", 5 }, { "ROGUE", "Rogue", 4 },
    { "SHAMAN", "Shaman", 7 }, { "WARLOCK", "Warlock", 9 }, { "WARRIOR", "Warrior", 1 },
}

local INSTANCES = {
    { "none", "Open world" }, { "party", "Dungeon" }, { "raid", "Raid" },
    { "arena", "Arena" }, { "pvp", "Battleground" },
}

-- key, label, point, relPoint (nil = inside), x, y
local SPOTS = {
    { "CENTER", "Center", "CENTER", nil, 0, 0 },
    { "BOTTOM", "Bottom", "BOTTOM", nil, 0, 2 },
    { "TOP", "Top", "TOP", nil, 0, -2 },
    { "ABOVE", "Above", "BOTTOM", "TOP", 0, 2 },
    { "BELOW", "Below", "TOP", "BOTTOM", 0, -2 },
    { "LEFT", "Left side", "RIGHT", "LEFT", -2, 0 },
    { "RIGHT", "Right side", "LEFT", "RIGHT", 2, 0 },
}

local DEFAULT_ELEMENT = {
    name = "New tracker",
    enabled = true,
    elementType = "icon",
    positioning = "independent",
    position = { point = "CENTER", x = 0, y = 0 },
    groupOrder = 0,
    iconSize = 48,
    iconAlpha = 1,
    showStacks = true,
    showTimer = true,
    stackFontSize = 28,
    timerFontSize = 14,
    stackPosition = "CENTER",
    timerPosition = "BOTTOM",
    desaturateInactive = true,
    showGlow = false,
    glowStyle = "glow",
    barWidth = 150,
    barHeight = 20,
    barColor = { r = 1, g = 0.55, b = 0 },
    barBgColor = { r = 0, g = 0, b = 0, a = 0.5 },
    showBarText = true,
    showBarTimer = true,
    barInverse = false,
    barFontSize = 12,
    triggerType = "spellcast",
    spellcast = { addRules = {}, clearRules = {}, maxStacks = 4, duration = 20, leaveCombat = false },
    aura = { spellId = 0, unit = "player" },
    cooldown = { spellId = 0, extraSpellIds = {}, cooldown = 0, stacks = 0, resetId = 0, reductions = {}, haste = false, alwaysShow = false },
    loadConditions = {},
}

local DEFAULT_GROUP = {
    name = "Group",
    enabled = true,     -- off hides every member
    position = { point = "CENTER", x = 0, y = -120 },
    layout = "horizontal",
    spacing = 4,
    loadConditions = {}, -- class / spec / talent only, on top of each member's own
}

-------------------------------------------------------------------------------
-- data helpers
-------------------------------------------------------------------------------
local function MergeDefaults(dst, src)
    for k, v in pairs(src) do
        if dst[k] == nil then
            dst[k] = type(v) == "table" and CopyTable(v) or v
        elseif type(v) == "table" and type(dst[k]) == "table" then
            MergeDefaults(dst[k], v)
        end
    end
end

local function FindEl(id)
    for i, el in ipairs(DB.elements) do
        if el.id == id then return el, i end
    end
end

local function FindGroup(id)
    for i, g in ipairs(DB.groups) do
        if g.id == id then return g, i end
    end
end

-- old jet data: leave combat was a fake clear rule
local function Fix(el)
    MergeDefaults(el, DEFAULT_ELEMENT)
    local keep = {}
    for _, r in ipairs(el.spellcast.clearRules) do
        if r.type == "leaveCombat" then el.spellcast.leaveCombat = true else keep[#keep + 1] = r end
    end
    el.spellcast.clearRules = keep
    if el.positioning == "grouped" and not FindGroup(el.groupId) then el.positioning = "independent" end
end

for _, g in ipairs(DB.groups) do MergeDefaults(g, DEFAULT_GROUP) end
for _, el in ipairs(DB.elements) do Fix(el) end
if not FindEl(DB.sel) then DB.sel = DB.elements[1] and DB.elements[1].id end

-- shared with the window file, filled in at the bottom. Redraw gets swapped for the real one
local pa = { Redraw = function() end }

local function SpellName(id)
    return id and id > 0 and C_Spell.GetSpellName(id) or nil
end

local function SpellIcon(id)
    return id and id > 0 and C_Spell.GetSpellTexture(id) or nil
end

local function MaxCharges(el)
    local n = el.cooldown.stacks or 0
    return n > 0 and n or 1
end

local function Tex(el)
    return el.barTexture and ns.LSM:Fetch("statusbar", el.barTexture) or ns.GetTexture()
end

-------------------------------------------------------------------------------
-- load conditions
-------------------------------------------------------------------------------
local function ClassSpecTalent(lc)
    if lc.class and select(2, UnitClass("player")) ~= lc.class then return false end
    if lc.specIndex and C_SpecializationInfo.GetSpecialization() ~= lc.specIndex then return false end
    if lc.talentSpellId and lc.talentSpellId > 0 and not C_SpellBook.IsSpellKnown(lc.talentSpellId) then return false end
    return true
end

local function ShouldLoad(el)
    if not el.enabled then return false end
    local lc = el.loadConditions
    -- if lc.class and select(2, UnitClass("player")) ~= lc.class then return false end
    -- if lc.specIndex and C_SpecializationInfo.GetSpecialization() ~= lc.specIndex then return false end
    -- if lc.talentSpellId and lc.talentSpellId > 0 and not C_SpellBook.IsSpellKnown(lc.talentSpellId) then return false end
    if not ClassSpecTalent(lc) then return false end
    -- the group has to pass too
    if el.positioning == "grouped" then
        local g = FindGroup(el.groupId)
        -- if g and g.loadConditions and not ClassSpecTalent(g.loadConditions) then return false end
        if g and (not g.enabled or (g.loadConditions and not ClassSpecTalent(g.loadConditions))) then return false end
    end
    -- if lc.inCombat ~= nil and (UnitAffectingCombat("player") and true or false) ~= lc.inCombat then return false end
    -- unlocked skips the combat check so combat only auras (and their groups) can still be dragged
    if lc.inCombat ~= nil and not ns.db.general.unlocked
        and (UnitAffectingCombat("player") and true or false) ~= lc.inCombat then return false end
    if lc.inGroup == "solo" and IsInGroup() then return false end
    if lc.inGroup == "group" and (not IsInGroup() or IsInRaid()) then return false end
    if lc.inGroup == "raid" and not IsInRaid() then return false end
    if lc.instanceType and select(2, GetInstanceInfo()) ~= lc.instanceType then return false end
    if lc.playerName and lc.playerName ~= "" and UnitName("player") ~= lc.playerName then return false end
    return true
end

-------------------------------------------------------------------------------
-- state + the cast index
-------------------------------------------------------------------------------
local frames, pools, states, groupFrames = {}, {}, {}, {}
local castIndex, auraEls = {}, {}
local lastHaste = 0
local Draw, LayoutGroups

local function State(el)
    local s = states[el.id]
    if not s then
        s = { stacks = 0, start = 0, duration = 0, expires = 0, active = false, timers = {}, cdStacks = MaxCharges(el) }
        states[el.id] = s
    end
    return s
end

local function ResetState(el)
    local s = states[el.id]
    if s and s.timer then s.timer:Cancel() end
    states[el.id] = nil
end

-- one entry per element per spell. spenders win when a spell is both
local function Hit(id, el)
    if not id or id <= 0 then return end
    local list = castIndex[id]
    if not list then
        list = {}
        castIndex[id] = list
    end
    for _, h in ipairs(list) do
        if h.el == el then return h end
    end
    local h = { el = el }
    list[#list + 1] = h
    return h
end

local function RebuildIndex()
    wipe(castIndex)
    wipe(auraEls)
    for _, el in ipairs(DB.elements) do
        if el.enabled then
            local t = el.triggerType
            if t == "spellcast" then
                for _, r in ipairs(el.spellcast.clearRules) do
                    local h = Hit(r.spellId, el)
                    if h and not h.clear then h.clear = r end
                end
                for _, r in ipairs(el.spellcast.addRules) do
                    local h = Hit(r.spellId, el)
                    if h and not h.add then h.add = r end
                end
            elseif t == "cooldown" then
                local cd = el.cooldown
                local h = Hit(cd.spellId, el)
                if h then h.cast = true end
                for _, id in ipairs(cd.extraSpellIds) do
                    h = Hit(id, el)
                    if h then h.cast = true end
                end
                h = Hit(cd.resetId, el)
                if h then h.reset = true end
                for _, r in ipairs(cd.reductions) do
                    h = Hit(r.spellId, el)
                    if h then h.cut = (h.cut or 0) + (r.amount or 0) end
                end
            elseif t == "aura" and el.aura.unit == "player" then
                auraEls[#auraEls + 1] = el
            end
        end
    end
end

-- fires when a spellcast runs out or a manual cooldown timer ends
local function Schedule(el, st, at)
    if st.timer then
        st.timer:Cancel()
        st.timer = nil
    end
    if at and at > 0 then
        st.timer = C_Timer.NewTimer(math.max(0.01, at - GetTime()), function()
            st.timer = nil
            if el.triggerType == "spellcast" then
                st.stacks, st.start, st.duration, st.expires, st.active = 0, 0, 0, 0, false
            else
                local now, max, t, n = GetTime(), MaxCharges(el), st.timers, 0
                -- prune in place
                for i = 1, #t do
                    if t[i].stop > now + 0.01 then
                        n = n + 1
                        t[n] = t[i]
                    else
                        st.cdStacks = math.min(st.cdStacks + 1, max)
                    end
                end
                for i = #t, n + 1, -1 do t[i] = nil end
                Schedule(el, st, t[1] and t[1].stop)
            end
            Draw(el)
        end)
    end
end

local function SpellcastHit(el, st, h, now)
    local sc = el.spellcast
    local stacks, expires = st.stacks, st.expires
    if h.clear then
        local n = h.clear.stacks or 0
        st.stacks = n > 0 and math.max(0, st.stacks - n) or 0
        if st.stacks == 0 then
            st.start, st.duration, st.expires, st.active = 0, 0, 0, false
        elseif h.clear.refresh and sc.duration > 0 then
            st.start, st.duration, st.expires = now, sc.duration, now + sc.duration
        end
    elseif h.add then
        st.stacks = math.min(st.stacks + (h.add.stacks or 1), sc.maxStacks)
        st.active = true
        if sc.duration > 0 then
            st.start, st.duration, st.expires = now, sc.duration, now + sc.duration
        end
    end
    if st.stacks == stacks and st.expires == expires then return false end
    Schedule(el, st, st.expires)
    return true
end

local function CooldownHit(el, st, h, now)
    local cd = el.cooldown
    if h.cast then
        if st.cdStacks > 0 then st.cdStacks = st.cdStacks - 1 end
        local len = cd.cooldown or 0
        if cd.haste and len > 0 then
            -- haste goes secret in combat, use the last one we saw
            local haste = UnitSpellHaste("player")
            if IsSecret(haste) then haste = lastHaste else lastHaste = haste end
            len = len / (1 + haste / 100)
        end
        if len > 0 then
            local last = st.timers[#st.timers]
            local start = last and last.stop or now
            st.timers[#st.timers + 1] = { start = start, stop = start + len }
        end
    end
    if h.reset then
        st.cdStacks = MaxCharges(el)
        wipe(st.timers)
    end
    if h.cut and h.cut > 0 then
        for _, t in ipairs(st.timers) do t.stop = math.max(now, t.stop - h.cut) end
    end
    Schedule(el, st, st.timers[1] and st.timers[1].stop)
end

local function OnCast(spellId)
    if IsSecret(spellId) then return end
    local hits = castIndex[spellId]
    if not hits then return end
    local now = GetTime()
    for _, h in ipairs(hits) do
        local el = h.el
        local f = frames[el.id]
        if f and f.loaded then
            local st = State(el)
            if el.triggerType == "spellcast" then
                if SpellcastHit(el, st, h, now) then Draw(el) end
            elseif not f.apiSpell then
                -- game cooldown mode needs none of this, the events cover it
                CooldownHit(el, st, h, now)
                Draw(el)
            end
        end
    end
end

-------------------------------------------------------------------------------
-- aura container: blizzard draws the aura, we never see it. the spell filter only
-- works for buffs on friends + debuffs on enemies, so target gets 2 slots
-------------------------------------------------------------------------------
local containerOK
local function CanUseContainer()
    if containerOK == nil then
        if InCombatLockdown() then return false end
        local ok, probe = pcall(CreateFrame, "AuraContainer", nil, UIParent, "CustomAuraContainerTemplate")
        containerOK = (ok and probe) and true or false
        if containerOK then probe:Hide() end
    end
    return containerOK
end

local function AurasSecret()
    return C_Secrets and C_Secrets.ShouldAurasBeSecret and C_Secrets.ShouldAurasBeSecret() or false
end

-- lua path, only player auras that arent secret. returns true when something changed
local function ReadAura(el, st)
    local was, stacks, expires = st.active, st.stacks, st.expires
    st.active, st.stacks, st.start, st.duration, st.expires = false, 0, 0, 0, 0
    local id = el.aura.spellId or 0
    if id > 0 and el.aura.unit == "player"
        and not (C_Secrets and C_Secrets.ShouldSpellAuraBeSecret and C_Secrets.ShouldSpellAuraBeSecret(id)) then
        local a = C_UnitAuras.GetPlayerAuraBySpellID(id)
        -- secret check first, even `not a` errors on a secret
        if not IsSecret(a) and a and not IsSecret(a.expirationTime) and not IsSecret(a.applications)
            and not (containerOK and not a.isHarmful) then
            st.active = true
            st.stacks = a.applications or 0
            st.duration = a.duration or 0
            st.expires = a.expirationTime or 0
            st.start = st.expires - st.duration
        end
    end
    return st.active ~= was or st.stacks ~= stacks or st.expires ~= expires
end

local HOSTS = { { "help", "HELPFUL" }, { "harm", "HARMFUL" } }

local function HostWanted(el, key)
    return el.aura.unit ~= "player" or key == "help"
end

local function PlaceText(fs, anchor, key)
    local spot = SPOTS[1]
    for _, s in ipairs(SPOTS) do
        if s[1] == key then spot = s end
    end
    fs:ClearAllPoints()
    fs:SetPoint(spot[3], anchor, spot[4] or spot[3], spot[5], spot[6])
end

local function BuildHostButton(host, f, button)
    button:EnableMouse(false)
    button:ClearAllPoints()
    button:SetAllPoints(host.container)
    if f.isBar then
        host.bg = button:CreateTexture(nil, "BACKGROUND")
        host.bg:SetAllPoints()
        host.bar = CreateFrame("StatusBar", nil, button)
        host.bar:SetAllPoints()
        host.bar:SetMinMaxValues(0, 1)
        host.label = host.bar:CreateFontString(nil, "OVERLAY")
        host.label:SetPoint("LEFT", 4, 0)
        host.count = host.bar:CreateFontString(nil, "OVERLAY")
        host.count:SetPoint("LEFT", host.label, "RIGHT", 3, 0)
        host.timer = host.bar:CreateFontString(nil, "OVERLAY")
        host.timer:SetPoint("RIGHT", -4, 0)
        button:SetDurationBar(host.bar, { direction = Enum.StatusBarTimerDirection.RemainingTime })
    else
        host.icon = button:CreateTexture(nil, "ARTWORK")
        host.icon:SetAllPoints()
        host.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        local top = CreateFrame("Frame", nil, button)
        top:SetAllPoints()
        top:SetFrameLevel(button:GetFrameLevel() + 2)
        host.glow = top:CreateTexture(nil, "OVERLAY", nil, 6)
        host.glow:SetTexture("Interface\\SpellActivationOverlay\\IconAlert")
        host.glow:SetTexCoord(0.0078125, 0.5078125, 0.27734375, 0.52734375)
        host.glow:SetBlendMode("ADD")
        host.glowBorder = top:CreateTexture(nil, "OVERLAY", nil, 6)
        host.glowBorder:SetPoint("TOPLEFT", -3, 3)
        host.glowBorder:SetPoint("BOTTOMRIGHT", 3, -3)
        host.glowBorder:SetColorTexture(1, 0.82, 0, 0.6)
        host.count = top:CreateFontString(nil, "OVERLAY")
        host.timer = top:CreateFontString(nil, "OVERLAY")
        host.timer:SetTextColor(1, 0.85, 0.3)
    end
    button:SetApplicationCount(host.count, {})
    button:SetDurationText(host.timer, {})
    host.built = true
end

-- styling only goes thru while auras arent secret, otherwise it waits for combat to end
local function StyleHost(host, f, el)
    if AurasSecret() then
        host.dirty = true
        return
    end
    host.dirty = false
    local id = el.aura.spellId or 0
    if host.spellId ~= id then
        host.container:SetAuraSlotCandidateFilters("pa", { includeSpellIDs = { [id] = true } })
        host.spellId = id
    end
    if host.container:GetUnit() ~= el.aura.unit then host.container:SetUnit(el.aura.unit) end
    if not host.built then return end
    local font = ns.GetFont()
    if f.isBar then
        host.bar:SetStatusBarTexture(Tex(el))
        host.bar:SetStatusBarColor(el.barColor.r, el.barColor.g, el.barColor.b)
        host.bar:SetReverseFill(el.barInverse)
        local c = el.barBgColor
        host.bg:SetColorTexture(c.r, c.g, c.b, c.a or 0.5)
        for _, fs in ipairs({ host.label, host.count, host.timer }) do fs:SetFont(font, el.barFontSize, "OUTLINE") end
        host.label:SetText(el.name)
        host.label:SetShown(el.showBarText)
        host.count:SetShown(el.showBarText)
        host.timer:SetShown(el.showBarTimer)
    else
        host.icon:SetTexture(f.icon:GetTexture() or 134400)
        host.count:SetFont(font, el.stackFontSize, "OUTLINE")
        host.timer:SetFont(font, el.timerFontSize, "OUTLINE")
        PlaceText(host.count, host.icon, el.stackPosition)
        PlaceText(host.timer, host.icon, el.timerPosition)
        host.count:SetShown(el.showStacks)
        host.timer:SetShown(el.showTimer)
        local pad = math.max(10, el.iconSize * 0.25)
        host.glow:ClearAllPoints()
        host.glow:SetPoint("TOPLEFT", host.icon, "TOPLEFT", -pad, pad)
        host.glow:SetPoint("BOTTOMRIGHT", host.icon, "BOTTOMRIGHT", pad, -pad)
        -- cant run the anims in combat so every glow is a static one here
        host.glow:SetShown(el.showGlow and el.glowStyle ~= "border")
        host.glowBorder:SetShown(el.showGlow and el.glowStyle == "border")
    end
end

local Setup
local function EnsureHosts(f, el)
    if (el.aura.spellId or 0) == 0 or not CanUseContainer() then return end
    f.hosts = f.hosts or {}
    for _, def in ipairs(HOSTS) do
        local key = def[1]
        if HostWanted(el, key) and not f.hosts[key] then
            if InCombatLockdown() then
                ns.RunWhenSafe("progAuraHosts" .. el.id, function() Setup(el) end)
                return
            end
            local c = CreateFrame("AuraContainer", nil, f, "CustomAuraContainerTemplate")
            c:SetAllPoints(f)
            c:SetFrameLevel(f:GetFrameLevel() + 10)
            c:SetUnit(el.aura.unit)
            local host = { container = c, spellId = el.aura.spellId }
            c:AddAuraSlot("pa", def[2], {
                candidateFilters = { includeSpellIDs = { [el.aura.spellId] = true } },
                initializeFrame = function(button)
                    BuildHostButton(host, f, button)
                    StyleHost(host, f, f.el)
                end,
            })
            f.hosts[key] = host
        end
    end
end

-- show the container that fits the unit, plain show/hide so its fine in combat
local function HostVisibility(f, el)
    if not f.hosts then return end
    local isAura = el.triggerType == "aura" and (el.aura.spellId or 0) > 0
    local unit = el.aura.unit
    local assist
    if isAura and unit ~= "player" and UnitExists(unit) then
        assist = UnitCanAssist("player", unit)
        if IsSecret(assist) then assist = nil end
    end
    for key, host in pairs(f.hosts) do
        local show = false
        if isAura and HostWanted(el, key) then
            if unit == "player" then
                show = true
            elseif assist ~= nil then
                show = (key == "help") == (assist == true)
            end
        end
        host.container:SetShown(show)
    end
end

local function Hosted(f, el)
    return f.hosts ~= nil and next(f.hosts) ~= nil and el.triggerType == "aura" and (el.aura.spellId or 0) > 0
end

-------------------------------------------------------------------------------
-- timers: duration objects, the game ticks the text and the bars
-------------------------------------------------------------------------------
local secFmt
local function NewTimerText(fs)
    if secFmt == nil then
        local ok, fmt = pcall(function()
            local x = C_StringUtil.CreateSecondsFormatter()
            x:SetDefaultAbbreviation(Enum.SecondsFormatterAbbreviation.OneLetter)
            x:SetDesiredUnitCount(1)
            x:SetMillisecondsThreshold(3)
            x:SetStripIntervalWhitespace(Enum.SecondsFormatterIntervalWhitespace.Strip)
            return x
        end)
        secFmt = ok and fmt or false
    end
    if not secFmt then return nil end
    local ok, b = pcall(function()
        local x = C_DurationUtil.CreateDurationTextBinding()
        x:SetFormatter(secFmt)
        x:SetFontString(fs)
        x:SetZeroDurationText("")
        x:SetExpiredText("")
        return x
    end)
    return ok and b or nil
end

-- dur = nil turns it off
local function Timer(f, dur)
    if not f.binding then
        if not dur then f.time:SetText("") end
        return
    end
    if dur then
        f.binding:SetDuration(dur)
        f.binding:SetEnabled(true)
    else
        f.binding:SetEnabled(false)
        f.time:SetText("")
    end
end

-- each frame keeps one duration object for manual timers
local function Dur(f, start, len)
    f.dur = f.dur or C_DurationUtil.CreateDuration()
    f.dur:SetTimeFromStart(start, len)
    return f.dur
end

-- game cooldown mode: refresh when the swipe runs out, events do the rest
local function Watch(f, dur)
    if dur then
        f.done:SetCooldownFromDurationObject(dur)
        f.done:Show()
    else
        f.done:Clear()
        f.done:Hide()
    end
end

-------------------------------------------------------------------------------
-- display frames, one per element per type, built once and reused
-------------------------------------------------------------------------------
local function SaveDrag(frame, pos)
    frame:StopMovingOrSizing()
    -- keep it as an offset from screen center, the X/Y sliders read that
    local cx, cy = frame:GetCenter()
    local ux, uy = UIParent:GetCenter()
    pos.point, pos.x, pos.y = "CENTER", math.floor(cx - ux + 0.5), math.floor(cy - uy + 0.5)
    frame:ClearAllPoints()
    frame:SetPoint("CENTER", UIParent, "CENTER", pos.x, pos.y)
    pa.Redraw()
end

local function BaseFrame()
    local f = CreateFrame("Frame", nil, UIParent)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:Hide()
    f.body = CreateFrame("Frame", nil, f)
    f.body:SetAllPoints()
    -- invisible, only here for OnCooldownDone
    f.done = CreateFrame("Cooldown", nil, f, "CooldownFrameTemplate")
    f.done:SetSize(1, 1)
    f.done:SetPoint("CENTER")
    f.done:SetDrawSwipe(false)
    f.done:SetDrawEdge(false)
    f.done:SetDrawBling(false)
    f.done:SetHideCountdownNumbers(true)
    f.done:SetScript("OnCooldownDone", function()
        -- an already-over duration can fire right away, dont let it spin
        local now = GetTime()
        if f.el and now - (f.doneAt or 0) > 0.2 then
            f.doneAt = now
            Draw(f.el)
        end
    end)
    f:SetScript("OnDragStop", function(self)
        if self.el then SaveDrag(self, self.el.position) end
    end)
    f.tab = ns.AddDragTab(f, "Prog Aura", function()
        return f.loaded and f.el and f.el.positioning ~= "grouped" and frames[f.el.id] == f
    end)
    return f
end

local function NewIcon()
    local f = BaseFrame()
    local b = f.body
    f.bg = b:CreateTexture(nil, "BACKGROUND")
    f.bg:SetPoint("TOPLEFT", -1, 1)
    f.bg:SetPoint("BOTTOMRIGHT", 1, -1)
    f.bg:SetColorTexture(0, 0, 0, 0.8)
    f.icon = b:CreateTexture(nil, "ARTWORK")
    f.icon:SetAllPoints()
    f.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    f.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    f.cd:SetAllPoints(f.icon)
    f.cd:SetDrawEdge(false)
    f.cd:SetHideCountdownNumbers(true)

    -- text + glow ride above the swipe
    local top = CreateFrame("Frame", nil, b)
    top:SetAllPoints()
    top:SetFrameLevel(f.cd:GetFrameLevel() + 2)
    f.stack = top:CreateFontString(nil, "OVERLAY")
    f.time = top:CreateFontString(nil, "OVERLAY")
    f.time:SetTextColor(1, 0.85, 0.3)
    f.binding = NewTimerText(f.time)

    f.glow = top:CreateTexture(nil, "OVERLAY", nil, 7)
    f.glow:SetTexture("Interface\\SpellActivationOverlay\\IconAlert")
    f.glow:SetTexCoord(0.0078125, 0.5078125, 0.27734375, 0.52734375)
    f.glow:SetBlendMode("ADD")
    f.glow:Hide()
    f.pulse = f.glow:CreateAnimationGroup()
    f.pulse:SetLooping("REPEAT")
    local fade = f.pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.4)
    fade:SetDuration(0.6)
    fade:SetSmoothing("IN_OUT")
    local back = f.pulse:CreateAnimation("Alpha")
    back:SetFromAlpha(0.4)
    back:SetToAlpha(1)
    back:SetDuration(0.6)
    back:SetOrder(2)
    back:SetSmoothing("IN_OUT")
    f.ants = top:CreateTexture(nil, "OVERLAY", nil, 7)
    f.ants:SetTexture("Interface\\SpellActivationOverlay\\IconAlert")
    f.ants:SetTexCoord(0.0078125, 0.5078125, 0.53515625, 0.78515625)
    f.ants:SetBlendMode("ADD")
    f.ants:SetAlpha(0.8)
    f.ants:Hide()
    f.spin = f.ants:CreateAnimationGroup()
    f.spin:SetLooping("REPEAT")
    local rot = f.spin:CreateAnimation("Rotation")
    rot:SetDegrees(-360)
    rot:SetDuration(6)
    f.edge = top:CreateTexture(nil, "OVERLAY", nil, 7)
    f.edge:SetPoint("TOPLEFT", -3, 3)
    f.edge:SetPoint("BOTTOMRIGHT", 3, -3)
    f.edge:SetColorTexture(1, 0.82, 0, 0.6)
    f.edge:Hide()
    return f
end

local function NewBar()
    local f = BaseFrame()
    f.isBar = true
    local b = f.body
    f.bg = b:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    -- bar = plain value (stacks), tbar = runs off a duration
    f.bar = CreateFrame("StatusBar", nil, b)
    f.bar:SetAllPoints()
    f.bar:SetMinMaxValues(0, 1)
    f.tbar = CreateFrame("StatusBar", nil, b)
    f.tbar:SetAllPoints()
    f.tbar:SetMinMaxValues(0, 1)
    f.tbar:Hide()
    local top = CreateFrame("Frame", nil, b)
    top:SetAllPoints()
    top:SetFrameLevel(f.tbar:GetFrameLevel() + 2)
    f.label = top:CreateFontString(nil, "OVERLAY")
    f.label:SetPoint("LEFT", 4, 0)
    f.count = top:CreateFontString(nil, "OVERLAY")
    f.count:SetPoint("LEFT", f.label, "RIGHT", 4, 0)
    f.time = top:CreateFontString(nil, "OVERLAY")
    f.time:SetPoint("RIGHT", -4, 0)
    f.binding = NewTimerText(f.time)
    return f
end

local function SetGlow(f, style)
    if f.glowState == style then return end
    f.glowState = style
    f.glow:SetShown(style == "glow" or style == "pulse" or style == "proc")
    f.ants:SetShown(style == "proc")
    f.edge:SetShown(style == "border")
    if style == "pulse" or style == "proc" then f.pulse:Play() else f.pulse:Stop() end
    if style == "proc" then f.spin:Play() else f.spin:Stop() end
end

-- n can be a secret charge count, so its never tested, only handed to SetText
local function Stack(f, show, n)
    if show then
        f.stack:SetText(n)
        f.stack:Show()
    else
        f.stack:Hide()
    end
end

local function BarValue(f, v)
    f.tbar:Hide()
    f.bar:SetValue(v)
    f.bar:Show()
end

local function BarTimer(f, dur)
    f.bar:Hide()
    f.tbar:SetTimerDuration(dur, Enum.StatusBarInterpolation.Immediate, Enum.StatusBarTimerDirection.RemainingTime)
    f.tbar:Show()
end

-- the cooldown spell, or a morph of it from the extra ids
local function ActiveSpell(el)
    local cd = el.cooldown
    local function Has(id)
        return id and id > 0 and C_SpellBook.IsSpellInSpellBook(id, Enum.SpellBookSpellBank.Player, false)
    end
    if Has(cd.spellId) then return cd.spellId end
    for _, id in ipairs(cd.extraSpellIds) do
        if Has(id) then return id end
    end
    return cd.spellId
end

-- known spell with a real cd or charges = let the game drive it. else the manual timer
local function ApiSpell(el)
    local id = ActiveSpell(el)
    if not id or id <= 0 or not C_SpellBook.IsSpellKnown(id) then return nil end
    local ch = C_Spell.GetSpellCharges(id)
    local max = ch and ch.maxCharges or 1
    local base = GetSpellBaseCooldown and GetSpellBaseCooldown(id)
    if IsSecret(base) or not base then base = 0 end
    if max > 1 or base > 0 then return id, max end
end

-- what the icon shows. list rows in the window use it too
local function IconFor(el)
    local tex
    if el.triggerType == "cooldown" then tex = SpellIcon(ActiveSpell(el)) end
    local first = el.spellcast.addRules[1]
    return tex or SpellIcon(el.iconSpellId) or el.iconTexture
        or (el.triggerType == "aura" and SpellIcon(el.aura.spellId))
        or (el.triggerType == "spellcast" and first and SpellIcon(first.spellId)) or 134400
end

-------------------------------------------------------------------------------
-- style: only on setup and config changes
-------------------------------------------------------------------------------
local function Style(el, f)
    local font = ns.GetFont()
    f.tab.label = el.name
    if el.triggerType == "cooldown" then
        f.apiSpell, f.apiMax = ApiSpell(el)
    else
        f.apiSpell, f.apiMax = nil, nil
    end
    Watch(f, nil)

    if f.isBar then
        f:SetSize(el.barWidth, el.barHeight)
        local tex = Tex(el)
        local c = el.barColor
        for _, bar in ipairs({ f.bar, f.tbar }) do
            bar:SetStatusBarTexture(tex)
            bar:SetStatusBarColor(c.r, c.g, c.b)
            bar:SetReverseFill(el.barInverse)
        end
        local bg = el.barBgColor
        f.bg:SetColorTexture(bg.r, bg.g, bg.b, bg.a or 0.5)
        for _, fs in ipairs({ f.label, f.count, f.time }) do fs:SetFont(font, el.barFontSize, "OUTLINE") end
        f.label:SetText(el.name)
        f.label:SetShown(el.showBarText)
        f.count:SetShown(el.showBarText)
        f.time:SetShown(el.showBarTimer)
    else
        f:SetSize(el.iconSize, el.iconSize)
        f.icon:SetTexture(IconFor(el))
        f.stack:SetFont(font, el.stackFontSize, "OUTLINE")
        f.time:SetFont(font, el.timerFontSize, "OUTLINE")
        PlaceText(f.stack, f, el.stackPosition)
        PlaceText(f.time, f, el.timerPosition)
        f.time:SetShown(el.showTimer)
        local pad = math.max(10, el.iconSize * 0.25)
        for _, t in ipairs({ f.glow, f.ants }) do
            t:ClearAllPoints()
            t:SetPoint("TOPLEFT", f, "TOPLEFT", -pad, pad)
            t:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", pad, -pad)
        end
        f.glowState = false
    end

    if f.hosts then
        for _, host in pairs(f.hosts) do StyleHost(host, f, el) end
    end
end

-------------------------------------------------------------------------------
-- draw: state only, runs when something actually changed
-------------------------------------------------------------------------------
local function DrawCooldown(el, st, f, unlocked)
    local cd = el.cooldown
    local max, full, empty, dur, count
    if f.apiSpell then
        -- isActive / isOnGCD / maxCharges are never secret, the rest only goes to widgets
        local id = f.apiSpell
        max = f.apiMax
        local info = C_Spell.GetSpellCooldown(id)
        local onCD = info and info.isActive and not info.isOnGCD
        local ch = max > 1 and C_Spell.GetSpellCharges(id) or nil
        if max > 1 then full = not (ch and ch.isActive) else full = not onCD end
        empty = onCD
        if not full then
            if max > 1 then dur = C_Spell.GetSpellChargeDuration(id) end
            if not dur then dur = C_Spell.GetSpellCooldownDuration(id, true) end
        end
        if ch then count = ch.currentCharges end
        Watch(f, dur)
    else
        max = MaxCharges(el)
        full = st.cdStacks >= max
        empty = st.cdStacks == 0
        local first = st.timers[1]
        if first then dur = Dur(f, first.start, first.stop - first.start) end
        count = st.cdStacks
    end
    local charges = max > 1

    if full then
        Timer(f, nil)
        if not (cd.alwaysShow or unlocked) then
            f:Hide()
            return
        end
        if f.isBar then
            BarValue(f, 1)
            f.count:SetText(el.showBarText and charges and max or "")
        else
            f.cd:Hide()
            f.icon:SetDesaturated(false)
            Stack(f, el.showStacks and charges, max)
        end
        f:Show()
        return
    end

    local showCount = charges and not empty
    if f.isBar then
        if dur then BarTimer(f, dur) else BarValue(f, 0) end
        if el.showBarText and showCount then f.count:SetText(count) else f.count:SetText("") end
        Timer(f, el.showBarTimer and dur or nil)
    else
        f.icon:SetDesaturated(empty and true or false)
        if empty and dur then
            f.cd:SetCooldownFromDurationObject(dur)
            f.cd:Show()
        else
            f.cd:Hide()
        end
        Stack(f, el.showStacks and showCount, count)
        Timer(f, el.showTimer and dur or nil)
    end
    f:Show()
end

local function DrawIcon(el, st, f, unlocked)
    f:SetAlpha(el.iconAlpha)
    f.body:Show()
    if el.triggerType == "cooldown" then
        SetGlow(f, nil)
        f.icon:SetAlpha(1)
        return DrawCooldown(el, st, f, unlocked)
    end
    f.cd:Hide()
    local hosted = Hosted(f, el)
    local spell = el.triggerType == "spellcast"
    local on = st.active and (not spell or st.stacks > 0)
    if on then
        f.icon:SetDesaturated(false)
        f.icon:SetAlpha(1)
        Stack(f, el.showStacks and st.stacks > 0, st.stacks)
        Timer(f, el.showTimer and st.expires > 0 and Dur(f, st.start, st.duration) or nil)
        local glow = el.showGlow and (not spell or st.stacks >= el.spellcast.maxStacks)
        SetGlow(f, glow and el.glowStyle or nil)
        f:Show()
        return
    end
    Stack(f, false)
    Timer(f, nil)
    SetGlow(f, nil)
    if el.desaturateInactive or unlocked then
        f.icon:SetDesaturated(true)
        f.icon:SetAlpha(0.5)
        f:Show()
    elseif hosted then
        -- container lives in this frame, keep it up and just hide our own art
        f.body:Hide()
        f:Show()
    else
        f:Hide()
    end
end

local function DrawBar(el, st, f, unlocked)
    f.count:SetText("")
    f.body:Show()
    if el.triggerType == "cooldown" then return DrawCooldown(el, st, f, unlocked) end
    local hosted = Hosted(f, el)
    local spell = el.triggerType == "spellcast"
    local on = st.active and (not spell or st.stacks > 0)
    if on then
        if st.expires > 0 and st.duration > 0 then
            local dur = Dur(f, st.start, st.duration)
            BarTimer(f, dur)
            Timer(f, el.showBarTimer and dur or nil)
        else
            BarValue(f, spell and st.stacks / el.spellcast.maxStacks or 1)
            Timer(f, nil)
        end
        if el.showBarText and st.stacks > 0 then f.count:SetText("(" .. st.stacks .. ")") end
        f:Show()
        return
    end
    Timer(f, nil)
    BarValue(f, 0)
    if unlocked then
        f:Show()
    elseif hosted then
        f.body:Hide()
        f:Show()
    else
        f:Hide()
    end
end

Draw = function(el)
    local f = frames[el.id]
    if not f then return end
    if not f.loaded then
        f:Hide()
        return
    end
    if f.hosts then HostVisibility(f, el) end
    local st = State(el)
    if f.isBar then
        DrawBar(el, st, f, ns.db.general.unlocked)
    else
        DrawIcon(el, st, f, ns.db.general.unlocked)
    end
end

-------------------------------------------------------------------------------
-- groups: a plain frame the members anchor to, nobody gets reparented
-------------------------------------------------------------------------------
local function GroupFrame(g)
    local f = groupFrames[g.id]
    if f then return f end
    f = CreateFrame("Frame", nil, UIParent)
    f:SetSize(10, 10)
    f:SetMovable(true)
    f:SetClampedToScreen(true)
    f:SetScript("OnDragStop", function(self)
        local grp = FindGroup(self.groupId)
        if grp then SaveDrag(self, grp.position) end
    end)
    f.groupId = g.id
    f.tab = ns.AddDragTab(f, g.name, function() return f.used end)
    groupFrames[g.id] = f
    return f
end

LayoutGroups = function()
    for _, f in pairs(groupFrames) do f.used = false end
    for _, g in ipairs(DB.groups) do
        local members = {}
        for _, el in ipairs(DB.elements) do
            local f = frames[el.id]
            if f and f.loaded and el.positioning == "grouped" and el.groupId == g.id then
                members[#members + 1] = el
            end
        end
        table.sort(members, function(a, b) return a.groupOrder < b.groupOrder end)
        local box = GroupFrame(g)
        box.tab.label = g.name
        box:ClearAllPoints()
        box:SetPoint(g.position.point, UIParent, g.position.point, g.position.x, g.position.y)
        local w, h = 0, 0
        for i, el in ipairs(members) do
            local f = frames[el.id]
            local gap = i < #members and g.spacing or 0
            f:ClearAllPoints()
            if g.layout == "horizontal" then
                f:SetPoint("TOPLEFT", box, "TOPLEFT", w, 0)
                w = w + f:GetWidth() + gap
                h = math.max(h, f:GetHeight())
            else
                f:SetPoint("TOPLEFT", box, "TOPLEFT", 0, -h)
                h = h + f:GetHeight() + gap
                w = math.max(w, f:GetWidth())
            end
        end
        box:SetSize(math.max(w, 1), math.max(h, 1))
        box.used = #members > 0
        box:SetShown(box.used)
    end
    ns.SyncDragTabs()
end

local function Place(el, f)
    if el.positioning ~= "grouped" then
        local p = el.position
        f:ClearAllPoints()
        f:SetPoint(p.point, UIParent, p.point, p.x, p.y)
    end
end

-------------------------------------------------------------------------------
-- setup + load checks
-------------------------------------------------------------------------------
Setup = function(el)
    local pool = pools[el.id]
    if not pool then
        pool = {}
        pools[el.id] = pool
    end
    for kind, other in pairs(pool) do
        if kind ~= el.elementType then
            other.loaded = false
            other:Hide()
        end
    end
    if not el.enabled then
        if frames[el.id] then
            frames[el.id].loaded = false
            frames[el.id]:Hide()
        end
        frames[el.id] = nil
        return
    end
    local f = pool[el.elementType]
    if not f then
        f = el.elementType == "icon" and NewIcon() or NewBar()
        pool[el.elementType] = f
    end
    f.el = el
    frames[el.id] = f
    if el.triggerType == "aura" then EnsureHosts(f, el) end
    Style(el, f)
    Place(el, f)
    f.loaded = ShouldLoad(el)
    if el.triggerType == "aura" then ReadAura(el, State(el)) end
    Draw(el)
end

-- element deleted, park its frames
local function Drop(el)
    ResetState(el)
    for _, f in pairs(pools[el.id] or {}) do
        f.loaded = false
        f:Hide()
    end
    frames[el.id] = nil
end

local RegisterEvents
local function SetupAll()
    RebuildIndex()
    for _, el in ipairs(DB.elements) do Setup(el) end
    LayoutGroups()
    RegisterEvents()
end

-- key = only elements that care about it, nil = everyone
local function CheckLoads(key)
    local regroup = false
    for _, el in ipairs(DB.elements) do
        local f = frames[el.id]
        if f and (key == nil or el.loadConditions[key] ~= nil) then
            local l = ShouldLoad(el)
            if l ~= f.loaded then
                f.loaded = l
                if l and el.triggerType == "aura" then ReadAura(el, State(el)) end
                Draw(el)
                if el.positioning == "grouped" then regroup = true end
            end
        end
    end
    if regroup then LayoutGroups() else ns.SyncDragTabs() end
end

-- after an edit in the config page
local function Changed(el, styleOnly)
    if not styleOnly then RebuildIndex() end
    if el then Setup(el) end
    LayoutGroups()
    if not styleOnly then RegisterEvents() end
end

ns.OnShared(function()
    for _, el in ipairs(DB.elements) do
        if frames[el.id] then Setup(el) end
    end
    LayoutGroups()
end)

-------------------------------------------------------------------------------
-- events
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")

RegisterEvents = function()
    ev:UnregisterEvent("UNIT_SPELLCAST_SUCCEEDED")
    ev:UnregisterEvent("UNIT_AURA")
    ev:UnregisterEvent("PLAYER_TARGET_CHANGED")
    ev:UnregisterEvent("SPELL_UPDATE_COOLDOWN")
    ev:UnregisterEvent("SPELL_UPDATE_CHARGES")
    local target, cooldown = false, false
    for _, el in ipairs(DB.elements) do
        if el.enabled then
            if el.triggerType == "aura" and el.aura.unit ~= "player" then target = true end
            if el.triggerType == "cooldown" then cooldown = true end
        end
    end
    if next(castIndex) then ev:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player") end
    if #auraEls > 0 then ev:RegisterUnitEvent("UNIT_AURA", "player") end
    if target then ev:RegisterEvent("PLAYER_TARGET_CHANGED") end
    if cooldown then
        ev:RegisterEvent("SPELL_UPDATE_COOLDOWN")
        ev:RegisterEvent("SPELL_UPDATE_CHARGES")
    end
end

local function RestyleDirtyHosts()
    if AurasSecret() then return end
    for _, el in ipairs(DB.elements) do
        local f = frames[el.id]
        if f and f.hosts then
            for _, host in pairs(f.hosts) do
                if host.dirty then StyleHost(host, f, el) end
            end
        end
    end
end

-- spec, talents and loading screens come in bursts, one rescan for the lot
local rescanQueued
local function Rescan()
    if rescanQueued then return end
    rescanQueued = true
    C_Timer.After(0.3, function()
        rescanQueued = false
        if not next(frames) then
            SetupAll()
            return
        end
        -- cooldown morphs + known spells may have moved
        for _, el in ipairs(DB.elements) do
            local f = frames[el.id]
            if f and el.triggerType == "cooldown" then Style(el, f) end
        end
        CheckLoads(nil)
        for _, el in ipairs(DB.elements) do
            if el.triggerType == "cooldown" then Draw(el) end
        end
    end)
end

ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ACTIVE_PLAYER_SPECIALIZATION_CHANGED")
ev:RegisterEvent("SPELLS_CHANGED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:RegisterEvent("ZONE_CHANGED_NEW_AREA")
ev:RegisterEvent("ENCOUNTER_END")

ev:SetScript("OnEvent", function(_, event, ...)
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        local _, _, spellId = ...
        OnCast(spellId)

    elseif event == "UNIT_AURA" then
        for _, el in ipairs(auraEls) do
            local f = frames[el.id]
            if f and f.loaded and ReadAura(el, State(el)) then Draw(el) end
        end

    elseif event == "SPELL_UPDATE_COOLDOWN" or event == "SPELL_UPDATE_CHARGES" then
        for _, el in ipairs(DB.elements) do
            local f = frames[el.id]
            if f and f.loaded and f.apiSpell then Draw(el) end
        end

    elseif event == "PLAYER_TARGET_CHANGED" then
        for _, el in ipairs(DB.elements) do
            local f = frames[el.id]
            if f and f.hosts and el.triggerType == "aura" and el.aura.unit ~= "player" then
                HostVisibility(f, el)
                for _, host in pairs(f.hosts) do
                    if host.container:IsShown() then host.container:UpdateAllAuras() end
                end
            end
        end

    elseif event == "PLAYER_REGEN_ENABLED" or event == "PLAYER_REGEN_DISABLED" then
        if event == "PLAYER_REGEN_ENABLED" then
            for _, el in ipairs(DB.elements) do
                local st = states[el.id]
                if st and el.enabled and el.triggerType == "spellcast" and el.spellcast.leaveCombat and st.stacks > 0 then
                    st.stacks, st.start, st.duration, st.expires, st.active = 0, 0, 0, 0, false
                    Schedule(el, st, nil)
                    Draw(el)
                end
            end
            RestyleDirtyHosts()
        end
        CheckLoads("inCombat")

    elseif event == "GROUP_ROSTER_UPDATE" then
        CheckLoads("inGroup")

    elseif event == "ZONE_CHANGED_NEW_AREA" then
        CheckLoads("instanceType")

    elseif event == "ENCOUNTER_END" then
        RestyleDirtyHosts()

    else
        Rescan()
    end
end)

-------------------------------------------------------------------------------
-- import / export. old JET: strings come in too
-------------------------------------------------------------------------------
local function Serialize(v)
    local t = type(v)
    if t == "string" then return string.format("%q", v) end
    if t == "number" or t == "boolean" then return tostring(v) end
    if t ~= "table" then return "nil" end
    local parts = {}
    if #v > 0 then
        for i = 1, #v do parts[i] = Serialize(v[i]) end
    else
        for k, val in pairs(v) do
            local key = type(k) == "string" and k or ("[" .. tostring(k) .. "]")
            parts[#parts + 1] = key .. "=" .. Serialize(val)
        end
    end
    return "{" .. table.concat(parts, ",") .. "}"
end

local function Export(el)
    local copy = CopyTable(el)
    copy.id, copy.groupId, copy.positioning = nil, nil, "independent"
    return "PA1:" .. Serialize(copy)
end

local function Import(str)
    str = (str or ""):trim()
    local body = str:match("^PA1:(.+)") or str:match("^JET:(.+)")
    if not body then return nil end
    local fn = loadstring("return " .. body)
    if not fn then return nil end
    setfenv(fn, {})
    local ok, t = pcall(fn)
    if not ok or type(t) ~= "table" then return nil end
    t.id = DB.nextId
    DB.nextId = DB.nextId + 1
    Fix(t)
    -- jet had its own 3 texture names, drop to the Itsu:UI one if this client doesnt know it
    if t.barTexture and not ns.LSM:IsValid("statusbar", t.barTexture) then t.barTexture = nil end
    return t
end

-- everything at once, groups + trackers. ids get new numbers on the way in
-- so it adds to whats already here instead of clobbering it
local function ExportAll()
    return "PAALL1:" .. Serialize({ groups = CopyTable(DB.groups), elements = CopyTable(DB.elements) })
end

local function ImportAll(str)
    local body = (str or ""):trim():match("^PAALL1:(.+)")
    if not body then return nil end
    local fn = loadstring("return " .. body)
    if not fn then return nil end
    setfenv(fn, {})
    local ok, t = pcall(fn)
    if not ok or type(t) ~= "table" or type(t.elements) ~= "table" then return nil end
    local newGroup = {}
    for _, g in ipairs(t.groups or {}) do
        newGroup[g.id] = DB.nextGroupId
        g.id = DB.nextGroupId
        DB.nextGroupId = DB.nextGroupId + 1
        MergeDefaults(g, DEFAULT_GROUP)
        DB.groups[#DB.groups + 1] = g
    end
    local first
    for _, el in ipairs(t.elements) do
        el.id = DB.nextId
        DB.nextId = DB.nextId + 1
        el.groupId = el.groupId and newGroup[el.groupId]
        Fix(el)
        if el.barTexture and not ns.LSM:IsValid("statusbar", el.barTexture) then el.barTexture = nil end
        DB.elements[#DB.elements + 1] = el
        first = first or el
    end
    SetupAll()
    return first, #(t.groups or {}), #t.elements
end

-------------------------------------------------------------------------------
-- the window lives in ProgAuras/Window.lua, this is what it gets
-------------------------------------------------------------------------------
pa.DB = DB
pa.frames = frames
pa.groupFrames = groupFrames
pa.TRIGGERS, pa.CLASSES, pa.INSTANCES, pa.SPOTS = TRIGGERS, CLASSES, INSTANCES, SPOTS
pa.DEFAULT_ELEMENT, pa.DEFAULT_GROUP = DEFAULT_ELEMENT, DEFAULT_GROUP
pa.FindEl, pa.FindGroup = FindEl, FindGroup
pa.SpellName, pa.SpellIcon, pa.IconFor = SpellName, SpellIcon, IconFor
pa.Changed, pa.SetupAll, pa.LayoutGroups = Changed, SetupAll, LayoutGroups
pa.ResetState, pa.Drop = ResetState, Drop
pa.Export, pa.Import = Export, Import
pa.ExportAll, pa.ImportAll = ExportAll, ImportAll
pa.CanUseContainer = CanUseContainer
ns.ProgAurasWindow(pa)

end)
