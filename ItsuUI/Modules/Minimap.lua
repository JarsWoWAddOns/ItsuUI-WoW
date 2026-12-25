-- Itsu:UI minimap. square map tight in the top right, zone + clock on a strip under it.
-- blizzards own zone text, clock, mail, calendar, landing page + addon buttons get moved onto it,
-- so their clicks and tooltips are still theirs

local _, ns = ...

ns.RegisterModule("minimap", "Minimap  (square, top right)", function()

ns.db.minimap = ns.db.minimap or {}
local DB = ns.db.minimap
local DEFAULTS = {
    size = 180,
    scale = 1,
    x = -6,             -- from the top right corner
    y = -6,
    showClock = true,
    showZone = true,
}
for k, v in pairs(DEFAULTS) do
    if DB[k] == nil then DB[k] = v end
end

local FLAT = "Interface\\Buttons\\WHITE8X8"
-- masks want a file id now, path strings get ignored and it stays round
local SQUARE_MASK = 130937  -- interface/chatframe/chatframebackground
local STRIP_H = 20
local CLOCK_W = 46
local GAP = 4

local cluster = MinimapCluster
local zone = cluster.ZoneTextButton
local track = cluster.Tracking
local clock
local taken = false

-- libdbicon and the rest read this to put their buttons on the edge
function GetMinimapShape() return "SQUARE" end

-------------------------------------------------------------------------------
-- our frames: holder (moves), strip under the map, hairline on top, shadow under
-------------------------------------------------------------------------------

local holder = CreateFrame("Frame", "ItsuUIMinimap", UIParent)
holder:SetFrameStrata("LOW")
holder:SetClampedToScreen(true)
holder:SetMovable(true)
holder:SetSize(DB.size, DB.size)

-- own frame in BACKGROUND so it stays under hybrid minimap (BACKGROUND, level 100)
local shade = CreateFrame("Frame", nil, holder)
shade:SetAllPoints()
shade:SetFrameStrata("BACKGROUND")
shade:SetFrameLevel(1)
local shadow = ns.Shape(shade, "shadow", "BACKGROUND", 0, 0, 0, 1)
shadow:SetPoint("TOPLEFT", -18, 14)
shadow:SetPoint("BOTTOMRIGHT", 18, -22)

local strip = CreateFrame("Frame", nil, holder)
strip:SetPoint("TOPLEFT", Minimap, "BOTTOMLEFT")
strip:SetPoint("TOPRIGHT", Minimap, "BOTTOMRIGHT")
strip:SetHeight(STRIP_H)
local fill = strip:CreateTexture(nil, "BACKGROUND")
fill:SetAllPoints()
fill:SetColorTexture(0.06, 0.06, 0.075, 0.82)

-- square hairline round the whole block, plus one between map and strip
local edge = CreateFrame("Frame", nil, holder)
edge:SetAllPoints()
local function Hairline(p1, rel1, p2, rel2, across, alpha)
    local t = edge:CreateTexture(nil, "OVERLAY")
    t:SetColorTexture(1, 1, 1, alpha)
    t:SetPoint(p1, rel1, p1)
    t:SetPoint(p2, rel2, p2)
    if across then t:SetHeight(1) else t:SetWidth(1) end
    return t
end
Hairline("TOPLEFT", holder, "TOPRIGHT", holder, true, 0.14)
Hairline("BOTTOMLEFT", holder, "BOTTOMRIGHT", holder, true, 0.14)
Hairline("TOPLEFT", holder, "BOTTOMLEFT", holder, false, 0.14)
Hairline("TOPRIGHT", holder, "BOTTOMRIGHT", holder, false, 0.14)
local divider = Hairline("TOPLEFT", strip, "TOPRIGHT", strip, true, 0.08)

-------------------------------------------------------------------------------
-- chips: our slot frames down the left edge, blizzards button sits in the middle of one.
-- only the ones with something to say show
-------------------------------------------------------------------------------

local chips = {}

local function AddChip(frame, w, h, on, glass)
    local slot = CreateFrame("Frame", nil, holder)
    slot:SetSize(w, h)
    if glass then ns.Glass(slot, 0.82, "round") end
    local c = { frame = frame, slot = slot, on = on, h = h }
    chips[#chips + 1] = c
    return c
end

local function Stack()
    local y = 0
    for _, c in ipairs(chips) do
        local on = c.on()
        c.slot:SetShown(on)
        if on then
            if c.width then c.slot:SetWidth(c.width()) end
            c.slot:ClearAllPoints()
            c.slot:SetPoint("TOPRIGHT", Minimap, "TOPLEFT", -6, -y)
            y = y + c.h + GAP
        end
    end
end

-- blizzard re-anchors some of these (edit mode header setting, landing page icon swaps)
local function Dock()
    if not taken then return end
    zone:ClearAllPoints()
    zone:SetPoint("LEFT", strip, "LEFT", 6, 0)
    zone:SetPoint("RIGHT", strip, "RIGHT", -(DB.showClock and clock and CLOCK_W + 8 or 6), 0)
    zone:SetHeight(16)
    if clock then
        clock:ClearAllPoints()
        clock:SetPoint("RIGHT", strip, "RIGHT", -4, 0)
    end
    -- invisible, just where the tracking menu hangs from
    track:ClearAllPoints()
    track:SetPoint("TOPLEFT", Minimap, "TOPLEFT")
    for _, c in ipairs(chips) do
        c.frame:ClearAllPoints()
        c.frame:SetPoint(c.point or "CENTER", c.slot, c.point or "CENTER", c.dx or 0, 0)
    end
    if cluster.InstanceDifficulty then cluster.InstanceDifficulty:SetFlipped(false) end
end

-------------------------------------------------------------------------------
-- layout
-------------------------------------------------------------------------------

local function Fonts()
    MinimapZoneText:SetFont(ns.GetFont(), 12, "")
    if clock then TimeManagerClockTicker:SetFont(ns.GetFont(), 12, "") end
end

local function ShowParts()
    if not taken then return end
    -- blizz hides the zone text in instances under one game rule, live only
    local rule = GameRulesUtil.ShouldShowZoneTextAboveMiniMap
    zone:SetShown(DB.showZone and (not rule or rule()))
    if clock then clock:SetShown(DB.showClock) end
    strip:SetShown(DB.showClock or DB.showZone)
    divider:SetShown(DB.showClock or DB.showZone)
end

-- the itsu + error buttons: angle goes to the square's edge, not a circle
local placed = {}
local function PlaceIcon(icon, angle)
    placed[icon] = angle
    local x, y = math.cos(angle), math.sin(angle)
    local m = math.max(math.abs(x), math.abs(y))
    local half = DB.size / 2
    icon:SetClampedToScreen(true)
    icon:ClearAllPoints()
    icon:SetPoint("CENTER", Minimap, "CENTER", x / m * half, y / m * half)
end
ns.SquareMinimapIcon = PlaceIcon

local function Layout()
    ns.RunWhenSafe("minimapLayout", function()
        if not taken then return end
        local bar = DB.showClock or DB.showZone
        holder:SetScale(DB.scale)
        holder:SetSize(DB.size, DB.size + (bar and STRIP_H or 0))
        holder:ClearAllPoints()
        holder:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", DB.x, DB.y)
        Minimap:SetSize(DB.size, DB.size)
        -- blips dont catch up to a new size til the zoom changes
        local z = Minimap:GetZoom()
        Minimap:SetZoom(z > 0 and z - 1 or z + 1)
        Minimap:SetZoom(z)
        for icon, angle in pairs(placed) do PlaceIcon(icon, angle) end
        ShowParts()
        Dock()
    end)
end

holder:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    -- offsets are in our own scale, uiparent's edges arent
    local s = self:GetScale()
    DB.x = math.floor(self:GetRight() - UIParent:GetWidth() / s + 0.5)
    DB.y = math.floor(self:GetTop() - UIParent:GetHeight() / s + 0.5)
    Layout()
    ns.RefreshPanel("Minimap")
end)
ns.AddDragTab(holder, "Minimap")

-------------------------------------------------------------------------------
-- taking blizzards bits over
-------------------------------------------------------------------------------

local function SquareHybrid()
    if HybridMinimap then HybridMinimap.CircleMask:SetTexture(SQUARE_MASK) end
end

-- drop blizzards button art, live and forever (camelot) use different bits.
-- AddTexture is the camelot hover glow, blizz resets its alpha so clear the art instead
local function Flatten(f)
    if f.StateTexture then f.StateTexture:SetAlpha(0) end
    if f.AddTexture then f.AddTexture:SetTexture(nil) end
    if f.BorderTop then f.BorderTop:Hide() end
end

-- TimeManager is load on demand (blizz loads it at login), so the clock can show up late
local function AdoptClock()
    if not taken or clock or not TimeManagerClockButton then return end
    clock = TimeManagerClockButton
    clock:SetParent(strip)
    clock:SetSize(CLOCK_W, 18)
    clock:SetHitRectInsets(0, 0, 0, 0)
    clock:SetFrameLevel(strip:GetFrameLevel() + 2)
    TimeManagerClockTicker:ClearAllPoints()
    TimeManagerClockTicker:SetPoint("RIGHT", clock, "RIGHT", 0, 0)
    TimeManagerClockTicker:SetJustifyH("RIGHT")
    Fonts()
    ShowParts()
    Dock()
end

local function TakeOver()
    Minimap:SetParent(holder)
    Minimap:ClearAllPoints()
    Minimap:SetPoint("TOPRIGHT", holder, "TOPRIGHT")
    -- Minimap:SetMaskTexture(FLAT)
    Minimap:SetMaskTexture(SQUARE_MASK)
    -- the quest / dig site rings are drawn round, drop them
    Minimap:SetArchBlobRingScalar(0)
    Minimap:SetArchBlobRingAlpha(0)
    Minimap:SetQuestBlobRingScalar(0)
    Minimap:SetQuestBlobRingAlpha(0)
    Minimap:SetTaskBlobRingScalar(0)
    Minimap:SetTaskBlobRingAlpha(0)
    MinimapCompassTexture:SetAlpha(0)
    -- camelot shows this ring under a rotating map
    MinimapCompassTextureUnderlay:SetAlpha(0)
    -- housing overlay is setAllPoints on this, make it match the square
    MinimapBackdrop:ClearAllPoints()
    MinimapBackdrop:SetAllPoints(Minimap)
    -- wheel zoom is blizzards own, the buttons just go away
    Minimap.ZoomIn:SetAlpha(0)
    Minimap.ZoomIn:EnableMouse(false)
    Minimap.ZoomOut:SetAlpha(0)
    Minimap.ZoomOut:EnableMouse(false)
    Minimap.ZoomHitArea:EnableMouse(false)
    SquareHybrid()

    local lvl = Minimap:GetFrameLevel()
    strip:SetFrameLevel(lvl + 5)
    edge:SetFrameLevel(lvl + 6)

    zone:SetParent(strip)
    zone:SetFrameLevel(lvl + 7)
    Flatten(zone)
    MinimapZoneText:ClearAllPoints()
    MinimapZoneText:SetPoint("LEFT", zone, "LEFT")
    MinimapZoneText:SetPoint("RIGHT", zone, "RIGHT")
    MinimapZoneText:SetJustifyH("LEFT")
    MinimapZoneText:SetWordWrap(false)

    track:SetParent(holder)
    track:SetAlpha(0)
    track.Button:EnableMouse(false)
    -- blizz pings on any click, right click opens tracking on top of that
    Minimap:HookScript("OnMouseUp", function(_, button)
        if button == "RightButton" then track.Button:OpenMenu() end
    end)

    local inst = cluster.InstanceDifficulty
    if inst then
        inst:SetParent(holder)
        AddChip(inst, 36, 36, function()
            for _, f in ipairs(inst.ContentModes) do
                if f:IsShown() then return true end
            end
            return false
        end)
        hooksecurefunc(inst, "Update", Stack)
    end

    -- mail + crafting orders: blizz lays them out in IndicatorFrame, so that moves as one
    local ind = cluster.IndicatorFrame
    ind:SetParent(holder)
    -- camelot has no crafting orders and a bigger mail frame (32x24 vs 20x15)
    local icons = { ind.MailFrame, ind.CraftingOrderFrame }
    local iconW, iconH = ind.MailFrame:GetSize()
    local function Count()
        local n = 0
        for _, f in ipairs(icons) do
            if f:IsShown() then n = n + 1 end
        end
        return n
    end
    local c = AddChip(ind, iconW + 6, iconH + 6, function() return Count() > 0 end, true)
    c.width = function() return 6 + iconW * Count() end
    c.point, c.dx = "LEFT", 3
    for _, f in ipairs(icons) do
        f:HookScript("OnShow", Stack)
        f:HookScript("OnHide", Stack)
    end

    -- calendar only shows while theres an invite, just the envelope art
    if GameTimeFrame and GameTimeCalendarInvitesTexture then
        GameTimeFrame:SetParent(holder)
        GameTimeFrame:SetScale(0.8)
        Flatten(GameTimeFrame)
        local function Invites() return GameTimeCalendarInvitesTexture:IsShown() end
        AddChip(GameTimeFrame, 26, 26, Invites, true)
        local function Sync()
            GameTimeFrame:SetShown(Invites())
            Stack()
        end
        hooksecurefunc(GameTimeCalendarInvitesTexture, "Show", Sync)
        hooksecurefunc(GameTimeCalendarInvitesTexture, "Hide", Sync)
        GameTimeFrame:SetShown(Invites())
    end

    -- landing page keeps its parent (MinimapBackdrop), its art is big so scale it down
    local land = ExpansionLandingPageMinimapButton
    if land then
        land:SetScale(0.55)
        AddChip(land, 30, 30, function() return land:IsShown() end)
        land:HookScript("OnShow", Stack)
        land:HookScript("OnHide", Stack)
        hooksecurefunc(land, "UpdateIcon", Dock)
        hooksecurefunc(land, "SetLandingPageIconOffset", Dock)
    end

    -- other addons live in here, keep it small at the end of the row
    local comp = AddonCompartmentFrame
    if comp then
        comp:SetParent(holder)
        Flatten(comp)
        AddChip(comp, 24, 24, function() return comp:IsShown() end, true)
        comp:HookScript("OnShow", Stack)
        comp:HookScript("OnHide", Stack)
    end

    for _, ch in ipairs(chips) do
        ch.slot:SetFrameLevel(lvl + 8)
        ch.frame:SetFrameLevel(lvl + 10)
    end

    hooksecurefunc(cluster, "SetHeaderUnderneath", Dock)
    -- camelot puts the round mask back from the rotateMinimap cvar callback. mainline's is empty
    hooksecurefunc(cluster, "UpdateMinimapConfig", function() Minimap:SetMaskTexture(SQUARE_MASK) end)
    hooksecurefunc("MiniMapIndicatorFrame_UpdatePosition", Dock)
    -- live re-shows the zone text on every load screen
    cluster:HookScript("OnEvent", function(_, event)
        if event == "PLAYER_ENTERING_WORLD" then ShowParts() end
    end)

    -- everything we want is out, the rest goes the same way as hidden action bars
    ns.HideBlizzardBar(cluster, false)

    taken = true
    AdoptClock()
    Fonts()
    Stack()
    Layout()
end

ns.RunWhenSafe("minimapTakeOver", TakeOver)

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(_, _, name)
    if name == "Blizzard_TimeManager" then
        ns.RunWhenSafe("minimapClock", AdoptClock)
    elseif name == "Blizzard_HybridMinimap" then
        SquareHybrid()
    end
end)

ns.OnShared(Fonts)

ns.RegisterPanel(50.35, "Minimap", function(b)
    local function Opt(key)
        return function() return DB[key] end,
            function(v) DB[key] = v; Layout() end
    end

    b:Header("Minimap")
    b:Slider("Size", 120, 260, 5, Opt("size"))
    local getS, setS = Opt("scale")
    b:Slider("Scale", 0.6, 1.6, 0.05, getS, setS, function(v) return string.format("%.2f", v) end)
    b:Check("Show clock", Opt("showClock"))
    b:Check("Show zone text", Opt("showZone"))
    b:Text("Turn on Unlock Frames in General and drag it.")
    b:Buttons({ { "Reset Position", function()
        DB.x, DB.y = DEFAULTS.x, DEFAULTS.y
        Layout()
        b:Refresh()
    end, 140 } })
    b:Note("Scroll to zoom, right click for tracking. Click the clock for the time manager, the zone name for the world map. Mail, calendar invites, crafting orders, instance difficulty and the expansion button show on the left edge when they have something.")
end, "Interface")

end)
