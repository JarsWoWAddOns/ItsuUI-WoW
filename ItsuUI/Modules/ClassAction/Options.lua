-- /ca or /classaction. settings, a legend for the icons, and every alert loaded right now

local _, ns = ...

-- runs from the ClassAction module in Options.lua, only when its turned on
ns.caFiles = ns.caFiles or {}
ns.caFiles[#ns.caFiles + 1] = function(ca)
local ITSU_TEX = ns.UI_TEX


local WIN_W, WIN_H = 680, 640
local CARD_W = WIN_W - 48
local PREVIEW = 30
local TEXT_X = 16 + PREVIEW * 3 + ca.GAP * 2 + 18
local SWITCH_W = 56 -- room on the right of each alert row
local ARROW = "  ->  "

local win, content, listCard
local cache = {} -- alert sig -> row frame

local function Apply()
    ca.SyncLock()
    ca.Layout()
    ca.ResizeShows()
end

-------------------------------------------------------------------------------
-- Itsu:UI widgets, trimmed
-------------------------------------------------------------------------------
local function Card(y, title)
    local card = CreateFrame("Frame", nil, content)
    card:SetPoint("TOPLEFT", 0, y)
    card:SetWidth(CARD_W)
    local fill = ca.Shape(card, "round", "BACKGROUND", 1, 1, 1, 0.035)
    fill:SetAllPoints()
    local line = ca.Shape(card, "roundline", "BORDER", 1, 1, 1, 0.06)
    line:SetAllPoints()
    card.head = ca.Label(card, 10, 0.55, 0.55, 0.58)
    card.head:SetPoint("TOPLEFT", 16, -12)
    card.head:SetText(string.upper(title))
    return card
end

-- on/off switch on the right, the whole row is the click
local function Switch(parent, y, text, get, set)
    local row = CreateFrame("Button", nil, parent)
    row:SetPoint("TOPLEFT", 16, y)
    row:SetPoint("TOPRIGHT", -16, y)
    row:SetHeight(32)
    local label = ca.Label(row, 13)
    label:SetPoint("LEFT")
    label:SetText(text)
    local track = ca.Shape(row, "round", "ARTWORK")
    track:SetSize(36, 20)
    track:SetPoint("RIGHT")
    local knob = ca.Shape(row, "circle", "OVERLAY")
    knob:SetSize(14, 14)
    local function Sync()
        knob:ClearAllPoints()
        if get() then
            track:SetVertexColor(0.85, 0.48, 0.08, 1)
            knob:SetVertexColor(1, 0.95, 0.88, 1)
            knob:SetPoint("RIGHT", track, "RIGHT", -3, 0)
        else
            track:SetVertexColor(1, 1, 1, 0.12)
            knob:SetVertexColor(0.55, 0.55, 0.58, 1)
            knob:SetPoint("LEFT", track, "LEFT", 3, 0)
        end
    end
    row:SetScript("OnEnter", function() label:SetTextColor(1, 1, 1) end)
    row:SetScript("OnLeave", function() label:SetTextColor(0.9, 0.9, 0.9) end)
    row:SetScript("OnClick", function()
        set(not get())
        Sync()
    end)
    row.Sync = Sync
    Sync()
    return row
end

-- just the switch, for the alert rows
local function Toggle(parent, get, set)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(36, 20)
    local track = ca.Shape(b, "round", "ARTWORK")
    track:SetAllPoints()
    local knob = ca.Shape(b, "circle", "OVERLAY")
    knob:SetSize(14, 14)
    function b.Sync()
        knob:ClearAllPoints()
        if get() then
            track:SetVertexColor(0.85, 0.48, 0.08, 1)
            knob:SetVertexColor(1, 0.95, 0.88, 1)
            knob:SetPoint("RIGHT", track, "RIGHT", -3, 0)
        else
            track:SetVertexColor(1, 1, 1, 0.12)
            knob:SetVertexColor(0.55, 0.55, 0.58, 1)
            knob:SetPoint("LEFT", track, "LEFT", 3, 0)
        end
    end
    b:SetScript("OnClick", function()
        set(not get())
        b.Sync()
    end)
    b.Sync()
    return b
end

-- small rounded check box, amber when on
local function Tick(parent, get, set)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(16, 16)
    local fill = ca.Shape(b, "round", "ARTWORK")
    fill:SetAllPoints()
    local line = ca.Shape(b, "roundline", "BORDER", 1, 1, 1, 0.2)
    line:SetAllPoints()
    local mark = b:CreateTexture(nil, "OVERLAY")
    mark:SetTexture("Interface\\Buttons\\UI-CheckBox-Check")
    mark:SetPoint("TOPLEFT", -3, 3)
    mark:SetPoint("BOTTOMRIGHT", 3, -3)
    mark:SetVertexColor(0.10, 0.07, 0.02)
    function b.Sync()
        b.on = get() and true or false
        fill:SetVertexColor(b.on and 0.85 or 1, b.on and 0.48 or 1, b.on and 0.08 or 1, b.on and 1 or 0.08)
        mark:SetShown(b.on)
    end
    b:SetScript("OnClick", function()
        set(not get())
        b.Sync()
    end)
    b:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM")
        GameTooltip:SetText(self.on and "Untick to leave this button off the alert" or "Tick to put this button back")
        GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
    b.Sync()
    return b
end

-- label + value on top, amber fill track under it
local function Slider(parent, y, text, minV, maxV, step, get, set)
    local f = CreateFrame("Frame", nil, parent)
    f:SetPoint("TOPLEFT", 16, y)
    f:SetPoint("TOPRIGHT", -16, y)
    f:SetHeight(50)
    local label = ca.Label(f, 13)
    label:SetPoint("TOPLEFT")
    label:SetText(text)
    local value = ca.Label(f, 13, 1, 0.70, 0.36)
    value:SetPoint("TOPRIGHT")

    local track = f:CreateTexture(nil, "BACKGROUND")
    track:SetHeight(6)
    track:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -12)
    track:SetPoint("RIGHT")
    track:SetColorTexture(1, 1, 1, 0.08)
    local fill = f:CreateTexture(nil, "ARTWORK")
    fill:SetHeight(6)
    fill:SetPoint("LEFT", track, "LEFT")
    fill:SetColorTexture(1, 0.55, 0, 0.6)

    local slider = CreateFrame("Slider", nil, f, "MinimalSliderTemplate")
    slider:SetPoint("TOPLEFT", track, "TOPLEFT", 0, 6)
    slider:SetPoint("BOTTOMRIGHT", track, "BOTTOMRIGHT", 0, -6)
    slider:SetMinMaxValues(minV, maxV)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)
    local thumb = slider:GetThumbTexture() or slider:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(ITSU_TEX .. "circle")
    thumb:SetSize(16, 16)
    thumb:SetVertexColor(1, 0.60, 0.18, 1)
    slider:SetThumbTexture(thumb)
    local halo = ca.Shape(slider, "circle", "ARTWORK", 1, 0.55, 0, 0.25)
    halo:SetSize(24, 24)
    halo:SetPoint("CENTER", thumb, "CENTER")
    if slider.NineSlice then slider.NineSlice:Hide() end
    if slider.Background then slider.Background:Hide() end

    local function Paint(v)
        value:SetText(v)
        fill:SetWidth(math.max(1, (v - minV) / (maxV - minV) * track:GetWidth()))
    end
    slider:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v / step + 0.5) * step
        Paint(v)
        set(v)
    end)
    -- track has no width til its shown
    f:SetScript("OnShow", function() Paint(get()) end)
    slider:SetValue(get())
    -- another spec / loadout can have another size
    f.Sync = function()
        if slider:GetValue() ~= get() then slider:SetValue(get()) else Paint(get()) end
    end
    return f
