-- Itsu:UI: ClassAction, talent combo / proc / defensive alerts for retail 12.1
-- ported from the standalone ClassAction addon, glass + font come from Itsu:UI now

local _, ns = ...

-- runs from the ClassAction module in Options.lua, only when its turned on
ns.caFiles = ns.caFiles or {}
ns.caFiles[#ns.caFiles + 1] = function(ca)


ca.FONT = ns.GetFont()
ca.alerts = ns.caAlerts or {} -- class token -> alert list, filled by the Data files
ca.GAP = 4

-- one of these per character + spec + loadout
local DEFAULTS = {
    size = 40,
    pos = { point = "CENTER", x = 0, y = -180 },
    disabled = {},  -- alert key -> true
    unchecked = {}, -- alert key -> { spell id -> true }
}

-------------------------------------------------------------------------------
-- Itsu:UI glass bits
-------------------------------------------------------------------------------
ca.Shape = ns.Shape

-- smoked panel, itsus glass with the round shape
function ca.Glass(f, alpha, shadow)
    return ns.Glass(f, alpha, "round", shadow)
end

function ca.Label(parent, size, r, g, b, flags)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(ca.FONT, size, flags or "")
    fs:SetTextColor(r or 0.9, g or 0.9, b or 0.9)
    return fs
end

function ca.Icon(id)
    return id and C_Spell.GetSpellTexture(id) or 134400
end

-------------------------------------------------------------------------------
-- Alert look: one big icon per button that uses the buff, the buff small in each
-- corner. used by our icons, the Show buttons blizzard hands us and the /ca list
-------------------------------------------------------------------------------
local function NewSlot(f, main, buff)
    local sl = { frame = CreateFrame("Frame", nil, f) }
    local fr = sl.frame
    sl.shadow = ca.Shape(fr, "shadow", "BACKGROUND", 0, 0, 0, 0.55, -8)
    sl.shadow:SetPoint("TOPLEFT", -10, 8)
    sl.shadow:SetPoint("BOTTOMRIGHT", 10, -12)
    sl.bg = fr:CreateTexture(nil, "BACKGROUND")
    sl.bg:SetPoint("TOPLEFT", -1, 1)
    sl.bg:SetPoint("BOTTOMRIGHT", 1, -1)
    sl.bg:SetColorTexture(0, 0, 0, 0.85)
    sl.icon = fr:CreateTexture(nil, "ARTWORK")
    sl.icon:SetAllPoints()
    sl.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    sl.icon:SetTexture(ca.Icon(main))

    sl.cd = CreateFrame("Cooldown", nil, fr, "CooldownFrameTemplate")
    sl.cd:SetAllPoints()
    sl.cd:SetDrawEdge(false)
    sl.cd:SetReverse(true)
    sl.cd:SetHideCountdownNumbers(true)

    -- corner, count and glow ride over the swipe
    sl.top = CreateFrame("Frame", nil, fr)
    sl.top:SetAllPoints()
    sl.top:SetFrameLevel(sl.cd:GetFrameLevel() + 2)

    if buff then
        sl.badgeBg = sl.top:CreateTexture(nil, "ARTWORK")
        sl.badgeBg:SetColorTexture(0, 0, 0, 0.95)
        sl.badge = sl.top:CreateTexture(nil, "OVERLAY")
        sl.badge:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        sl.badge:SetPoint("BOTTOMRIGHT", 2, -2)
        sl.badge:SetTexture(ca.Icon(buff))
        sl.badgeBg:SetPoint("TOPLEFT", sl.badge, -1, 1)
        sl.badgeBg:SetPoint("BOTTOMRIGHT", sl.badge, 1, -1)
    end

    sl.count = sl.top:CreateFontString(nil, "OVERLAY")
    sl.count:SetPoint("TOPRIGHT", -2, -2)
    sl.count:SetTextColor(1, 0.85, 0.3)

    sl.glow = sl.top:CreateTexture(nil, "OVERLAY", nil, 7)
    sl.glow:SetTexture("Interface\\SpellActivationOverlay\\IconAlert")
    sl.glow:SetTexCoord(0.0078125, 0.5078125, 0.27734375, 0.52734375)
    sl.glow:SetBlendMode("ADD")
    sl.glow:Hide()
    sl.pulse = sl.glow:CreateAnimationGroup()
    sl.pulse:SetLooping("BOUNCE")
    local fade = sl.pulse:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0.35)
    fade:SetDuration(0.5)
    fade:SetSmoothing("IN_OUT")
    return sl
