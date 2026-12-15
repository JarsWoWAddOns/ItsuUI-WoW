-- Itsu:UI quest list. replaces blizzards objective tracker with a glass panel
-- full: every tracked quest. minimized: the active (arrow) quest plus whatever you're near, in blue.
-- auto mode follows the controller's chat toggle: chat hidden = minimized

local _, ns = ...

ns.RegisterModule("quests", "Quest List", function()

local DB = ns.db.quests
local DEFAULTS = {
    mode = "auto",      -- auto, full, min
    range = 150,        -- yards to an objective before a quest counts as nearby
    width = 260,
    x = -24,            -- from the top right corner
    y = -260,
    scale = 1,
    maxQuests = 10,
    hideBlizzard = true,
    bgAlpha = 0.55,
}
for k, v in pairs(DEFAULTS) do
    if DB[k] == nil then DB[k] = v end
end

local MAX_BLOCKS, MAX_LINES = 12, 8
local ACTIVE = { 1, 0.70, 0.36 }
local NEARBY = { 0.45, 0.72, 1 }
local PLAIN = { 0.92, 0.92, 0.94 }
local DONE = { 0.45, 0.82, 0.50 }
local DIM = { 0.68, 0.68, 0.72 }

-- panel is a fixed anchor that only moves out of combat, the secure item buttons hang off it.
-- bg and the blocks are plain frames, they can change size and hide any time
local panel, bg, header, modeText
local blocks, items = {}, {}
local chatHidden = false
local itemsDirty = false
-- select + B flips the list for now, til the next chat toggle
local override

local function Minimized()
    if override ~= nil then return override end
    if DB.mode == "min" then return true end
    if DB.mode == "full" then return false end
    return chatHidden
end

local function Label(parent, size, color)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(ns.GetFont(), size, "")
    fs:SetShadowOffset(1, -1)
    fs:SetShadowColor(0, 0, 0, 0.8)
    fs:SetTextColor(unpack(color))
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(true)
    return fs
end

-------------------------------------------------------------------------------
-- which quests, in what order
-------------------------------------------------------------------------------

-- yards, or nil when the game wont say (instances, other continents)
local function Distance(id)
    local d, onContinent = C_QuestLog.GetDistanceSqToQuest(id)
    if type(d) ~= "number" or issecretvalue(d) or not onContinent then return nil end
    return math.sqrt(d)
end

local function Collect()
    local list, seen = {}, {}
    local function Add(id, kind)
        if not id or id == 0 or seen[id] or #list >= DB.maxQuests then return end
        if not C_QuestLog.GetTitleForQuestID(id) then return end
        seen[id] = true
        list[#list + 1] = { id = id, kind = kind }
    end

    local active = C_SuperTrack.GetSuperTrackedQuestID()
    Add(active, "active")

    -- bonus objectives and world quests the game says you're standing in
    local tasks = GetTasksTable and GetTasksTable() or {}
    for _, id in ipairs(tasks) do Add(id, "nearby") end

    -- anything in the log with an objective close by
    local near = {}
    local range = DB.range
    for i = 1, C_QuestLog.GetNumQuestLogEntries() do
        local info = C_QuestLog.GetInfo(i)
        if info and not info.isHeader and not info.isHidden and info.questID then
            local d = Distance(info.questID)
            if d and d <= range then near[#near + 1] = { id = info.questID, d = d } end
        end
    end
    table.sort(near, function(a, b) return a.d < b.d end)
    for _, n in ipairs(near) do Add(n.id, "nearby") end

    if not Minimized() then
        for i = 1, C_QuestLog.GetNumQuestWatches() do
            Add(C_QuestLog.GetQuestIDForQuestWatchIndex(i), "watched")
        end
        for i = 1, C_QuestLog.GetNumWorldQuestWatches() do
            Add(C_QuestLog.GetQuestIDForWorldQuestWatchIndex(i), "watched")
        end
    end
    return list
end

-------------------------------------------------------------------------------
-- blocks: one per quest, built once, refilled on every refresh
-------------------------------------------------------------------------------

local function NewBlock()
    local b = CreateFrame("Button", nil, bg)
    b:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    b.title = Label(b, 13, PLAIN)
    b.title:SetPoint("TOPLEFT", 14, 0)
    b.dot = ns.Shape(b, "circle", "ARTWORK")
    b.dot:SetSize(6, 6)
    b.dot:SetPoint("RIGHT", b.title, "LEFT", -6, 0)
    b.lines = {}
    for l = 1, MAX_LINES do
        local line = Label(b, 11, DIM)
        local bar = b:CreateTexture(nil, "ARTWORK")
        bar:SetHeight(3)
        bar:SetColorTexture(1, 1, 1, 0.10)
        local fill = b:CreateTexture(nil, "ARTWORK", nil, 1)
        fill:SetHeight(3)
        fill:SetPoint("LEFT", bar, "LEFT")
        b.lines[l] = { text = line, bar = bar, fill = fill }
    end
    return b
end

-- quest item button: secure, so it only moves or changes out of combat
local function NewItem(i)
    local item = CreateFrame("Button", "JarForeverQuestItem" .. i, panel, "SecureActionButtonTemplate")
    item:SetSize(26, 26)
    item:SetFrameLevel(bg:GetFrameLevel() + 10)
    item:RegisterForClicks("AnyUp")
    item:SetAttribute("type", "item")
    item.icon = item:CreateTexture(nil, "ARTWORK")
    item.icon:SetAllPoints()
    ns.RoundIcon(item.icon)
    local ring = ns.Shape(item, "ring", "OVERLAY", 0, 0, 0, 0.8)
    ring:SetPoint("TOPLEFT", -2, 2)
    ring:SetPoint("BOTTOMRIGHT", 2, -2)
    item:SetScript("OnEnter", function(self)
        if not self.link then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetHyperlink(self.link)
        GameTooltip:Show()
    end)
    item:SetScript("OnLeave", function() GameTooltip:Hide() end)
    item:Hide()
    return item
end

local function BlockClicks(b)
    -- left click: make it the active quest. right click: open it in the quest log
    b:SetScript("OnClick", function(self, button)
        if not self.questID then return end
        if button == "RightButton" then
            if QuestMapFrame_OpenToQuestDetails then QuestMapFrame_OpenToQuestDetails(self.questID) end
        else
            C_SuperTrack.SetSuperTrackedQuestID(self.questID)
        end
    end)
    b:SetScript("OnEnter", function(self) self.title:SetAlpha(0.8) end)
    b:SetScript("OnLeave", function(self) self.title:SetAlpha(1) end)
end

local function QuestItem(id)
    local logIndex = id and C_QuestLog.GetLogIndexForQuestID(id)
    if not logIndex then return end
    local link, icon, _, showComplete = GetQuestLogSpecialItemInfo(logIndex)
    if link and (showComplete or not C_QuestLog.IsComplete(id)) then return link, icon end
end

-- item button i for the block at y, or none. in combat a button that would have to move
-- or change goes see-through til combat ends (alpha is allowed, the rest isnt)
local function PlaceItem(i, id, y, width)
    local item = items[i]
    local link, icon = QuestItem(id)
    local want = link and (link .. "@" .. y .. "@" .. width) or nil
    if item.state == want then
        item:SetAlpha(1)
        return
    end
    if InCombatLockdown() then
        item:SetAlpha(0)
        itemsDirty = true
        return
    end
    item.state, item.link = want, link
    item:SetAttribute("item", link)
    item.icon:SetTexture(icon)
    item:ClearAllPoints()
    item:SetPoint("TOPRIGHT", panel, "TOPLEFT", width - 14, y + 2)
    item:SetAlpha(1)
    item:SetShown(link ~= nil)
end

local function FillBlock(b, q, width)
    local id = q.id
    b.questID = id
    local color = q.kind == "active" and ACTIVE or q.kind == "nearby" and NEARBY or PLAIN
    b.title:SetWidth(width - 14 - 34)
    b.title:SetText(C_QuestLog.GetTitleForQuestID(id))
    b.title:SetTextColor(unpack(color))
    b.dot:SetShown(q.kind ~= "watched")
    b.dot:SetVertexColor(color[1], color[2], color[3], 1)

    local y = -(b.title:GetStringHeight() + 4)
    local n = 0
    local function Line(text, tint, pct)
        n = n + 1
        local L = b.lines[n]
        if not L then return end
        L.text:SetWidth(width - 26)
        L.text:ClearAllPoints()
        L.text:SetPoint("TOPLEFT", 22, y)
        L.text:SetText(text)
        L.text:SetTextColor(unpack(tint))
        L.text:Show()
        y = y - L.text:GetStringHeight() - 2
        if pct then
            L.bar:ClearAllPoints()
            L.bar:SetPoint("TOPLEFT", 22, y - 1)
            L.bar:SetWidth(width - 40)
            L.fill:SetWidth(math.max(1, (width - 40) * pct))
            L.fill:SetColorTexture(color[1], color[2], color[3], 0.9)
            L.bar:Show()
            L.fill:Show()
            y = y - 7
        else
            L.bar:Hide()
            L.fill:Hide()
        end
        y = y - 2
    end

    if C_QuestLog.ReadyForTurnIn(id) or C_QuestLog.IsComplete(id) then
        Line("Ready to turn in", DONE)
    else
        for _, o in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
            if o.text and o.text ~= "" then
                local pct
                if o.type == "progressbar" then
                    pct = (GetQuestProgressBarPercent(id) or 0) / 100
                elseif o.numRequired and o.numRequired > 1 then
                    pct = (o.numFulfilled or 0) / o.numRequired
                end
                Line(o.text, o.finished and DONE or DIM, not o.finished and pct or nil)
            end
        end
    end
    for l = n + 1, MAX_LINES do
        local L = b.lines[l]
        L.text:Hide()
        L.bar:Hide()
        L.fill:Hide()
    end
    local h = math.max(26, -y)
    b:SetSize(width, h)
    return h
end

-------------------------------------------------------------------------------
-- panel
-------------------------------------------------------------------------------

-- glass fill follows the opacity slider, hairline fades out with it
local function ApplyAlpha()
    if not bg then return end
    local a = DB.bgAlpha
    bg.glassFill:SetVertexColor(0.06, 0.06, 0.075, a)
    bg.glassLine:SetVertexColor(1, 1, 1, math.min(0.10, a * 0.2))
    bg.divider:SetAlpha(a > 0 and 1 or 0)
end

local function ApplyPosition()
    ns.RunWhenSafe("questsPos", function()
        panel:ClearAllPoints()
        panel:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", DB.x, DB.y)
        panel:SetScale(DB.scale)
        panel:SetSize(DB.width, 30)
    end)
end

local function Refresh()
    if not panel then return end
    local list = Collect()
    local width = DB.width
    modeText:SetText(Minimized() and "Nearby" or "")
    local y = -36
    for i = 1, MAX_BLOCKS do
        local b = blocks[i]
        local q = list[i]
        if q then
            local h = FillBlock(b, q, width - 24)
            b:ClearAllPoints()
            b:SetPoint("TOPLEFT", bg, "TOPLEFT", 12, y)
            b:Show()
            PlaceItem(i, q.id, y, width)
            y = y - h - 10
        else
            b.questID = nil
            b:Hide()
            PlaceItem(i, nil, 0, width)
        end
    end
    bg:SetSize(width, -y + 4)
    -- nothing to show: hide the glass, the anchor stays so unlock can still drag it
    bg:SetShown(#list > 0 or ns.db.general.unlocked)
end

local pending
local function QueueRefresh()
    if pending then return end
    pending = true
    C_Timer.After(0.1, function()
        pending = false
        Refresh()
    end)
end

local function Build()
    panel = CreateFrame("Frame", "JarForeverQuests", UIParent)
    panel:SetFrameStrata("LOW")
    panel:SetClampedToScreen(true)
    panel:SetMovable(true)
    panel:SetScript("OnDragStart", function(self)
        if ns.db.general.unlocked and not InCombatLockdown() then self:StartMoving() end
    end)
    panel:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        DB.x = math.floor(self:GetRight() - UIParent:GetWidth() + 0.5)
        DB.y = math.floor(self:GetTop() - UIParent:GetHeight() + 0.5)
        ApplyPosition()
        ns.RefreshPanel("Quest List")
    end)
    ns.AddDragTab(panel, "Quest List")

    bg = CreateFrame("Frame", nil, panel)
    bg:SetPoint("TOPLEFT")
    ns.Glass(bg, 0.55, "round")

    header = Label(bg, 10, DIM)
    header:SetPoint("TOPLEFT", 14, -14)
    header:SetText("QUESTS")
    modeText = Label(bg, 10, NEARBY)
    modeText:SetPoint("TOPRIGHT", -14, -14)
    modeText:SetJustifyH("RIGHT")
    local line = bg:CreateTexture(nil, "BORDER")
    line:SetHeight(1)
    line:SetPoint("TOPLEFT", 10, -28)
    line:SetPoint("TOPRIGHT", -10, -28)
    line:SetColorTexture(1, 1, 1, 0.06)
    bg.divider = line
    ApplyAlpha()

    for i = 1, MAX_BLOCKS do
        blocks[i] = NewBlock()
        BlockClicks(blocks[i])
        blocks[i]:Hide()
        items[i] = NewItem(i)
    end
    ApplyPosition()
    Refresh()
end

local function HideBlizzardTracker()
    if not DB.hideBlizzard then return end
    ns.RunWhenSafe("questsHideBlizz", function()
        ns.HideBlizzardBar(_G.ObjectiveTrackerFrame, false)
    end)
end

-------------------------------------------------------------------------------
-- untrack all, a button on the quest log
-------------------------------------------------------------------------------

local function UntrackAll()
    for i = C_QuestLog.GetNumQuestWatches(), 1, -1 do
        local id = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
        if id then C_QuestLog.RemoveQuestWatch(id) end
    end
    for i = C_QuestLog.GetNumWorldQuestWatches(), 1, -1 do
        local id = C_QuestLog.GetQuestIDForWorldQuestWatchIndex(i)
        if id then C_QuestLog.RemoveWorldQuestWatch(id) end
    end
    QueueRefresh()
end
ns.UntrackAllQuests = UntrackAll

local untrackBtn
local function AddUntrackButton()
    local log = _G.QuestMapFrame
    if untrackBtn or not log then return end
    untrackBtn = CreateFrame("Button", nil, log)
    untrackBtn:SetSize(96, 22)
    untrackBtn:SetPoint("BOTTOMRIGHT", log, "BOTTOMRIGHT", -8, 8)
    untrackBtn:SetFrameLevel(log:GetFrameLevel() + 20)
    ns.Glass(untrackBtn, 0.85, "round")
    local t = Label(untrackBtn, 12, ACTIVE)
    t:SetPoint("CENTER")
    t:SetJustifyH("CENTER")
    t:SetText("Untrack all")
    untrackBtn:SetScript("OnEnter", function(self) self.glassFill:SetVertexColor(0.16, 0.16, 0.19, 0.95) end)
    untrackBtn:SetScript("OnLeave", function(self) self.glassFill:SetVertexColor(0.06, 0.06, 0.075, 0.85) end)
    untrackBtn:SetScript("OnClick", UntrackAll)
end

-- controller mode tells us when the chat windows go away
ns.SetChatHidden = function(hidden)
    chatHidden = hidden and true or false
    override = nil
    QueueRefresh()
end

ns.QuestsMinimized = Minimized
ns.ToggleQuestsMinimized = function()
    override = not Minimized()
    QueueRefresh()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("ADDON_LOADED")
ev:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 == "Blizzard_WorldMap" or arg1 == "Blizzard_QuestMap" then AddUntrackButton() end
        return
    end
    if event == "PLAYER_LOGIN" then
        ns.RunWhenSafe("questsBuild", Build)
        HideBlizzardTracker()
        AddUntrackButton()
        for _, e in ipairs({ "QUEST_LOG_UPDATE", "QUEST_WATCH_LIST_CHANGED", "SUPER_TRACKING_CHANGED",
            "QUEST_POI_UPDATE", "QUEST_ACCEPTED", "QUEST_REMOVED", "QUEST_TURNED_IN", "ZONE_CHANGED",
            "ZONE_CHANGED_NEW_AREA", "PLAYER_ENTERING_WORLD", "PLAYER_REGEN_ENABLED" }) do
            self:RegisterEvent(e)
        end
        -- distance changes as you walk, nothing fires for that
        C_Timer.NewTicker(1, QueueRefresh)
        return
    end
    if event == "PLAYER_REGEN_ENABLED" then
        if not itemsDirty then return end
        itemsDirty = false
    end
    QueueRefresh()
end)

ns.OnShared(function()
    if panel then Refresh() end
end)

ns.RegisterPanel(50.3, "Quest List", function(b)
    local function Look(key)
        return function() return DB[key] end,
            function(v) DB[key] = v; override = nil; ApplyPosition(); ApplyAlpha(); QueueRefresh() end
    end

    b:Header("Mode")
    b:Toggle("Show", { { "Auto", "auto" }, { "Full", "full" }, { "Minimized", "min" } }, Look("mode"))
    b:Note("Minimized shows the active quest (the one the map arrow points at) in amber, plus quests with an objective nearby in blue. Auto switches to minimized while the controller's chat windows are hidden (hold Select).")
    b:Slider("Nearby range (yards)", 25, 500, 25, Look("range"))
    b:Slider("Most quests shown", 1, MAX_BLOCKS, 1, Look("maxQuests"))

    b:Header("Size + Position")
    b:Slider("Width", 200, 400, 10, Look("width"))
    local getS, setS = Look("scale")
    b:Slider("Scale", 0.6, 1.6, 0.05, getS, setS, function(v) return string.format("%.2f", v) end)
    local getA, setA = Look("bgAlpha")
    b:Slider("Background opacity", 0, 1, 0.05, getA, setA, function(v) return string.format("%.0f%%", v * 100) end)
    b:Text("Turn on Unlock Frames in General and drag it.")
    b:Check("Hide Blizzard's objective tracker  (needs a /reload)",
        function() return DB.hideBlizzard end,
        function(v) DB.hideBlizzard = v end)

    b:Header("Tools")
    b:Buttons({ { "Untrack All Quests", UntrackAll, 160 }, { "Reset Position", function()
        DB.x, DB.y, DB.scale, DB.width = DEFAULTS.x, DEFAULTS.y, DEFAULTS.scale, DEFAULTS.width
        ApplyPosition()
        QueueRefresh()
        b:Refresh()
    end, 140 } })
    b:Text("Left click a quest to make it the active one, right click to open it in the quest log.")
end, "Interface")

end)