end

local function Button(parent, text, w, onClick)
    local b = CreateFrame("Button", nil, parent)
    b:SetSize(w, 26)
    local fill = ca.Shape(b, "round", "BACKGROUND", 1, 1, 1, 0.06)
    fill:SetAllPoints()
    local line = ca.Shape(b, "roundline", "BORDER", 1, 1, 1, 0.12)
    line:SetAllPoints()
    local t = ca.Label(b, 13, 1, 0.70, 0.36)
    t:SetPoint("CENTER")
    t:SetText(text)
    b:SetScript("OnEnter", function() fill:SetVertexColor(1, 1, 1, 0.11) end)
    b:SetScript("OnLeave", function() fill:SetVertexColor(1, 1, 1, 0.06) end)
    b:SetScript("OnClick", onClick)
    return b
end

-- amber chip with the tracking kind
local KIND = {
    cast = { "CAST", "counted from your casts" },
    glow = { "GLOW", "Blizzard lights the button" },
    show = { "BUFF ROW", "Blizzard draws the real buff" },
}
-- label then a row of pills, the picked one goes amber
local function Choice(parent, y, text, opts, get, set)
    local row = CreateFrame("Frame", nil, parent)
    row:SetPoint("TOPLEFT", 16, y)
    row:SetPoint("TOPRIGHT", -16, y)
    row:SetHeight(50)
    local label = ca.Label(row, 13)
    label:SetPoint("TOPLEFT")
    label:SetText(text)
    local pills = {}
    local function Sync()
        for _, b in ipairs(pills) do
            local on = get() == b.key
            b.fill:SetVertexColor(on and 0.85 or 1, on and 0.48 or 1, on and 0.08 or 1, on and 1 or 0.06)
            b.text:SetTextColor(on and 1 or 0.85, on and 0.95 or 0.85, on and 0.88 or 0.87)
        end
    end
    for i, o in ipairs(opts) do
        local b = CreateFrame("Button", nil, row)
        b:SetSize(76, 24)
        b:SetPoint("TOPLEFT", (i - 1) * 82, -22)
        b.key = o[1]
        b.fill = ca.Shape(b, "round", "BACKGROUND", 1, 1, 1, 0.06)
        b.fill:SetAllPoints()
        b.text = ca.Label(b, 12)
        b.text:SetPoint("CENTER")
        b.text:SetText(o[2])
        b:SetScript("OnClick", function()
            set(b.key)
            Sync()
        end)
        pills[i] = b
    end
    row.Sync = Sync
    Sync()
    return row