end

-- press: buttons that use the buff. nothing to press means the buff shows big on its own
-- parts live in their own table, blizzard's aura buttons use fields like .icon themselves
function ca.Dress(f, press, buff, size)
    local p = { frame = f, slots = {} }
    if press and #press > 0 then
        for i, id in ipairs(press) do p.slots[i] = NewSlot(f, id, buff) end
    else
        p.slots[1] = NewSlot(f, buff)
    end

    -- pops in big then settles, the "hey" part of the alert
    p.pop = f:CreateAnimationGroup()
    local s = p.pop:CreateAnimation("Scale")
    s:SetScaleFrom(1.6, 1.6)
    s:SetScaleTo(1, 1)
    s:SetDuration(0.22)
    s:SetSmoothing("OUT")

    ca.Size(p, size or ca.db.size)
    return p
end

function ca.Size(p, s)
    local n = #p.slots
    p.frame:SetSize(n * s + (n - 1) * ca.GAP, s)
    for i, sl in ipairs(p.slots) do
        sl.frame:SetSize(s, s)
        sl.frame:ClearAllPoints()
        sl.frame:SetPoint("TOPLEFT", p.frame, "TOPLEFT", (i - 1) * (s + ca.GAP), 0)
        if sl.badge then sl.badge:SetSize(math.floor(s * 0.45), math.floor(s * 0.45)) end
        sl.count:SetFont(ca.FONT, math.max(10, math.floor(s * 0.4)), "OUTLINE")
        sl.glow:ClearAllPoints()
        sl.glow:SetPoint("TOPLEFT", -s * 0.22, s * 0.22)
        sl.glow:SetPoint("BOTTOMRIGHT", s * 0.22, -s * 0.22)
    end
end

function ca.SetGlow(p, on)
    if p.glowOn == on then return end
    p.glowOn = on
    for _, sl in ipairs(p.slots) do
        sl.glow:SetShown(on)
        if on then sl.pulse:Play() else sl.pulse:Stop() end
    end
end

function ca.SetTimer(p, start, dur)
    for _, sl in ipairs(p.slots) do
        if start and dur then sl.cd:SetCooldown(start, dur) else sl.cd:Clear() end
    end
end

function ca.SetCount(p, n)
    for _, sl in ipairs(p.slots) do sl.count:SetText(n or "") end
end

-- spell icon inline in a string
function ca.Inline(id, size)
    return string.format("|T%d:%d:%d:0:0:64:64:5:59:5:59|t", ca.Icon(id), size or 14, size or 14)
end

function ca.Name(id)
    return C_Spell.GetSpellName(id) or ("spell " .. id)
end

-------------------------------------------------------------------------------
-- Anchor, everything hangs off this. drag tab only while unlocked
-------------------------------------------------------------------------------
local anchor = CreateFrame("Frame", "ItsuUIClassActionAnchor", UIParent)
anchor:SetMovable(true)
anchor:SetClampedToScreen(true)
ca.anchor = anchor

local preview = CreateFrame("Frame", nil, anchor)
preview:SetAllPoints()
preview:SetFrameStrata("DIALOG")
ca.Glass(preview, 0.7)
local previewText = ca.Label(preview, 11, 1, 0.70, 0.36)
previewText:SetPoint("CENTER")
previewText:SetText("CA")

