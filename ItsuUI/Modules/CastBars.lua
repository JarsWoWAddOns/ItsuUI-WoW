-- Itsu:UI: player + target cast bars. thin (spell name over a hairline bar) or the old boxed look

local _, ns = ...

ns.RegisterModule("cast", "Cast Bars", function()

local playerCastbar, targetCastbar
local JarsCastbarDB = ns.db.cast
local FLAT = "Interface\\Buttons\\WHITE8X8"
local GAP = 3
local LABEL = { player = "Player Cast Bar", target = "Target Cast Bar" }
local QUESTION = "Interface\\Icons\\INV_Misc_QuestionMark"

-- per bar settings, the old flat keys (playerY, targetY, width) seed them once
local BAR_DEFAULTS = { x = 0, thinH = 6, boxH = 24, textSize = 12, icon = true, time = true }
local OLD_Y = { player = -200, target = -135 }

local function InitDB()
    if JarsCastbarDB.showTarget == nil then JarsCastbarDB.showTarget = true end
    JarsCastbarDB.style = JarsCastbarDB.style or "thin"
    for key, y in pairs(OLD_Y) do
        local s = JarsCastbarDB[key] or {}
        JarsCastbarDB[key] = s
        if s.y == nil then s.y = JarsCastbarDB[key .. "Y"] or y end
        if s.width == nil then s.width = JarsCastbarDB.width or 200 end
        for k, v in pairs(BAR_DEFAULTS) do
            if s[k] == nil then s[k] = v end
        end
    end
end

local function Thin()
    return JarsCastbarDB.style == "thin"
end

-- remaining time as "2.3", same as the old string.format
local timeFormatter = C_StringUtil.CreateNumericRuleFormatter()
timeFormatter:AddBreakpoint({ threshold = 0, format = "%.1f" })

-- 1px black edge on all four sides, no size math
local function AddEdges(f)
    local function edge(p1, p2, w, h)
        local t = f:CreateTexture(nil, "BORDER")
        t:SetColorTexture(0, 0, 0, 1)
        t:SetPoint(p1)
        t:SetPoint(p2)
        if w then t:SetWidth(w) end
        if h then t:SetHeight(h) end
    end
    edge("TOPLEFT", "TOPRIGHT", nil, 1)
    edge("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
    edge("TOPLEFT", "BOTTOMLEFT", 1, nil)
    edge("TOPRIGHT", "BOTTOMRIGHT", 1, nil)
end

local function CreateCastbar(unit)
    local frame = CreateFrame("Frame", "JarsCastbar_" .. unit, UIParent)
    frame:SetFrameStrata("MEDIUM")
    frame:SetMovable(true)
    frame:SetClampedToScreen(true)

    -- boxed look only
    frame.Bg = frame:CreateTexture(nil, "BACKGROUND")
    frame.Bg:SetAllPoints()
    frame.Bg:SetColorTexture(0, 0, 0, 0.7)
    -- plain 1px edges, the backdrop template's OnSizeChanged did math on a secret width
    frame.Border = CreateFrame("Frame", nil, frame)
    frame.Border:SetAllPoints()
    AddEdges(frame.Border)

    frame.Bar = CreateFrame("StatusBar", nil, frame)
    frame.Bar:SetMinMaxValues(0, 1)
    frame.Bar:SetValue(0)
    -- faint track behind the thin bar, same as the hairline unit frames
    frame.Bar.bg = frame.Bar:CreateTexture(nil, "BACKGROUND")
    frame.Bar.bg:SetAllPoints()
    frame.Bar.bg:SetTexture(FLAT)
    frame.Bar.bg:SetVertexColor(1, 1, 1, 0.08)

    frame.Text = frame.Bar:CreateFontString(nil, "OVERLAY")
    frame.Text:SetWordWrap(false)
    frame.Text:SetTextColor(1, 1, 1)
    frame.Time = frame.Bar:CreateFontString(nil, "OVERLAY")
    frame.Time:SetTextColor(1, 1, 1)

    frame.Icon = frame:CreateTexture(nil, "ARTWORK")
    frame.Icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    frame.IconBorder = CreateFrame("Frame", nil, frame)
    frame.IconBorder:SetPoint("TOPLEFT", frame.Icon, "TOPLEFT", -1, 1)
    frame.IconBorder:SetPoint("BOTTOMRIGHT", frame.Icon, "BOTTOMRIGHT", 1, -1)
    AddEdges(frame.IconBorder)

    -- empower stage pips, they stretch to the bar so height doesnt matter
    frame.stagePips = {}
    for i = 1, 4 do
        local pip = frame.Bar:CreateTexture(nil, "OVERLAY")
        pip:SetWidth(2)
        pip:SetColorTexture(0, 0, 0, 0.8)
        pip:Hide()
        frame.stagePips[i] = pip
    end

    -- time text drives itself off the duration obj
    frame.timeBinding = C_DurationUtil.CreateDurationTextBinding()
    frame.timeBinding:SetFormatter(timeFormatter)
    frame.timeBinding:SetFontString(frame.Time)
    frame.timeBinding:SetEnabled(true)

    frame.unit = unit
    frame.casting = false
    frame.channeling = false
    frame.empowering = false
    frame.castBarID = nil
    frame.duration = nil
    frame.stagePcts = nil

    return frame
end

-- thin: name + time on a row above the bar. player reads left to right, target is mirrored
local function Layout(f)
    local s, thin, mirror = JarsCastbarDB[f.unit], Thin(), f.unit == "target"
    local h = thin and s.thinH or s.boxH
    local row = s.textSize + 2
    local tex = (thin and not JarsCastbarDB.sharedTexture) and FLAT or ns.GetTexture()
    local font = ns.GetFont()

    f.Bar:SetStatusBarTexture(tex)
    f.Bg:SetShown(not thin)
    f.Border:SetShown(not thin)
    f.Bar.bg:SetShown(thin)
    for _, fs in ipairs({ f.Text, f.Time }) do
        -- fs:SetFont(font, 12, "OUTLINE")
        fs:SetFont(font, s.textSize, thin and "" or "OUTLINE")
        fs:SetShadowColor(0, 0, 0, 1)
        fs:SetShadowOffset(thin and 1 or 0, thin and -1 or 0)
        fs:ClearAllPoints()
    end
    local nameW = s.width - (s.time and s.textSize * 3 or 0)

    f.Bar:ClearAllPoints()
    if thin then
        f:SetSize(s.width, row + GAP + h)
        f.Bar:SetPoint("BOTTOMLEFT")
        f.Bar:SetPoint("BOTTOMRIGHT")
        f.Bar:SetHeight(h)
        local near, far = mirror and "RIGHT" or "LEFT", mirror and "LEFT" or "RIGHT"
        f.Text:SetPoint("BOTTOM" .. near, f.Bar, "TOP" .. near, 0, GAP)
        f.Time:SetPoint("BOTTOM" .. far, f.Bar, "TOP" .. far, 0, GAP)
        f.Text:SetJustifyH(near)
        f.Text:SetWidth(nameW)
    else
        f:SetSize(s.width, h)
        f.Bar:SetPoint("TOPLEFT", 2, -2)
        f.Bar:SetPoint("BOTTOMRIGHT", -2, 2)
        f.Text:SetPoint("LEFT", f.Bar, "LEFT", 4, 0)
        f.Time:SetPoint("RIGHT", f.Bar, "RIGHT", -4, 0)
        f.Text:SetJustifyH("LEFT")
        f.Text:SetWidth(nameW - 8)
    end
    f.Time:SetShown(s.time)

    -- icon spans the whole bar, out on the side the name starts from
    local size = thin and (row + GAP + h) or (h - 4)
    f.Icon:SetSize(size, size)
    f.Icon:ClearAllPoints()
    if thin and mirror then
        f.Icon:SetPoint("LEFT", f, "RIGHT", 6, 0)
    else
        f.Icon:SetPoint("RIGHT", f, "LEFT", thin and -6 or -4, 0)
    end
    f.Icon:SetShown(s.icon)
    f.IconBorder:SetShown(s.icon)

    f:ClearAllPoints()
    f:SetPoint("TOP", UIParent, "CENTER", s.x, s.y)
end

local function LayoutAll()
    Layout(playerCastbar)
    Layout(targetCastbar)
end

local GREY = CreateColor(0.7, 0.7, 0.7)
local CAST_COLOR = CreateColor(1.0, 0.7, 0.0)
local CHANNEL_COLOR = CreateColor(0.0, 1.0, 0.0)
local ELAPSED = Enum.StatusBarTimerDirection.ElapsedTime
local REMAINING = Enum.StatusBarTimerDirection.RemainingTime
local SMOOTHING = Enum.StatusBarInterpolation.Immediate

local STAGE_COLORS = {
    { 0.2, 0.5, 0.8 },  -- Dark blue
    { 0.3, 0.7, 1.0 },  -- Medium blue
    { 0.5, 0.8, 1.0 },  -- Bright blue
    { 0.7, 0.6, 1.0 },  -- Purple
}

local CAST_EVENTS = {
    "UNIT_SPELLCAST_START",
    "UNIT_SPELLCAST_STOP",
    "UNIT_SPELLCAST_FAILED",
    "UNIT_SPELLCAST_INTERRUPTED",
    "UNIT_SPELLCAST_DELAYED",
    "UNIT_SPELLCAST_CHANNEL_START",
    "UNIT_SPELLCAST_CHANNEL_STOP",
    "UNIT_SPELLCAST_CHANNEL_UPDATE",
    "UNIT_SPELLCAST_INTERRUPTIBLE",
    "UNIT_SPELLCAST_NOT_INTERRUPTIBLE",
    "UNIT_SPELLCAST_EMPOWER_START",
    "UNIT_SPELLCAST_EMPOWER_STOP",
    "UNIT_SPELLCAST_EMPOWER_UPDATE",
}

-- where castBarID sits in the payload after unit, its always the last arg
local CASTBAR_ID_ARG = {
    UNIT_SPELLCAST_STOP = 3,
    UNIT_SPELLCAST_FAILED = 3,
    UNIT_SPELLCAST_DELAYED = 3,
    UNIT_SPELLCAST_CHANNEL_UPDATE = 3,
    UNIT_SPELLCAST_EMPOWER_UPDATE = 3,
    UNIT_SPELLCAST_INTERRUPTED = 4,
    UNIT_SPELLCAST_CHANNEL_STOP = 4,
    UNIT_SPELLCAST_EMPOWER_STOP = 5,
}

local function RegisterCastEvents(frame, unit)
    for _, event in ipairs(CAST_EVENTS) do
        frame:RegisterUnitEvent(event, unit)
    end
end

-- secret means its there, we just cant look at it
local function HasValue(v)
    return issecretvalue(v) or v ~= nil
end

local function IsOurCast(self, castBarID)
    return castBarID == nil or self.castBarID == nil or castBarID == self.castBarID
end

local function ClearCast(self)
    self.casting = false
    self.channeling = false
    self.empowering = false
    self.castBarID = nil
    self.duration = nil
    self.stagePcts = nil
    for i = 1, 4 do
        self.stagePips[i]:Hide()
    end
end

-- while Unlock Frames is on an idle bar stays up as a dummy so it can be dragged
local function WantsPreview(self)
    return ns.db.general.unlocked and (self.unit == "player" or JarsCastbarDB.showTarget)
end

local function ShowPreview(self)
    self.preview = true
    self.timeBinding:SetEnabled(false)
    self.Bar:SetMinMaxValues(0, 1)
    self.Bar:SetValue(0.6)
    self.Bar:SetStatusBarColor(CAST_COLOR:GetRGB())
    self.Text:SetText(LABEL[self.unit])
    self.Time:SetText("1.5")
    self.Icon:SetTexture(QUESTION)
    self:Show()
end

local function EndCast(self)
    ClearCast(self)
    if WantsPreview(self) then
        ShowPreview(self)
    else
        self.preview = nil
        self:Hide()
    end
end

local function SetTimer(self, duration, direction)
    if not HasValue(duration) then return end
    self.duration = duration
    self.Bar:SetTimerDuration(duration, SMOOTHING, direction)
    self.timeBinding:SetDuration(duration)
end

local function SetInterruptColor(self, notInterruptible, color)
    -- can be nil sometimes, api wants a real bool
    if not issecretvalue(notInterruptible) then
        notInterruptible = notInterruptible and true or false
    end
    self.Bar:GetStatusBarTexture():SetVertexColorFromBoolean(notInterruptible, GREY, color)
end

-- pip at the end of each stage, last entry is the hold so no pip there
local function PlaceStagePips(self)
    local pcts = UnitEmpoweredStagePercentages(self.unit)
    if not pcts or issecretvalue(pcts[1]) then return end
    self.stagePcts = pcts

    local width = self.Bar:GetWidth()
    local cumulative = 0
    for i = 1, #pcts - 1 do
        cumulative = cumulative + pcts[i]
        local pip = self.stagePips[i]
        if pip and cumulative > 0 and cumulative < 1 then
            pip:ClearAllPoints()
            pip:SetPoint("BOTTOM", self.Bar, "BOTTOMLEFT", width * cumulative, 0)
            pip:SetPoint("TOP", self.Bar, "TOPLEFT", width * cumulative, 0)
            pip:Show()
        end
    end
end

-- picks up whatever the unit is doing right now, cast/channel/empower
local function StartCast(self)
    local unit = self.unit
    ClearCast(self)

    local name, text, texture, _, _, _, _, notInterruptible, _, castBarID = UnitCastingInfo(unit)
    local isEmpowered, numStages, duration, direction, color
    if HasValue(name) then
        self.casting = true
        duration, direction, color = UnitCastingDuration(unit), ELAPSED, CAST_COLOR
    else
        name, text, texture, _, _, _, notInterruptible, _, isEmpowered, numStages, castBarID = UnitChannelInfo(unit)
        if not HasValue(name) then
            EndCast(self)
            return
        end
        if isEmpowered then
            -- includes hold at max by default
            self.empowering = true
            duration, direction = UnitEmpoweredChannelDuration(unit), ELAPSED
        else
            self.channeling = true
            duration, direction, color = UnitChannelDuration(unit), REMAINING, CHANNEL_COLOR
        end
    end

    if not HasValue(duration) then
        EndCast(self)
        return
    end

    self.preview = nil
    self.timeBinding:SetEnabled(true)
    self.castBarID = castBarID
    SetTimer(self, duration, direction)
    self.Text:SetText(text)
    self.Icon:SetTexture(texture)

    if self.empowering then
        -- Blue color for empower
        self.Bar:SetStatusBarColor(0.3, 0.7, 1.0)
        self:Show()
        -- pips after show so width is good
        if numStages and numStages > 0 then
            PlaceStagePips(self)
        end
    else
        SetInterruptColor(self, notInterruptible, color)
        self:Show()
    end
end

local function OnUpdate(self)
    if self.preview then return end
    if not self.casting and not self.channeling and not self.empowering then
        self:Hide()
        return
    end

    -- stage colors, only when progress is readable (the player basically)
    if self.empowering and self.stagePcts and not issecretvalue(self.duration) then
        local elapsed = self.duration:GetElapsedPercent()
        if issecretvalue(elapsed) then return end

        local cumulative, stage = 0, #self.stagePcts
        for i, pct in ipairs(self.stagePcts) do
            cumulative = cumulative + pct
            if elapsed < cumulative then
                stage = i - 1
                break
            end
        end
        self.Bar:SetStatusBarColor(unpack(STAGE_COLORS[math.min(stage, 3) + 1]))
    end
end

local function OnEvent(self, event, unit, ...)
    if unit ~= self.unit then return end

    local idx = CASTBAR_ID_ARG[event]
    local castBarID = idx and (select(idx, ...))

    if event == "UNIT_SPELLCAST_START" or event == "UNIT_SPELLCAST_CHANNEL_START" or event == "UNIT_SPELLCAST_EMPOWER_START" then
        StartCast(self)

    elseif event == "UNIT_SPELLCAST_STOP" or event == "UNIT_SPELLCAST_FAILED" or event == "UNIT_SPELLCAST_INTERRUPTED"
        or event == "UNIT_SPELLCAST_CHANNEL_STOP" or event == "UNIT_SPELLCAST_EMPOWER_STOP" then
        -- failed spam press has a diff id, ignore it
        if not IsOurCast(self, castBarID) then return end

        -- Don't hide if we're channeling and the channel is still active
        if (self.channeling or self.empowering) and event ~= "UNIT_SPELLCAST_CHANNEL_STOP" and event ~= "UNIT_SPELLCAST_EMPOWER_STOP" then
            if HasValue(UnitChannelInfo(unit)) then return end
        end
        EndCast(self)

    elseif event == "UNIT_SPELLCAST_DELAYED" then
        if self.casting and IsOurCast(self, castBarID) then
            SetTimer(self, UnitCastingDuration(unit), ELAPSED)
        end

    elseif event == "UNIT_SPELLCAST_CHANNEL_UPDATE" then
        if self.channeling and IsOurCast(self, castBarID) then
            SetTimer(self, UnitChannelDuration(unit), REMAINING)
        end

    elseif event == "UNIT_SPELLCAST_EMPOWER_UPDATE" then
        if self.empowering and IsOurCast(self, castBarID) then
            SetTimer(self, UnitEmpoweredChannelDuration(unit), ELAPSED)
        end

    elseif event == "UNIT_SPELLCAST_INTERRUPTIBLE" then
        self.Bar:SetStatusBarColor(self.channeling and 0.0 or 1.0, self.channeling and 1.0 or 0.7, 0.0)

    elseif event == "UNIT_SPELLCAST_NOT_INTERRUPTIBLE" then
        self.Bar:SetStatusBarColor(0.7, 0.7, 0.7)
    end
end

-- dragged spot saved as TOP off screen center, same anchor the sliders use
local function AddDrag(f)
    f:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local s = JarsCastbarDB[self.unit]
        local cx = (self:GetLeft() + self:GetRight()) / 2
        local ux, uy = UIParent:GetCenter()
        s.x = math.floor(cx - ux + 0.5)
        s.y = math.floor(self:GetTop() - uy + 0.5)
        Layout(self)
    end)
    ns.AddDragTab(f, LABEL[f.unit], function() return f.unit == "player" or JarsCastbarDB.showTarget end)
end

local function CreatePlayerCastbar()
    playerCastbar = CreateCastbar("player")
    playerCastbar:SetScript("OnUpdate", OnUpdate)
    playerCastbar:SetScript("OnEvent", OnEvent)
    RegisterCastEvents(playerCastbar, "player")
    playerCastbar:Hide()
end

local function RegisterTargetEvents()
    targetCastbar:RegisterEvent("PLAYER_TARGET_CHANGED")
    RegisterCastEvents(targetCastbar, "target")
end

local function CreateTargetCastbar()
    targetCastbar = CreateCastbar("target")
    targetCastbar:SetScript("OnUpdate", OnUpdate)
    targetCastbar:SetScript("OnEvent", function(self, event, ...)
        if event == "PLAYER_TARGET_CHANGED" then
            -- clears old state + checks new target for cast/channel/empower
            StartCast(self)
        else
            OnEvent(self, event, ...)
        end
    end)

    if JarsCastbarDB.showTarget then
        RegisterTargetEvents()
    end
    targetCastbar:Hide()
end

-- blizz target bar, only hidden while ours is on
local function SetBlizzardTargetBarHidden(hide)
    local bar = TargetFrameSpellBar
    if not bar then return end

    if hide then
        bar:UnregisterAllEvents()
        bar:Hide()
    else
        -- same stuff TargetFrame + CastingBarMixin:SetUnit register
        RegisterCastEvents(bar, "target")
        bar:RegisterEvent("PLAYER_ENTERING_WORLD")
        bar:RegisterEvent("PLAYER_TARGET_CHANGED")
        bar:RegisterEvent("CVAR_UPDATE")
        bar:RegisterEvent("VARIABLES_LOADED")
        bar:SetAlpha(1)
    end
end

local function ToggleTargetCastbar(show)
    JarsCastbarDB.showTarget = show
    if not targetCastbar then return end

    if show then
        RegisterTargetEvents()
        SetBlizzardTargetBarHidden(true)
        StartCast(targetCastbar)
    else
        targetCastbar:UnregisterAllEvents()
        ClearCast(targetCastbar)
        targetCastbar.preview = nil
        targetCastbar:Hide()
        SetBlizzardTargetBarHidden(false)
    end
    ns.SyncDragTabs()
end

-- unlock flipped: idle bars turn into dummies or go away
local function SyncPreview()
    for _, f in ipairs({ playerCastbar, targetCastbar }) do
        if not (f.casting or f.channeling or f.empowering) and (f.preview or WantsPreview(f)) then
            EndCast(f)
        end
    end
end

local function HideBlizzardCastbars()
    -- oUF way, edit mode still shows it but it hides again on exit
    if PlayerCastingBarFrame then
        PlayerCastingBarFrame:UnregisterAllEvents()
        PlayerCastingBarFrame:Hide()
    end

    if JarsCastbarDB.showTarget then
        SetBlizzardTargetBarHidden(true)
    end
end

ns.RegisterPanel(40.5, "Cast Bars", function(b)
    b:Header("Look")
    b:Toggle("Style", { { "Thin", "thin" }, { "Boxed", "boxed" } },
        function() return JarsCastbarDB.style end,
        function(v) JarsCastbarDB.style = v; LayoutAll(); b:Refresh() end)
    b:Check("Use the shared bar texture on the thin style",
        function() return JarsCastbarDB.sharedTexture end,
        function(v) JarsCastbarDB.sharedTexture = v; LayoutAll() end)
    b:Note("Thin puts the spell name above the bar, left side for you and right side for your target. Bar height is kept per style. Turn on Unlock Frames in General to drag the bars.")

    for _, key in ipairs({ "player", "target" }) do
        -- looked up every time, reset swaps the table out
        local function S() return JarsCastbarDB[key] end
        local f = key == "player" and playerCastbar or targetCastbar
        local function Opt(k)
            return function() return S()[k] end, function(v) S()[k] = v; Layout(f) end
        end
        b:Header(key == "player" and "Player" or "Target")
        if key == "target" then
            b:Check("Show Target Cast Bar  (replaces Blizzard's)",
                function() return JarsCastbarDB.showTarget end,
                ToggleTargetCastbar)
        end
        b:Slider("Width", 100, 600, 10, Opt("width"))
        b:Slider("Bar Height", 2, 40, 1,
            function() return Thin() and S().thinH or S().boxH end,
            function(v)
                if Thin() then S().thinH = v else S().boxH = v end
                Layout(f)
            end)
        b:Slider("Text Size", 8, 20, 1, Opt("textSize"))
        b:Slider("Left / Right", -1000, 1000, 1, Opt("x"))
        b:Slider("Up / Down", -600, 600, 1, Opt("y"))
        b:Check("Show the spell icon", Opt("icon"))
        b:Check("Show the time left", Opt("time"))
    end

    b:Buttons({ { "Reset to Defaults", function()
        for _, k in ipairs({ "player", "target", "style", "sharedTexture", "playerY", "targetY", "width" }) do
            JarsCastbarDB[k] = nil
        end
        InitDB()
        ToggleTargetCastbar(true)
        LayoutAll()
        b:Refresh()
    end, 160 } })
end, "Unit Frames")

SLASH_JARSCASTBAR1 = "/jarscastbar"
SLASH_JARSCASTBAR2 = "/jcb"
SlashCmdList["JARSCASTBAR"] = function() ns.OpenConfig("Cast Bars") end

InitDB()
CreatePlayerCastbar()
CreateTargetCastbar()
AddDrag(playerCastbar)
AddDrag(targetCastbar)
LayoutAll()
ns.OnShared(function()
    LayoutAll()
    SyncPreview()
end)

local initFrame = CreateFrame("Frame")
initFrame:RegisterEvent("PLAYER_ENTERING_WORLD")
initFrame:SetScript("OnEvent", function()
    HideBlizzardCastbars()
    SyncPreview()
end)

end)
