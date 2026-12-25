-- Itsu:UI: totem bar. totems, monk statues, anything blizz puts in a totem slot.
-- blizzards own totem frame hangs off the PlayerFrame, which unit frames turn off. right click dismisses

local _, ns = ...

ns.RegisterModule("totems", "Totem Bar  (statues + totems, right click to dismiss)", function()

ns.db.totems = ns.db.totems or {}
local S = ns.db.totems
local DEFAULTS = {
    size = 30,
    spacing = 4,
    layout = "horizontal",
    showTimer = true,
    -- left of the player frame
    position = { point = "RIGHT", rel = "BOTTOM", x = -395, y = 177 },
}
for k, v in pairs(DEFAULTS) do
    if S[k] == nil then S[k] = type(v) == "table" and CopyTable(v) or v end
end

local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"
local _, class = UnitClass("player")
local ORDER = (class == "SHAMAN" and SHAMAN_TOTEM_PRIORITIES) or STANDARD_TOTEM_PRIORITIES or { 1, 2, 3, 4 }
local NUM = math.min(MAX_TOTEMS or 4, #ORDER)

local bar = CreateFrame("Frame", "ItsuUITotemBar", UIParent)
bar:SetMovable(true)
bar:SetClampedToScreen(true)

local btns = {}
for i = 1, NUM do
    local b = CreateFrame("Button", "ItsuUITotem" .. i, bar, "SecureActionButtonTemplate")
    b.slot = ORDER[i]
    -- b:RegisterForClicks("RightButtonUp")
    -- addon secure buttons count as key presses, so with "cast on key down" on they only fire
    -- on the down. register both, only one of them ever acts
    b:RegisterForClicks("AnyUp", "AnyDown")
    b:SetAttribute("type2", "destroytotem")
    b:SetAttribute("totem-slot", b.slot)
    b.edge = b:CreateTexture(nil, "BACKGROUND")
    b.edge:SetPoint("TOPLEFT", -1, 1)
    b.edge:SetPoint("BOTTOMRIGHT", 1, -1)
    b.edge:SetColorTexture(0, 0, 0, 0.85)
    b.icon = b:CreateTexture(nil, "ARTWORK")
    b.icon:SetAllPoints()
    b.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    b.cd = CreateFrame("Cooldown", nil, b, "CooldownFrameTemplate")
    b.cd:SetAllPoints()
    b.cd:SetReverse(true)
    b.cd:SetDrawEdge(false)
    b.cd:SetDrawBling(false)
    b.cd:SetCountdownAbbrevThreshold(0)
    b.cdText = b.cd:GetCountdownFontString()
    b:SetScript("OnEnter", function(self)
        if not self.on then return end
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:SetTotem(self.slot)
        -- GameTooltip:AddLine("Right click to dismiss", 0.6, 0.6, 0.6)
        GameTooltip:AddLine("Left click to target, right click to dismiss", 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    btns[i] = b
end

-- secure buttons, so size + spot only out of combat
local function Layout()
    ns.RunWhenSafe("totemLayout", function()
        local size, gap, down = S.size, S.spacing, S.layout == "vertical"
        for i, b in ipairs(btns) do
            b:SetSize(size, size)
            b:ClearAllPoints()
            if down then
                b:SetPoint("TOPLEFT", 0, -(i - 1) * (size + gap))
            else
                b:SetPoint("TOPLEFT", (i - 1) * (size + gap), 0)
            end
            if b.cdText then b.cdText:SetFont(ns.GetFont(), math.max(8, math.floor(size * 0.42)), "OUTLINE") end
            b.cd:SetHideCountdownNumbers(not S.showTimer)
        end
        local long = NUM * (size + gap) - gap
        bar:SetSize(down and size or long, down and long or size)
        local p = S.position
        bar:ClearAllPoints()
        bar:SetPoint(p.point, UIParent, p.rel or p.point, p.x, p.y)
    end)
end

-- the slot can come back secret, then we cant tell if its empty so it just shows
-- left click targets it. theres no secure "target totem" action, so its a /targetexact macro,
-- and attributes only change out of combat. statues keep their name so thats fine
local function SetTargetMacro(b, name)
    if InCombatLockdown() then return end
    if name then
        b:SetAttribute("type1", "macro")
        b:SetAttribute("macrotext1", "/targetexact " .. name)
    else
        b:SetAttribute("type1", nil)
        b:SetAttribute("macrotext1", nil)
    end
end

local function UpdateSlot(b)
    local have, name, start, dur, icon = GetTotemInfo(b.slot)
    local secret = issecretvalue(have)
    if secret then
        b.on = true
    else
        b.on = have and dur and dur > 0 or false
        SetTargetMacro(b, b.on and name ~= "" and name or nil)
    end
    if b.on then
        b.icon:SetTexture(icon)
        -- b.cd:SetCooldownFromDurationObject(GetTotemDuration(b.slot))
        -- can come back empty, then the plain numbers if we can read them
        local d = GetTotemDuration and GetTotemDuration(b.slot)
        if d then
            b.cd:SetCooldownFromDurationObject(d)
        elseif not secret then
            b.cd:SetCooldown(start, dur)
        else
            b.cd:Clear()
        end
        b:SetAlpha(1)
    elseif ns.db.general.unlocked then
        b.icon:SetTexture(QUESTION)
        b.cd:Clear()
        b:SetAlpha(0.5)
    else
        b.cd:Clear()
        b:SetAlpha(0)
    end
end

-- empty ones get hidden out of combat so they dont eat clicks. a hidden secure button
-- cant come back in combat, so everything shows right before combat starts
local function ShowEmpty(all)
    if InCombatLockdown() then return end
    for _, b in ipairs(btns) do b:SetShown(all or b.on or ns.db.general.unlocked) end
end

local function UpdateAll()
    for _, b in ipairs(btns) do UpdateSlot(b) end
    ShowEmpty(false)
end

bar:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local cx, cy = self:GetCenter()
    local ux, uy = UIParent:GetCenter()
    S.position = { point = "CENTER", rel = "CENTER", x = math.floor(cx - ux + 0.5), y = math.floor(cy - uy + 0.5) }
    Layout()
end)
bar.dragTab = ns.AddDragTab(bar, "Totems")

-- blizzards copy would double up when unit frames are off
ns.RunWhenSafe("blizzTotems", function()
    if TotemFrame then
        TotemFrame:UnregisterAllEvents()
        TotemFrame:Hide()
    end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_TOTEM_UPDATE")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_REGEN_DISABLED" then
        ShowEmpty(true)
    else
        UpdateAll()
    end
end)

ns.OnShared(function()
    Layout()
    UpdateAll()
end)

Layout()
UpdateAll()

ns.RegisterPanel(40.17, "Totems", function(b)
    b:Header("Totem Bar")
    b:Note("Totems, monk statues and anything else the game puts in a totem slot. Left click one to target it, right click to dismiss it. Targeting goes by name and only updates out of combat, so a totem dropped mid fight can be dismissed but not targeted til the fight ends. Move the bar with Unlock Frames on General.")
    b:Slider("Icon size", 20, 56, 1, function() return S.size end, function(v) S.size = v; Layout() end)
    b:Slider("Spacing", 0, 20, 1, function() return S.spacing end, function(v) S.spacing = v; Layout() end)
    b:Toggle("Grows", { { "Across", "horizontal" }, { "Down", "vertical" } },
        function() return S.layout end,
        function(v) S.layout = v; Layout() end)
    b:Check("Show time left", function() return S.showTimer end, function(v) S.showTimer = v; Layout() end)
    b:Buttons({ { "Reset position", function()
        S.position = CopyTable(DEFAULTS.position)
        Layout()
    end, 160 } })
end, "Unit Frames")

end)