-- amber chip, same as Itsu:UI's drag tabs
local tab = CreateFrame("Frame", nil, preview)
tab:SetPoint("BOTTOMLEFT", anchor, "TOPLEFT", 0, 3)
tab:EnableMouse(true)
tab:RegisterForDrag("LeftButton")
local tabFill = ca.Shape(tab, "round", "BACKGROUND", 0.85, 0.48, 0.08, 0.95)
tabFill:SetAllPoints()
local tabLine = ca.Shape(tab, "roundline", "BORDER", 0, 0, 0, 0.5)
tabLine:SetAllPoints()
local tabText = ca.Label(tab, 11, 0.10, 0.07, 0.02)
tabText:SetPoint("CENTER")
tabText:SetText("+ ClassAction")
tab:SetSize(tabText:GetStringWidth() + 24, 20)

tab:SetScript("OnDragStart", function()
    if not InCombatLockdown() then anchor:StartMoving() end
end)
tab:SetScript("OnDragStop", function()
    anchor:StopMovingOrSizing()
    local x, y = anchor:GetCenter()
    local ux, uy = UIParent:GetCenter()
    ca.db.pos = { point = "CENTER", x = math.floor(x - ux + 0.5), y = math.floor(y - uy + 0.5) }
    ca.Place()
end)

function ca.Place()
    local p = ca.db.pos
    anchor:ClearAllPoints()
    anchor:SetPoint(p.point, UIParent, p.point, p.x, p.y)
end

function ca.ResetPosition()
    ca.db.pos = CopyTable(DEFAULTS.pos)
    ca.Place()
end

function ca.SyncLock()
    anchor:SetSize(ca.db.size, ca.db.size)
    preview:SetShown(ca.char.unlocked)
end

-------------------------------------------------------------------------------
-- Settings, per character, per spec, per loadout
-------------------------------------------------------------------------------
local function Fill(t)
    for k, v in pairs(DEFAULTS) do
        if t[k] == nil then t[k] = type(v) == "table" and CopyTable(v) or v end
    end
    return t
end

function ca.ProfileKey()
    local idx = C_SpecializationInfo.GetSpecialization()
    local specID = idx and C_SpecializationInfo.GetSpecializationInfo(idx) or 0
    local cfg = specID > 0 and C_ClassTalents.GetLastSelectedSavedConfigID(specID) or nil
    return specID .. ":" .. tostring(cfg or "default"), idx, cfg
end

-- "Brewmaster, Raid" for the /ca window
function ca.ProfileName()
    local _, idx, cfg = ca.ProfileKey()
    local _, specName = C_SpecializationInfo.GetSpecializationInfo(idx or 1)
    local info = cfg and C_Traits.GetConfigInfo(cfg)
    return (specName or "No spec") .. ", " .. (info and info.name or "default loadout")
end

-- a spec / loadout you havent been on yet starts as a copy of the one you just left
function ca.PickProfile()
    local key = ca.ProfileKey()
    if key == ca.profileKey then return false end
    local profiles = ca.char.profiles
    if not profiles[key] then
            local seed = ca.db or {}
        profiles[key] = CopyTable(seed)
        profiles[key].unlocked = nil
    end
    ca.db = Fill(profiles[key])
    ca.profileKey = key
    ca.Place()
    ca.SyncLock()
    return true
end

function ca.InitDB()
    ns.char.classAction = ns.char.classAction or {}
    ca.char = ns.char.classAction
    ca.char.profiles = ca.char.profiles or {}
    if ca.char.unlocked == nil then ca.char.unlocked = false end
    -- was a true/false switch, now a style name
    if ca.char.barGlow == false then ca.char.barGlow = "off" end
    if type(ca.char.barGlow) ~= "string" then ca.char.barGlow = "proc" end
    if ca.char.mouseIcons == nil then ca.char.mouseIcons = true end
    ca.PickProfile()
end

end