end

local function Tag(parent, kind)
    local tag = CreateFrame("Frame", nil, parent)
    local fill = ca.Shape(tag, "round", "BACKGROUND", 0.85, 0.48, 0.08, kind == "show" and 0.45 or 0.9)
    fill:SetAllPoints()
    local t = ca.Label(tag, 10, 0.10, 0.07, 0.02)
    t:SetPoint("CENTER")
    t:SetText(KIND[kind][1])
    tag:SetSize(t:GetStringWidth() + 14, 16)
    return tag
end

-------------------------------------------------------------------------------
-- What each alert does, written out
-------------------------------------------------------------------------------
local function Spells(ids, sep)
    local out = {}
    for _, id in ipairs(ids) do out[#out + 1] = ca.Inline(id) .. " " .. ca.Name(id) end
    return table.concat(out, sep or ", ")
end

-- only the casts you really have, a replaced spell shows as its replacement
local function Gains(r)
    local ids = {}
    for id in pairs(r.gain) do ids[#ids + 1] = id end
    ids = ca.Effective(ids)
    table.sort(ids, function(a, b) return ca.Name(a) < ca.Name(b) end)
    local out = {}
    for _, id in ipairs(ids) do
        local n = r.gain[id]
        out[#out + 1] = ca.Inline(id) .. " " .. ca.Name(id) .. ((r.max > 1 or n > 1) and (" +" .. n) or "")
    end
    return table.concat(out, ", ")
end

local function Sequence(r)
    local a = r.a
    local kind = a.kind or "cast"
    local buff = ca.Inline(r.buff) .. " " .. ca.Name(r.buff)
    local press = #r.press > 0 and Spells(r.press, "  ")
    -- window: cast it (or what sets it off), it runs for a while
    if kind == "cast" and not press then
        if r.gain[r.buff] and next(r.gain, next(r.gain)) == nil then
            return buff .. " for " .. r.dur .. "s"
        end
        return Gains(r) .. ARROW .. buff .. " for " .. r.dur .. "s"
    end
    local start
    if kind == "cast" then
        start = Gains(r) .. ARROW .. buff
    elseif kind == "glow" then
        start = buff .. " procs"
    else
        start = buff .. " lands"
    end
    if press then return start .. ARROW .. press end
    return start .. ARROW .. "shows while it's up"
end

local function Details(r)
    local a = r.a
    local out = { KIND[a.kind or "cast"][2] }
    if r.max > 1 then out[#out + 1] = "stacks to " .. r.max .. ", glows when full" end
    for _, n in pairs(r.spend) do
        if n ~= "all" and r.max > 1 then
            out[#out + 1] = "each use takes " .. n
            break
        end
    end
    if r.dur and (a.kind or "cast") == "cast" and #r.pressAll > 0 then out[#out + 1] = "drops after " .. r.dur .. "s" end
    if a.note then out[#out + 1] = a.note end
    return table.concat(out, ", ")
end

local function Row(r)
    local row = cache[r.sig]
    if row then return row end
    row = CreateFrame("Frame", nil, listCard)
    row:SetWidth(CARD_W - 32)
    local holder = CreateFrame("Frame", nil, row)
    holder:SetPoint("TOPLEFT", 0, -4)
    row.p = ca.Dress(holder, r.pressAll, r.buff, PREVIEW)

    -- a tick under each button, untick to leave it off the alert
    local key = r.a.key
    row.ticks = {}
    for i, id in ipairs(r.pressAll) do
        local sl = row.p.slots[i]
        local tick = Tick(row,
            function() return not (ca.db.unchecked[key] and ca.db.unchecked[key][id]) end,
            function(on)
                ca.db.unchecked[key] = ca.db.unchecked[key] or {}
                ca.db.unchecked[key][id] = not on or nil
                if not next(ca.db.unchecked[key]) then ca.db.unchecked[key] = nil end
                ca.Rebuild(true)
            end)
        tick:SetPoint("TOP", sl.frame, "BOTTOM", 0, -4)
        tick.slot = sl
        row.ticks[i] = tick
    end

    local name = ca.Label(row, 14)
    name:SetPoint("TOPLEFT", TEXT_X - 16, -4)
    name:SetText(ca.Name(r.buff))
    local tag = Tag(row, r.a.kind or "cast")
    tag:SetPoint("LEFT", name, "RIGHT", 8, 0)

    local seq = ca.Label(row, 12, 0.85, 0.85, 0.87)
    seq:SetPoint("TOPLEFT", name, "BOTTOMLEFT", 0, -5)
    seq:SetWidth(CARD_W - 32 - (TEXT_X - 16) - SWITCH_W)
    seq:SetJustifyH("LEFT")
    row.seq = seq

    local det = ca.Label(row, 11, 0.55, 0.55, 0.58)
    det:SetPoint("TOPLEFT", seq, "BOTTOMLEFT", 0, -4)
    det:SetWidth(CARD_W - 32 - (TEXT_X - 16) - SWITCH_W)
    det:SetJustifyH("LEFT")
    row.det = det

    local line = row:CreateTexture(nil, "BACKGROUND")
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetColorTexture(1, 1, 1, 0.04)
    -- on / off for this alert, takes effect right away
    row.toggle = Toggle(row,
        function() return not ca.db.disabled[key] end,
        function(on)
            ca.db.disabled[key] = not on or nil
            ca.Rebuild(true)
        end)
    row.toggle:SetPoint("RIGHT", 0, 0)
    row.body = { holder, name, tag, seq, det }
    row.name = name
    cache[r.sig] = row
    return row
end

-- text + ticks follow the current settings. long sequences wrap, so the row grows
local function Refit(row, r)
    row.seq:SetText(Sequence(r))
    row.det:SetText(Details(r))
    for _, tick in ipairs(row.ticks) do
        tick.Sync()
        tick.slot.icon:SetDesaturated(not tick.on)
        tick.slot.frame:SetAlpha(tick.on and 1 or 0.4)
    end
    row.toggle.Sync()
    -- switched off rows go dim, the switch stays bright
    for _, part in ipairs(row.body) do part:SetAlpha(r.off and 0.35 or 1) end
    local left = 4 + PREVIEW + (#row.ticks > 0 and 22 or 0) + 8
    local right = 4 + row.name:GetStringHeight() + 5 + row.seq:GetStringHeight() + 4 + row.det:GetStringHeight() + 10
    row.h = math.ceil(math.max(left, right))
    row:SetHeight(row.h)
end

-- main row in the order it fills, then the buff row
local function FillList()
    if not (win and win:IsShown()) then return end
    for _, row in pairs(cache) do row:Hide() end
    listCard.head:SetText(string.upper("Loaded for " .. ca.ProfileName()))
    win.profile:SetText("Saved for this character on " .. ca.ProfileName())
    for _, sync in ipairs(win.syncs) do sync() end

    local y = -34
    local function Sub(text)
        local s = listCard.subs[text]
        if not s then
            s = ca.Label(listCard, 11, 1, 0.70, 0.36)
            listCard.subs[text] = s
        end
        s:ClearAllPoints()
        s:SetPoint("TOPLEFT", 16, y)
        s:SetText(text)
        s:Show()
        y = y - 20
    end
    for _, s in pairs(listCard.subs) do s:Hide() end

    local main, shows = {}, {}
    for _, r in ipairs(ca.loaded or {}) do
        table.insert(r.a.kind == "show" and shows or main, r)
    end
    for i, group in ipairs({ main, shows }) do
        if #group > 0 then
            Sub(i == 1 and "MAIN ROW, LEFT TO RIGHT AS THEY POP" or "BUFF ROW, UNDER THE MAIN ROW")
            for _, r in ipairs(group) do
                local row = Row(r)
                Refit(row, r)
                row:ClearAllPoints()
                row:SetPoint("TOPLEFT", 16, y)
                row:Show()
                y = y - row.h - 4
            end
            y = y - 8
        end
    end
    if #main + #shows == 0 then Sub("Nothing for this class yet.") end
    listCard:SetHeight(-y + 10)
    content:SetHeight(-listCard.top + listCard:GetHeight() + 20)
end
ca.OnLoaded = FillList

-------------------------------------------------------------------------------
-- Legend
-------------------------------------------------------------------------------
local function Legend(y)
    local card = Card(y, "How to read it")
    local KS, TP, COMBO = 121253, 100780, 228563
    local rows = {
        { press = { KS, TP }, buff = COMBO,
          text = "Big icons are the buttons that use the buff. Every button that does gets its own icon." },
        { press = { KS }, buff = COMBO, zoom = true,
          text = "The small corner icon is the buff that's waiting on you. Here it's Blackout Combo." },
        { press = { KS }, buff = COMBO,
          text = "If the button is on an Itsu:UI bar, the buff goes in a corner of that button instead. Up to 4 per button: top left, top right, bottom left, bottom right." },
        { press = { TP }, buff = 1270990, count = 3,
          text = "The number is how many stacks you've built." },
        { press = { TP }, buff = 1270990, count = 6, glow = true,
          text = "Gold glow means the stacks are full, or Blizzard is lighting the proc. Use it now." },
        { press = { KS }, buff = COMBO, swipe = true,
          text = "The dark swipe is time left before the buff drops." },
        { buff = 120954,
          text = "A buff with no corner icon has nothing to press. It's a defensive or cooldown window, or a buff that works by itself." },
    }
    local ry = -36
    card.previews = {}
    for _, d in ipairs(rows) do
        local holder = CreateFrame("Frame", nil, card)
        holder:SetPoint("TOPLEFT", 16, ry)
        local p = ca.Dress(holder, d.press, d.buff, d.zoom and 40 or PREVIEW)
        if d.count then ca.SetCount(p, d.count) end
        if d.glow then ca.SetGlow(p, true) end
        if d.swipe then card.previews[#card.previews + 1] = p end
        local t = ca.Label(card, 12, 0.85, 0.85, 0.87)
        t:SetPoint("TOPLEFT", TEXT_X, ry - 2)
        t:SetWidth(CARD_W - TEXT_X - 16)
        t:SetJustifyH("LEFT")
        t:SetText(d.text)
        ry = ry - (d.zoom and 52 or 42)
    end

    -- the three ways an alert gets seen
    for _, k in ipairs({ "cast", "glow", "show" }) do
        local tag = Tag(card, k)
        tag:SetPoint("TOPLEFT", 16, ry)
        local t = ca.Label(card, 12, 0.85, 0.85, 0.87)
        t:SetPoint("TOPLEFT", TEXT_X, ry - 1)
        t:SetWidth(CARD_W - TEXT_X - 16)
        t:SetJustifyH("LEFT")
        if k == "cast" then
            t:SetText("Counted from your own casts. Cast the trigger, the icons show. Cast a spender and they go.")
        elseif k == "glow" then
            t:SetText("Random proc that Blizzard glows on your bars. Shows and goes with the glow.")
        else
            t:SetText("Random proc with no glow. Blizzard draws the real buff in its own row under the main one. It can't be counted or make a sound.")
        end
        ry = ry - (k == "show" and 38 or 26)
    end
    card:SetHeight(-ry + 8)
    return card
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------
local function Build()
    win = CreateFrame("Frame", "ItsuUIClassAction", UIParent)
    win:SetSize(WIN_W, WIN_H)
    win:SetPoint("CENTER")
    win:SetFrameStrata("DIALOG")
    win:SetClampedToScreen(true)
    win:SetMovable(true)
    win:EnableMouse(true)
    win:RegisterForDrag("LeftButton")
    win:SetScript("OnDragStart", win.StartMoving)
    win:SetScript("OnDragStop", win.StopMovingOrSizing)
    ca.Glass(win, 0.94, true)
    tinsert(UISpecialFrames, "ItsuUIClassAction")

    local title = ca.Label(win, 16, 1, 0.70, 0.36)
    title:SetPoint("TOPLEFT", 18, -16)
    title:SetText("ClassAction")

    -- round x, goes red on hover
    local close = CreateFrame("Button", nil, win)
    close:SetSize(26, 26)
    close:SetPoint("TOPRIGHT", -10, -10)
    local cbg = ca.Shape(close, "circle", "BACKGROUND", 1, 1, 1, 0.05)
    cbg:SetAllPoints()
    local ring = ca.Shape(close, "ring", "BORDER", 1, 1, 1, 0.12)
    ring:SetAllPoints()
    local x = ca.Label(close, 14, 0.78, 0.78, 0.80)
    x:SetPoint("CENTER", 0, 1)
    x:SetText("x")
    close:SetScript("OnEnter", function()
        x:SetTextColor(1, 0.45, 0.45)
        cbg:SetVertexColor(1, 0.3, 0.3, 0.14)
    end)
    close:SetScript("OnLeave", function()
        x:SetTextColor(0.78, 0.78, 0.80)
        cbg:SetVertexColor(1, 1, 1, 0.05)
    end)
    close:SetScript("OnClick", function() win:Hide() end)

    -- everything under the title scrolls, wheel only
    local scroll = CreateFrame("ScrollFrame", nil, win)
    scroll:SetPoint("TOPLEFT", 24, -50)
    scroll:SetPoint("BOTTOMRIGHT", -24, 16)
    scroll:EnableMouseWheel(true)
    scroll:SetScript("OnMouseWheel", function(self, d)
        local v = self:GetVerticalScroll() - d * 50
        self:SetVerticalScroll(math.max(0, math.min(v, self:GetVerticalScrollRange())))
    end)
    content = CreateFrame("Frame", nil, scroll)
    content:SetSize(CARD_W, 1)
    scroll:SetScrollChild(content)

    local settings = Card(0, "Settings")
    settings:SetHeight(290)
    win.profile = ca.Label(settings, 12, 0.85, 0.85, 0.87)
    win.profile:SetPoint("TOPLEFT", 16, -30)
    local size = Slider(settings, -58, "Icon size", 24, 80, 2,
        function() return ca.db.size end,
        function(v)
            ca.db.size = v
            Apply()
        end)
    local lock = Switch(settings, -112, "Unlock to move",
        function() return ca.char.unlocked end,
        function(v)
            ca.char.unlocked = v
            Apply()
        end)
    -- local glow = Switch(settings, -146, "Glow bar buttons that get a buff", ...)
    local glow = Choice(settings, -150, "Glow on bar buttons that get a buff",
        { { "off", "Off" }, { "soft", "Soft" }, { "proc", "Proc" }, { "border", "Border" } },
        function() return ca.char.barGlow end,
        function(v)
            ca.char.barGlow = v
            ca.RepaintAll()
        end)
    local mouse = Switch(settings, -204, "Corner icons on Mouse Bars",
        function() return ca.char.mouseIcons end,
        function(v)
            ca.char.mouseIcons = v
            ca.RescanBars()
        end)
    local reset = Button(settings, "Reset position", 130, ca.ResetPosition)
    -- reset:SetPoint("TOPLEFT", 16, -210)
    reset:SetPoint("TOPLEFT", 16, -246)
    win.syncs = { size.Sync, lock.Sync, glow.Sync, mouse.Sync }

    local legend = Legend(-302)
    local listY = -302 - legend:GetHeight() - 12
    listCard = Card(listY, "Loaded")
    listCard.top = listY
    listCard.subs = {}

    win:SetScript("OnShow", function()
        lock.Sync()
        for _, p in ipairs(legend.previews) do ca.SetTimer(p, GetTime(), 15) end
        FillList()
    end)
    win:Hide()
end

SLASH_CLASSACTION1 = "/classaction"
SLASH_CLASSACTION2 = "/ca"
SlashCmdList.CLASSACTION = function()
    if not win then Build() end
    win:SetShown(not win:IsShown())
end

end

ns.RegisterModule("classAction", "ClassAction", function()
    local ca = {}
    ns.classAction = ca
    for _, fn in ipairs(ns.caFiles) do fn(ca) end
    ns.OpenClassAction = function()
        if JarForeverConfig then JarForeverConfig:Hide() end
        SlashCmdList.CLASSACTION()
    end

    -- stub page in the Itsu:UI config so it can be found
    ns.RegisterPanel(90.4, "ClassAction", function(b)
        b:Text("Talent combo, proc and defensive alerts for your class. The buff goes in a corner of the Itsu bar buttons that use it.")
        b:Header("ClassAction")
        b:Buttons({ { "Open ClassAction", ns.OpenClassAction, 200 } })
    end, "Tools")
end)
