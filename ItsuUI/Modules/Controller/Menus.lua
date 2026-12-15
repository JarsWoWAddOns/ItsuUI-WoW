-- Itsu:UI controller mode: list menus the pad drives
-- Select tap: a menu like the shop window (Character, Map ...). X opens, B closes.
-- Game menu (Start): d-pad walks Blizzard's buttons, X is a real key press on the picked one
--   through a secure click proxy, so Log Out / Exit / Edit Mode stay untainted.
-- Flight map: d-pad hops between flight points, Y flips to an A-Z list, X flies, B closes.
-- World map: d-pad hops between quest pins, X focuses (super track), Y tracks / untracks.
-- Interact.lua binds the keys and asks MenuNav() what is up.

local _, jf = ...
jf.jsParts = jf.jsParts or {}
jf.jsParts[#jf.jsParts + 1] = function(ns, ADDON)

local WHITE = "Interface\\Buttons\\WHITE8X8"
local STYLE = {
    bg = { 0.10, 0.10, 0.12, 0.92 },
    border = { 0.25, 0.25, 0.28, 1 },
    -- title = { 1.0, 0.82, 0.0 },
    title = { 0.96, 0.96, 0.97 },
    dim = { 0.6, 0.6, 0.6 },
}

local function Backdrop(f)
    f:SetBackdrop({ bgFile = WHITE, edgeFile = WHITE, edgeSize = 2 })
    f:SetBackdropColor(unpack(STYLE.bg))
    f:SetBackdropBorderColor(unpack(STYLE.border))
end

local function Text(parent, size)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(jf.GetFont(), size, "")
    return fs
end

local function Wrap(i, n)
    if n < 1 then return 1 end
    return ((i - 1) % n) + 1
end

-- a list panel: title + rows with an icon on the left
local function ListFrame(name, width, rowH, maxRows)
    local f = CreateFrame("Frame", name, UIParent, "BackdropTemplate")
    f:SetWidth(width)
    f:SetFrameStrata("DIALOG")
    f:SetClampedToScreen(true)
    f:EnableMouse(true)
    f:Hide()
    -- Backdrop(f)
    jf.Glass(f, 0.84, "round", true)
    f.title = Text(f, 16)
    f.title:SetPoint("TOPLEFT", 12, -12)
    f.title:SetTextColor(unpack(STYLE.title))
    f.rows = {}
    for i = 1, maxRows do
        local r = CreateFrame("Button", nil, f)
        r:SetSize(width - 24, rowH - 2)
        r:SetPoint("TOPLEFT", 12, -(40 + (i - 1) * rowH))
        r.hover = jf.Shape(r, "round", "BACKGROUND", 1, 1, 1, 0.06)
        r.hover:SetAllPoints()
        r.hover:Hide()
        r.icon = r:CreateTexture(nil, "ARTWORK")
        r.icon:SetSize(rowH - 8, rowH - 8)
        r.icon:SetPoint("LEFT", 2, 0)
        r.label = Text(r, 14)
        r.label:SetPoint("LEFT", r.icon, "RIGHT", 10, 0)
        r.value = Text(r, 12)
        r.value:SetPoint("RIGHT", -6, 0)
        r:SetScript("OnEnter", function(self) self.hover:Show() end)
        r:SetScript("OnLeave", function(self) self.hover:Hide() end)
        f.rows[i] = r
    end
    function f:Fit(n)
        for i, r in ipairs(self.rows) do r:SetShown(i <= n) end
        self:SetHeight(52 + n * rowH)
    end
    return f
end

-- select menu ---------------------------------------------------------------------

-- local sel = ListFrame("JarStickSelMenu", 300, 36, #ns.MenuItems)
-- tiles, 3 across, round icons. the d-pad moves in all four directions
local COLS, TILE_W, TILE_H, TILE_GAP = 3, 140, 84, 8
local count = #ns.MenuItems
local tileRows = math.ceil(count / COLS)
local sel = CreateFrame("Frame", "JarStickSelMenu", UIParent)
sel:SetSize(COLS * TILE_W + (COLS - 1) * TILE_GAP + 40, tileRows * TILE_H + (tileRows - 1) * TILE_GAP + 76)
sel:SetPoint("CENTER", 0, 30)
sel:SetFrameStrata("DIALOG")
sel:SetClampedToScreen(true)
sel:EnableMouse(true)
sel:Hide()
jf.Glass(sel, 0.84, "round", true)
sel.title = Text(sel, 20)
sel.title:SetPoint("TOPLEFT", 20, -16)
sel.title:SetTextColor(0.96, 0.96, 0.97)
sel.title:SetText("Menu")
-- name of the picked one, top right
sel.sub = Text(sel, 13)
sel.sub:SetPoint("TOPRIGHT", -20, -21)
sel.sub:SetTextColor(0.60, 0.60, 0.64)
sel.pick = 1

local function OpenPick(i)
    local it = ns.MenuItems[i]
    sel:Hide()
    if it then ns.OpenMenuItem(it) end
end

-- the picked tile glows amber, the rest stay glass
local function PaintSel()
    for i, t in ipairs(sel.tiles) do
        local on = i == sel.pick
        t.fill:SetVertexColor(on and 1 or 1, on and 0.55 or 1, on and 0 or 1, on and 0.16 or 0.035)
        t.line:SetVertexColor(on and 1 or 1, on and 0.67 or 1, on and 0.31 or 1, on and 0.85 or 0.06)
        t.glow:SetShown(on)
        t.label:SetTextColor(on and 1 or 0.84, on and 0.82 or 0.84, on and 0.63 or 0.86)
    end
    local it = ns.MenuItems[sel.pick]
    sel.sub:SetText(it and it.name or "")
end

sel.tiles = {}
for i, it in ipairs(ns.MenuItems) do
    local t = CreateFrame("Button", nil, sel)
    t:SetSize(TILE_W, TILE_H)
    local c, r = (i - 1) % COLS, math.floor((i - 1) / COLS)
    t:SetPoint("TOPLEFT", 20 + c * (TILE_W + TILE_GAP), -56 - r * (TILE_H + TILE_GAP))
    t.glow = jf.Shape(t, "round", "BACKGROUND", 1, 0.55, 0, 0.22, -2)
    t.glow:SetPoint("TOPLEFT", -4, 4)
    t.glow:SetPoint("BOTTOMRIGHT", 4, -4)
    t.fill = jf.Shape(t, "round", "BACKGROUND")
    t.fill:SetAllPoints()
    t.line = jf.Shape(t, "roundline", "BORDER")
    t.line:SetAllPoints()
    t.icon = t:CreateTexture(nil, "ARTWORK")
    t.icon:SetSize(38, 38)
    t.icon:SetPoint("TOP", 0, -12)
    t.icon:SetTexture(it.icon)
    jf.RoundIcon(t.icon)
    t.ring = jf.Shape(t, "ring", "OVERLAY", 0, 0, 0, 0.7)
    t.ring:SetPoint("TOPLEFT", t.icon, "TOPLEFT", -2, 2)
    t.ring:SetPoint("BOTTOMRIGHT", t.icon, "BOTTOMRIGHT", 2, -2)
    t.label = Text(t, 13)
    t.label:SetPoint("BOTTOM", 0, 10)
    t.label:SetText(it.name)
    t:SetScript("OnEnter", function()
        sel.pick = i
        PaintSel()
    end)
    t:SetScript("OnClick", function() OpenPick(i) end)
    sel.tiles[i] = t
end
sel:SetScript("OnShow", function(self)
    self.pick = 1
    PaintSel()
end)

-- tap Select: Wheel.lua calls this. out of combat only, the pad cant be handed over in combat
ns.ToggleSelMenu = function()
    if InCombatLockdown() then return end
    sel:SetShown(not sel:IsShown())
end

local selNav = {
    Key = function(key)
        if key == "PADDUP" then
            sel.pick = Wrap(sel.pick - COLS, count)
        elseif key == "PADDDOWN" then
            sel.pick = Wrap(sel.pick + COLS, count)
        elseif key == "PADDLEFT" then
            sel.pick = Wrap(sel.pick - 1, count)
        elseif key == "PADDRIGHT" then
            sel.pick = Wrap(sel.pick + 1, count)
        elseif key == "PAD3" then
            OpenPick(sel.pick)
            return
        elseif key == "PAD2" then
            sel:Hide()
            return
        end
        PaintSel()
    end,
    -- the tile paints itself, no pulsing cursor on top
    -- Current = function() return sel.rows[sel.pick] end,
    Current = function() return nil end,
    Legend = function() return { { "PAD3", "Open" }, { "PAD2", "Close" }, { "NAV", "Move" } } end,
    Anchor = function() return sel end,
}

-- game menu -----------------------------------------------------------------------
-- the picked button rides on two secure click proxies. Interact.lua binds X and B to
-- them like it does for popups, so the press is a real key event on Blizzard's button

local function Proxy(name)
    local b = CreateFrame("Button", name, UIParent, "SecureActionButtonTemplate")
    b:RegisterForClicks("AnyDown", "AnyUp")
    b:SetAttribute("type", "click")
    return b
end
local gmClick = Proxy("JarStickMenuClick")
local gmBack = Proxy("JarStickMenuBack")
local gm = { pick = 1 }

local function GMButtons()
    local list = {}
    if GameMenuFrame and GameMenuFrame.buttonPool then
        for b in GameMenuFrame.buttonPool:EnumerateActive() do
            if b:IsShown() then list[#list + 1] = b end
        end
    end
    table.sort(list, function(a, b) return (a:GetTop() or 0) > (b:GetTop() or 0) end)
    return list
end

-- the bottom one is Return to Game
local function GMCurrent()
    local list = GMButtons()
    gm.pick = math.max(1, math.min(gm.pick, #list))
    local b = list[gm.pick]
    if not InCombatLockdown() then
        gmClick:SetAttribute("clickbutton", b)
        gmBack:SetAttribute("clickbutton", list[#list])
    end
    return b
end

local function GMMove(d)
    local list = GMButtons()
    for _ = 1, #list do
        gm.pick = Wrap(gm.pick + d, #list)
        if list[gm.pick]:IsEnabled() then return end
    end
end

local gmNav = {
    Key = function(key)
        if key == "PADDUP" then GMMove(-1) elseif key == "PADDDOWN" then GMMove(1) end
    end,
    Current = GMCurrent,
    Legend = function() return { { "PAD3", "Select" }, { "PAD2", "Close" }, { "NAV", "Option" } } end,
    Anchor = function() return GameMenuFrame end,
}

if GameMenuFrame then
    GameMenuFrame:HookScript("OnShow", function() gm.pick = 1 end)
end

-- flight map ------------------------------------------------------------------------

local taxi = { list = false, slot = nil, pick = 1, hovered = nil }
local LIST_ROWS = 14
local tl = ListFrame("JarStickTaxiList", 280, 30, LIST_ROWS)
tl.title:SetText("Fly to")
tl.offset = 0

local function TaxiMap()
    if FlightMapFrame and FlightMapFrame:IsShown() then return FlightMapFrame end
    if TaxiFrame and TaxiFrame:IsShown() then return TaxiFrame end
end

local REACH = { CURRENT = true, REACHABLE = true }

-- current + reachable points only, the gray nubs and unreachable ones are skipped
local function Nodes(map)
    local list = {}
    if map == FlightMapFrame then
        local state = Enum.FlightPathState
        for pin in map:EnumeratePinsByTemplate("FlightMap_FlightPointPinTemplate") do
            local d = pin.taxiNodeData
            if d and pin:IsShown() and not pin.isMapLayerTransition
                and (d.state == state.Current or d.state == state.Reachable) then
                list[#list + 1] = { frame = pin, slot = d.slotIndex, name = d.name, current = d.state == state.Current }
            end
        end
    else
        for i = 1, NumTaxiNodes() do
            local b, t = _G["TaxiButton" .. i], TaxiNodeGetType(i)
            if b and b:IsShown() and REACH[t] then
                list[#list + 1] = { frame = b, slot = i, name = TaxiNodeName(i), current = t == "CURRENT" }
            end
        end
    end
    return list
end

-- the route line + cost tooltip, same as mousing over the point. the world map uses it too
local hovered
local function Unhover()
    local f = hovered
    hovered = nil
    if not f then return end
    if f.OnMouseLeave then
        f:OnMouseLeave()
    elseif f:GetScript("OnLeave") then
        f:GetScript("OnLeave")(f)
    end
end

local function Hover(f)
    if hovered == f then return end
    Unhover()
    hovered = f
    if f.OnMouseEnter then
        f:OnMouseEnter()
    elseif f:GetScript("OnEnter") then
        f:GetScript("OnEnter")(f)
    end
end

local function Find(nodes, slot)
    for _, n in ipairs(nodes) do
        if n.slot == slot then return n end
    end
    for _, n in ipairs(nodes) do
        if n.current then return n end
    end
    return nodes[1]
end

-- screen coords, map pins dont all share one scale
local function ScreenCenter(f)
    local x, y = f:GetCenter()
    if not x then return end
    local s = f:GetEffectiveScale()
    return x * s, y * s
end

-- nearest point that way from cur, sideways drift costs double. same rule as the bag cursor
local function Hop(key, nodes, cur)
    if not cur then return end
    local cx, cy = ScreenCenter(cur.frame)
    local vx, vy = 0, 0
    if key == "PADDUP" then vy = 1 elseif key == "PADDDOWN" then vy = -1 elseif key == "PADDLEFT" then vx = -1 else vx = 1 end
    local best, score
    for _, n in ipairs(nodes) do
        local x, y = ScreenCenter(n.frame)
        if x and cx then
            local dx, dy = x - cx, y - cy
            local fwd, side = dx * vx + dy * vy, math.abs(dx * vy - dy * vx)
            if fwd > 1 and (not score or fwd + side * 2 < score) then best, score = n, fwd + side * 2 end
        end
    end
    return best
end

-- A-Z, without the one you are standing at
local function Destinations(nodes)
    local list = {}
    for _, n in ipairs(nodes) do
        if not n.current then list[#list + 1] = n end
    end
    table.sort(list, function(a, b) return a.name < b.name end)
    return list
end

local function DrawList(map, dest)
    taxi.pick = math.max(1, math.min(taxi.pick, #dest))
    if taxi.pick <= tl.offset then
        tl.offset = taxi.pick - 1
    elseif taxi.pick > tl.offset + LIST_ROWS then
        tl.offset = taxi.pick - LIST_ROWS
    end
    local shown = math.min(LIST_ROWS, #dest)
    for i = 1, shown do
        local n, r = dest[tl.offset + i], tl.rows[i]
        r.icon:SetTexture("Interface\\TaxiFrame\\UI-Taxi-Icon-White")
        r.label:SetText(n.name)
        local cost = TaxiNodeCost(n.slot)
        r.value:SetText(cost and cost > 0 and GetMoneyString(cost, true) or "")
    end
    tl:Fit(math.max(shown, 1))
    tl:ClearAllPoints()
    tl:SetPoint("TOPLEFT", map, "TOPRIGHT", 8, 0)
    tl:Show()
end

local function TaxiCurrent()
    local map = TaxiMap()
    if not map then return end
    local nodes = Nodes(map)
    if taxi.list then
        local dest = Destinations(nodes)
        if #dest == 0 then return end
        DrawList(map, dest)
        local n = dest[taxi.pick]
        taxi.slot = n.slot
        Hover(n.frame)
        return tl.rows[taxi.pick - tl.offset]
    end
    tl:Hide()
    local n = Find(nodes, taxi.slot)
    if not n then return end
    taxi.slot = n.slot
    Hover(n.frame)
    return n.frame
end

local function Fly()
    local n = Find(Nodes(TaxiMap()), taxi.slot)
    if n and not n.current then TakeTaxiNode(n.slot) end
end

local taxiNav = {
    Key = function(key)
        local map = TaxiMap()
        if key == "PAD3" then
            Fly()
        elseif key == "PAD4" then
            taxi.list = not taxi.list
            -- the list starts on whatever the map cursor was on
            if taxi.list then
                for i, n in ipairs(Destinations(Nodes(map))) do
                    if n.slot == taxi.slot then taxi.pick = i end
                end
            end
        elseif key == "PAD2" then
            CloseTaxiMap()
        elseif taxi.list then
            local n = #Destinations(Nodes(map))
            if key == "PADDUP" then taxi.pick = Wrap(taxi.pick - 1, n) end
            if key == "PADDDOWN" then taxi.pick = Wrap(taxi.pick + 1, n) end
        elseif key:find("^PADD") then
            -- Hop(key, Nodes(map))
            local nodes = Nodes(map)
            local best = Hop(key, nodes, Find(nodes, taxi.slot))
            if best then taxi.slot = best.slot end
        end
    end,
    Current = TaxiCurrent,
    Legend = function()
        return { { "PAD3", "Fly" }, { "PAD4", taxi.list and "Map" or "List" }, { "PAD2", "Close" },
            { "NAV", "Flight point" } }
    end,
}

local function TaxiClosed()
    Unhover()
    tl:Hide()
    taxi.list, taxi.slot, taxi.pick, tl.offset = false, nil, 1, 0
end

local hooked = {}
local function HookTaxi(f)
    if f and not hooked[f] then
        hooked[f] = true
        f:HookScript("OnHide", TaxiClosed)
    end
end
HookTaxi(TaxiFrame)
HookTaxi(FlightMapFrame)

-- world map quests --------------------------------------------------------------------
-- quest log pins and world quests, keyed by questID since the pins get recycled on refresh

local wm = { id = nil }
local QUEST_PINS = { QuestPinTemplate = false, WorldQuestPinTemplate = true }

local function MapShown()
    return WorldMapFrame and WorldMapFrame:IsShown()
end

-- only pins inside the visible part of the map, zoomed in the rest are off the edge
local function InView(f, box)
    local x, y = ScreenCenter(f)
    local s = box:GetEffectiveScale()
    local l, b, w, h = box:GetRect()
    return x and l and x >= l * s and x <= (l + w) * s and y >= b * s and y <= (b + h) * s
end

local function QuestNodes()
    local list = {}
    local box = WorldMapFrame.ScrollContainer or WorldMapFrame
    local focus = C_SuperTrack.GetSuperTrackedQuestID()
    for template, wq in pairs(QUEST_PINS) do
        for pin in WorldMapFrame:EnumeratePinsByTemplate(template) do
            if pin.questID and pin:IsVisible() and InView(pin, box) then
                list[#list + 1] = { frame = pin, slot = pin.questID, wq = wq, current = pin.questID == focus }
            end
        end
    end
    return list
end

local function Watched(id)
    return C_QuestLog.GetQuestWatchType(id) ~= nil
end

-- X: same as clicking the pin, minus the auto track Blizzard does on top
local function Focus(n)
    if C_SuperTrack.GetSuperTrackedQuestID() == n.slot then
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF)
        C_SuperTrack.ClearAllSuperTracked()
    else
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
        C_SuperTrack.SetSuperTrackedQuestID(n.slot)
    end
end

-- Y: the objective tracker list. world quests have their own watch calls
local function ToggleWatch(n)
    local id, on = n.slot, Watched(n.slot)
    PlaySound(on and SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_OFF or SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    if n.wq then
        if on then QuestUtil.UntrackWorldQuest(id) else QuestUtil.TrackWorldQuest(id, Enum.QuestWatchType.Manual) end
    elseif on then
        if QuestUtil.CanRemoveQuestWatch() then C_QuestLog.RemoveQuestWatch(id) end
    else
        C_QuestLog.AddQuestWatch(id)
    end
end

local function MapCurrent()
    local n = Find(QuestNodes(), wm.id)
    if not n then
        Unhover()
        return
    end
    wm.id = n.slot
    Hover(n.frame)
    return n.frame
end

local mapNav = {
    Key = function(key)
        local nodes = QuestNodes()
        local n = Find(nodes, wm.id)
        if key == "PAD3" and n then
            Focus(n)
        elseif key == "PAD4" and n then
            ToggleWatch(n)
        elseif key == "PAD2" then
            HideUIPanel(WorldMapFrame)
        elseif key:find("^PADD") then
            local best = Hop(key, nodes, n)
            if best then wm.id = best.slot end
        end
    end,
    Current = MapCurrent,
    Legend = function()
        local n = Find(QuestNodes(), wm.id)
        local focused = n and C_SuperTrack.GetSuperTrackedQuestID() == n.slot
        local watched = n and Watched(n.slot)
        return { { "PAD3", focused and "Unfocus" or "Focus" }, { "PAD4", watched and "Untrack" or "Track" },
            { "PAD2", "Close" }, { "NAV", "Quest" } }
    end,
}

local function HookMap()
    if not WorldMapFrame or hooked[WorldMapFrame] then return end
    hooked[WorldMapFrame] = true
    WorldMapFrame:HookScript("OnHide", function()
        Unhover()
        wm.id = nil
    end)
end
HookMap()

-- for Interact.lua: whichever of these is up drives the pad. game menu sits on top
ns.MenuNav = function()
    if GameMenuFrame and GameMenuFrame:IsShown() then return gmNav end
    if sel:IsShown() then return selNav end
    -- Itsu:UI config window, Config.lua
    local cfg = jf.ConfigNav and jf.ConfigNav()
    if cfg then return cfg end
    if TaxiMap() then return taxiNav end
    if MapShown() then return mapNav end
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("ADDON_LOADED")
ev:RegisterEvent("PLAYER_REGEN_DISABLED")
ev:SetScript("OnEvent", function(_, event, name)
    if event == "PLAYER_REGEN_DISABLED" then
        sel:Hide()
    elseif name == "Blizzard_FlightMap" then
        HookTaxi(FlightMapFrame)
        if ns.AttachLateProbes then ns.AttachLateProbes() end
    elseif name == "Blizzard_WorldMap" then
        HookMap()
        if ns.AttachLateProbes then ns.AttachLateProbes() end
    end
end)

end
