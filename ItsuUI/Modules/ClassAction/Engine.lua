-- works out which alerts you can get, then runs them off your casts + blizzard's glows

local _, ns = ...

-- runs from the ClassAction module in Options.lua, only when its turned on
ns.caFiles = ns.caFiles or {}
ns.caFiles[#ns.caFiles + 1] = function(ca)


local ALL = "all"
local active = {}  -- resolved cast / glow alerts for this spec + talents, in data order
local byCast = {}  -- cast spell id -> resolved alerts that care about it
local byGlow = {}  -- glow spell id -> resolved alerts
local glowing = {} -- glow spell id -> true while blizzard has it lit
local icons = {}   -- r.dsig -> icon parts (see ca.Dress)
local lastSig, pending

local function Known(t)
    if type(t) ~= "table" then return C_SpellBook.IsSpellKnown(t) end
    for _, id in ipairs(t) do
        if C_SpellBook.IsSpellKnown(id) then return true end
    end
    return false
end

local function Loads(a, spec)
    if a.spec and a.spec ~= spec then return false end
    return a.talent == nil or Known(a.talent)
end

-- the buttons you really have: a spell another one replaces turns into that one
-- (vivify -> sheilun's gift), spells you dont know drop out, repeats go
function ca.Effective(ids)
    local out, seen = {}, {}
    for _, id in ipairs(ids or {}) do
        local eff = C_Spell.GetOverrideSpell(id)
        if eff == id and not C_SpellBook.IsSpellKnown(id) then eff = nil end
        if eff and not seen[eff] then
            seen[eff] = true
            out[#out + 1] = eff
        end
    end
    return out
end

-- casting the replacement counts the same as the spell it replaced
local function WithOverrides(t)
    local out = CopyTable(t)
    for id, n in pairs(t) do
        local eff = C_Spell.GetOverrideSpell(id)
        if eff ~= id and out[eff] == nil then out[eff] = n end
    end
    return out
end

-- fold the talent tweaks into a flat rule
local function Resolve(a)
    local r = { a = a, gain = CopyTable(a.gain or {}), max = a.max or 1, dur = a.dur, buff = a.buff, sig = a.key }
    for i, t in ipairs(a.tweaks or {}) do
        if Known(t.talent) then
            for id, n in pairs(t.gain or {}) do r.gain[id] = n end
            r.max = t.max or r.max
            r.dur = t.dur or r.dur
            r.buff = t.buff or r.buff
            r.sig = r.sig .. "+" .. i
        end
    end
    r.gain = WithOverrides(r.gain)
    r.spend = WithOverrides(a.spend or {})
    if r.max > 1 then r.glowAt = a.glowAt or r.max end

    -- pressAll is what /ca lists, press drops the ones you unticked
    r.pressAll = ca.Effective(a.press)
    local unticked = ca.db.unchecked[a.key] or {}
    r.press = {}
    for _, id in ipairs(r.pressAll) do
        if not unticked[id] then r.press[#r.press + 1] = id end
    end
    r.sig = r.sig .. ":" .. table.concat(r.pressAll, ".")
    r.dsig = r.sig .. ":" .. table.concat(r.press, ".") .. ":" .. tostring(r.buff)
    r.stacks = 0
    return r
end

local function Add(map, id, r)
    map[id] = map[id] or {}
    for _, x in ipairs(map[id]) do
        if x == r then return end
    end
    table.insert(map[id], r)
end

-------------------------------------------------------------------------------
-- Display
-------------------------------------------------------------------------------
-- alerts left to right off the anchor, a wider gap between alerts than inside one
function ca.Layout()
    local x = 0
    for _, r in ipairs(active) do
        local p = icons[r.dsig]
        if p and p.frame:IsShown() then
            ca.Size(p, ca.db.size)
            p.frame:ClearAllPoints()
            p.frame:SetPoint("TOPLEFT", ca.anchor, "TOPLEFT", x, 0)
            x = x + p.frame:GetWidth() + ca.GAP * 3
        end
    end
end

-- the buff goes in a corner of the Itsu bar buttons when it can, floating icon otherwise
local function Paint(r)
    ca.DrawBars(active)
    local p = icons[r.dsig]
    -- if r.stacks <= 0 then
    if r.stacks <= 0 or (r.buff and ca.OnBars(r.press)) then
        if p and p.frame:IsShown() then
            p.frame:Hide()
            ca.SetGlow(p, false)
            ca.Layout()
        end
        return
    end
    if not p then
        local f = CreateFrame("Frame", nil, ca.anchor)
        f:Hide()
        p = ca.Dress(f, r.press, r.buff)
        icons[r.dsig] = p
    end
    ca.SetCount(p, r.max > 1 and r.stacks or nil)
    ca.SetTimer(p, r.start, r.dur)
    ca.SetGlow(p, r.a.kind == "glow" or (r.glowAt ~= nil and r.stacks >= r.glowAt))
    if not p.frame:IsShown() then
        p.frame:Show()
        ca.Layout()
        p.pop:Play()
    end
end

-- bars paged or got dragged around, so put every live alert back where it goes now
function ca.RepaintAll()
    ca.DrawBars(active)
    for _, r in ipairs(active) do
        if r.stacks > 0 then Paint(r) end
    end
end

local function Clear(r)
    if r.timer then r.timer:Cancel() end
    r.timer, r.start, r.stacks = nil, nil, 0
    Paint(r)
end

-------------------------------------------------------------------------------
-- Triggers
-------------------------------------------------------------------------------
local function OnCast(id)
    local list = byCast[id]
    if not list then return end
    for _, r in ipairs(list) do
        -- spend first, so a spell that does both ends up refreshed
        local sp = r.spend[id]
        if sp and r.stacks > 0 then
            r.stacks = sp == ALL and 0 or math.max(0, r.stacks - sp)
        end
        local g = r.gain[id]
        if g then
            r.stacks = math.min(r.max, r.stacks + g)
            r.start = GetTime()
            if r.dur then
                if r.timer then r.timer:Cancel() end
                r.timer = C_Timer.NewTimer(r.dur, function()
                    r.timer = nil
                    Clear(r)
                end)
            end
        end
        if r.stacks <= 0 then Clear(r) else Paint(r) end
    end
end

local function OnGlow(id, on)
    glowing[id] = on or nil
    for _, r in ipairs(byGlow[id] or {}) do
        local any = false
        for _, gid in ipairs(r.a.glow) do
            if glowing[gid] then any = true end
        end
        r.stacks = any and 1 or 0
        Paint(r)
    end
end

-------------------------------------------------------------------------------
-- Load what this spec + talents can use
-------------------------------------------------------------------------------
-- force: from /ca. everything else waits for the end of combat, talents cant
-- change in a fight and overrides that flicker mid fight shouldnt wipe alerts
function ca.Rebuild(force)
    if InCombatLockdown() and not force then
        pending = true
        return
    end
    pending = false
    local swapped = ca.PickProfile()

    local list = ca.alerts[select(2, UnitClass("player"))] or {}
    local spec = C_SpecializationInfo.GetSpecialization()
    local loaded, all, shows, sig = {}, {}, {}, { ca.profileKey }
    for _, a in ipairs(list) do
        if Loads(a, spec) then
            local r = Resolve(a)
            -- switched off in /ca: still listed there, just never runs
            r.off = ca.db.disabled[a.key] or nil
            all[#all + 1] = r
            sig[#sig + 1] = r.dsig .. (r.off and "-off" or "")
            if r.off then
                -- nothing
            elseif a.kind == "show" then
                shows[#shows + 1] = r
            else
                loaded[#loaded + 1] = r
            end
        end
    end
    -- SPELLS_CHANGED fires a lot, dont drop live alerts when nothing moved
    sig = table.concat(sig, ",")
    if sig == lastSig then return end
    lastSig = sig

    for _, r in ipairs(active) do
        if r.timer then r.timer:Cancel() end
    end
    for _, p in pairs(icons) do
        p.frame:Hide()
        ca.SetGlow(p, false)
    end
    active, byCast, byGlow = loaded, {}, {}
    ca.loaded = all
    ca.DrawBars(active)
    for _, r in ipairs(active) do
        if r.a.kind == "glow" then
            for _, id in ipairs(r.a.glow) do Add(byGlow, id, r) end
        else
            for id in pairs(r.gain) do Add(byCast, id, r) end
            for id in pairs(r.spend) do Add(byCast, id, r) end
        end
    end

    -- pick up glows that were already lit before a reload
    wipe(glowing)
    for id in pairs(byGlow) do
        local on = C_SpellActivationOverlay.IsSpellOverlayed(id)
        if not issecretvalue(on) and on then OnGlow(id, true) end
    end

    ca.SetShows(shows)
    if swapped then ca.ResizeShows() end
    if ca.OnLoaded then ca.OnLoaded() end
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
local queued

local function QueueRebuild()
    if queued then return end
    queued = true
    C_Timer.After(0.3, function()
        queued = false
        ca.Rebuild()
    end)
end

ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function(_, event, a1, a2, a3)
    if event == "UNIT_SPELLCAST_SUCCEEDED" then
        if not issecretvalue(a3) then OnCast(a3) end
    elseif event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW" or event == "SPELL_ACTIVATION_OVERLAY_GLOW_HIDE" then
        if not issecretvalue(a1) and byGlow[a1] then OnGlow(a1, event == "SPELL_ACTIVATION_OVERLAY_GLOW_SHOW") end
    elseif event == "PLAYER_REGEN_ENABLED" then
        if pending then ca.Rebuild() end
        ca.FlushShows()
    elseif event == "PLAYER_LOGIN" then
        ca.InitDB()
        ev:RegisterUnitEvent("UNIT_SPELLCAST_SUCCEEDED", "player")
        ev:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_SHOW")
        ev:RegisterEvent("SPELL_ACTIVATION_OVERLAY_GLOW_HIDE")
        ev:RegisterEvent("PLAYER_REGEN_ENABLED")
        ev:RegisterEvent("PLAYER_ENTERING_WORLD")
        ev:RegisterEvent("PLAYER_SPECIALIZATION_CHANGED")
        ev:RegisterEvent("TRAIT_CONFIG_UPDATED")
        ev:RegisterEvent("SELECTED_LOADOUT_CHANGED")
        ev:RegisterEvent("SPELLS_CHANGED")
        ca.Rebuild(true)
    else
        QueueRebuild()
    end
end)

end
