-- buff icons on Itsu:UI's own bar buttons. up to 4 per button, TL then TR, BL, BR,
-- each half the button wide (a quarter of its area). only Itsu bars, blizzard + other bar addons arent looked at

local _, ns = ...

-- runs from the ClassAction module in Options.lua, only when its turned on
ns.caFiles = ns.caFiles or {}
ns.caFiles[#ns.caFiles + 1] = function(ca)


local CORNERS = {
    { "TOPLEFT", 1, -1 },
    { "TOPRIGHT", -1, -1 },
    { "BOTTOMLEFT", 1, 1 },
    { "BOTTOMRIGHT", -1, 1 },
}
-- named Itsu:UI buttons. ids arent always back to back so check a fixed range
local NAMES = { "JG13_Button", "JG13_FocusBtn", "JarStickButton" }
local RANGE = 120

local marks = {}  -- button -> corner overlay
local mouse = {}  -- mouse bar buttons, corner icons can be turned off there
local map         -- spell id -> buttons holding it, nil means rescan

local function Slot(b)
    return b.action or tonumber(b:GetAttribute("action"))
end

local function SlotSpell(slot)
    if not slot or slot == 0 then return end
    local kind, id = GetActionInfo(slot)
    if issecretvalue(kind) or issecretvalue(id) then return end
    if kind == "macro" then
        id = GetMacroSpell(id)
    elseif kind ~= "spell" then
        return
    end
    return id
end

local function Add(m, id, b)
    m[id] = m[id] or {}
    table.insert(m[id], b)
end

local function Scan()
    local m = {}
    local function Take(b, slot)
        local id = SlotSpell(slot)
        if not id then return end
        Add(m, id, b)
        -- press ids are already the replacement, a bar can still hold the base spell
        local eff = C_Spell.GetOverrideSpell(id)
        if eff and eff ~= id then Add(m, eff, b) end
    end
    for _, pre in ipairs(NAMES) do
        for i = 1, RANGE do
            local b = _G[pre .. i]
            if b and b:IsShown() then Take(b, Slot(b)) end
        end
    end
    -- mouse bars are plain frames with a .slot
    -- local mb = ca.char.mouseBars and _G.ItsuUIMouseBars
    local mb = _G.ItsuUIMouseBars
    if mb then
        for _, c in ipairs({ mb:GetChildren() }) do
            if c.slot and c.icon and c:IsShown() then
                mouse[c] = true
                Take(c, c.slot)
            end
        end
    end
    map = m
    return m
end

-- after a setting changes what counts as a bar
function ca.RescanBars()
    map = nil
    ca.RepaintAll()
end

function ca.BarButtons(id)
    return (map or Scan())[id]
end

-- true if any of these buttons sits on an Itsu bar
function ca.OnBars(press)
    for _, id in ipairs(press or {}) do
        if ca.BarButtons(id) then return true end
    end
    return false
end

local function Pulse(r, low, dur)
    local ag = r:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(1)
    a:SetToAlpha(low)
    a:SetDuration(dur)
    a:SetSmoothing("IN_OUT")
    return ag
end

-- art sizes vs the button, the art has empty space round it
local GLOW_SCALE = { soft = 1.8, proc = 1.4 }

local function Mark(b)
    local m = marks[b]
    if m then return m end
    -- n has to start at 0, a mark made mid draw missed the reset (for limit nil)
    m = { frame = CreateFrame("Frame", nil, b), n = 0 }
    m.frame:SetAllPoints()
    m.frame:SetFrameLevel(b:GetFrameLevel() + 10)
    for i = 1, 4 do
        local bg = m.frame:CreateTexture(nil, "OVERLAY", nil, 6)
        bg:SetColorTexture(0, 0, 0, 0.95)
        local icon = m.frame:CreateTexture(nil, "OVERLAY", nil, 7)
        icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        bg:SetPoint("TOPLEFT", icon, -1, 1)
        bg:SetPoint("BOTTOMRIGHT", icon, 1, -1)
        m[i] = { bg = bg, icon = icon }
    end
    -- glows, only the picked one shows. soft = old pulsing border art
    m.soft = m.frame:CreateTexture(nil, "OVERLAY", nil, 5)
    m.soft:SetTexture("Interface\\Buttons\\UI-ActionButton-Border")
    m.soft:SetBlendMode("ADD")
    m.soft:SetVertexColor(1, 0.7, 0.2)
    m.soft:SetPoint("CENTER")
    m.soft.anim = Pulse(m.soft, 0.35, 0.6)

    -- proc = blizzards own proc loop, our own texture so their button isnt touched
    m.proc = m.frame:CreateTexture(nil, "OVERLAY", nil, 5)
    m.proc:SetAtlas("UI-HUD-ActionBar-Proc-Loop-Flipbook")
    m.proc:SetPoint("CENTER")
    local ag = m.proc:CreateAnimationGroup()
    ag:SetLooping("REPEAT")
    local fb = ag:CreateAnimation("FlipBook")
    fb:SetDuration(1)
    fb:SetFlipBookRows(6)
    fb:SetFlipBookColumns(5)
    fb:SetFlipBookFrames(30)
    fb:SetFlipBookFrameWidth(0)
    fb:SetFlipBookFrameHeight(0)
    m.proc.anim = ag

    -- border = thick solid amber edge, fast pulse. on m.frame itself so the corner icons stay on top
    -- m.border = CreateFrame("Frame", nil, m.frame)
    local parts, ag = {}, m.frame:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" },
        { "TOPLEFT", "BOTTOMLEFT" }, { "TOPRIGHT", "BOTTOMRIGHT" } }) do
        local t = m.frame:CreateTexture(nil, "OVERLAY", nil, 5)
        t:SetColorTexture(1, 0.62, 0.1, 1)
        t:SetPoint(e[1])
        t:SetPoint(e[2])
        if e[1]:sub(-4) == e[2]:sub(-4) then t:SetWidth(3) else t:SetHeight(3) end
        local a = ag:CreateAnimation("Alpha")
        a:SetTarget(t)
        a:SetFromAlpha(1)
        a:SetToAlpha(0.45)
        a:SetDuration(0.35)
        a:SetSmoothing("IN_OUT")
        parts[#parts + 1] = t
    end
    m.border = { anim = ag }
    function m.border:Show() for _, t in ipairs(parts) do t:Show() end end
    function m.border:Hide() for _, t in ipairs(parts) do t:Hide() end end
    marks[b] = m
    return m
end

local function Fill(m, b, buff)
    for i = 1, m.n do
        if m[i].buff == buff then return end
    end
    if m.n >= 4 then return end
    m.n = m.n + 1
    -- half as wide as the button, 4 of them tile it
    -- local c, s = m[m.n], math.max(6, math.floor(b:GetWidth() / 4 + 0.5))
    local c, s = m[m.n], math.max(8, math.floor(b:GetWidth() / 2 + 0.5))
    local pt = CORNERS[m.n]
    c.buff = buff
    c.icon:SetTexture(ca.Icon(buff))
    c.icon:SetSize(s, s)
    c.icon:ClearAllPoints()
    c.icon:SetPoint(pt[1], m.frame, pt[1], pt[2], pt[3])
    -- mouse bar icons are tiny already, can keep just the glow there
    local show = ca.char.mouseIcons or not mouse[b]
    c.icon:SetShown(show)
    c.bg:SetShown(show)
end

-- redraw every corner from the alerts that are up right now, in data order
function ca.DrawBars(list)
    for _, m in pairs(marks) do m.n = 0 end
    for _, r in ipairs(list) do
        if r.stacks > 0 and r.buff then
            for _, id in ipairs(r.press) do
                for _, b in ipairs(ca.BarButtons(id) or {}) do Fill(Mark(b), b, r.buff) end
            end
        end
    end
    for _, m in pairs(marks) do
        for i = m.n + 1, 4 do
            m[i].buff = nil
            m[i].icon:Hide()
            m[i].bg:Hide()
        end
        m.frame:SetShown(m.n > 0)
        local pick = m.n > 0 and ca.char.barGlow or "off"
        for _, kind in ipairs({ "soft", "proc", "border" }) do
            local g = m[kind]
            if kind == pick then
                local sc = GLOW_SCALE[kind]
                if sc then g:SetSize(m.frame:GetWidth() * sc, m.frame:GetHeight() * sc) end
                g:Show()
                if not g.anim:IsPlaying() then g.anim:Play() end
            else
                g.anim:Stop()
                g:Hide()
            end
        end
    end
end

-- bars page with forms, stances, vehicles and drags. rescan once things settle
local ev = CreateFrame("Frame")
local queued
for _, e in ipairs({ "ACTIONBAR_SLOT_CHANGED", "ACTIONBAR_PAGE_CHANGED", "UPDATE_BONUS_ACTIONBAR",
    "UPDATE_SHAPESHIFT_FORM", "UPDATE_MACROS", "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED" }) do
    ev:RegisterEvent(e)
end
ev:SetScript("OnEvent", function()
    map = nil
    if queued then return end
    queued = true
    C_Timer.After(0.15, function()
        queued = false
        if ca.RepaintAll then ca.RepaintAll() end
    end)
end)

end
