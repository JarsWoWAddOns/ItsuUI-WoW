-- Itsu:UI config window + minimap button
-- modules add a panel with ns.RegisterPanel, the builder below does the layout

local _, ns = ...
local UI = ns.UI

-- local WINDOW_W, WINDOW_H = 760, 660
-- local SIDEBAR_W = 150
-- local CONTENT_W = 540
local WINDOW_W, WINDOW_H = 800, 680
local SIDEBAR_W = 176
local CONTENT_W = 564
-- padding inside a section card
local CARD_PAD = 16
local TEXT_SIZE = 13
-- minimap button + title bar icon
local CONFIG_ICON = "Interface\\AddOns\\ItsuUI\\textures\\icon.tga"

local function NewLabel(parent, size, color, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs:SetFont(ns.GetFont(), size, "")
    fs:SetTextColor(unpack(color))
    return fs
end

-------------------------------------------------------------------------------
-- Builder, one per panel. y goes down as widgets get added
-------------------------------------------------------------------------------
local Builder = {}
Builder.__index = Builder

-- width a widget gets, less inside a card
function Builder:W()
    return (self.width or CONTENT_W) - 2 * (self.inset or 0)
end

function Builder:Place(widget, height)
    widget:SetPoint("TOPLEFT", self.content, "TOPLEFT", self.inset or 0, self.y)
    self.y = self.y - height
    self.content:SetHeight(math.abs(self.y) + 20)
end

-- close the open section card, its height is known now
function Builder:CloseCard()
    local card = self.card
    if not card then return end
    self.y = self.y - 10
    card:SetHeight(card.top - self.y)
    self.card, self.inset = nil, 0
    self.content:SetHeight(math.abs(self.y) + 20)
end

function Builder:Spacer(height)
    self.y = self.y - height
end

function Builder:OnRefresh(fn)
    self.refreshers[#self.refreshers + 1] = fn
end

function Builder:Refresh()
    self.refreshing = true
    for _, fn in ipairs(self.refreshers) do fn() end
    self.refreshing = false
end

-- pad stops + search hits. act is X, left / right the d-pad sideways
function Builder:Find(frame, label, item, note)
    self.found[#self.found + 1] = { frame = frame, label = label, header = self.header, item = item, note = note }
end

function Builder:Item(frame, label, act, left, right)
    local it = { frame = frame, act = act, left = left, right = right }
    self.items[#self.items + 1] = it
    self:Find(frame, label, it)
    return it
end

function Builder:Custom(height)
    local f = CreateFrame("Frame", nil, self.content)
    f:SetSize(self:W(), height)
    self:Place(f, height)
    return f
end

-- function Builder:Header(text)
--     self:Spacer(10)
--     local f = self:Custom(26)
--     local label = NewLabel(f, 10, UI.textDim)
--     label:SetPoint("LEFT", 0, 0)
--     label:SetText(string.upper(text))
--     local line = f:CreateTexture(nil, "ARTWORK")
--     line:SetHeight(1)
--     line:SetPoint("LEFT", label, "RIGHT", 8, 0)
--     line:SetPoint("RIGHT", f, "RIGHT", 0, 0)
--     line:SetColorTexture(UI.border[1], UI.border[2], UI.border[3], 0.5)
--     return f
-- end

-- every header starts a card, everything after it sits inside til the next one
function Builder:Header(text)
    self:CloseCard()
    self:Spacer(self.y == 0 and 2 or 12)
    local card = CreateFrame("Frame", nil, self.content)
    card:SetPoint("TOPLEFT", 0, self.y)
    card:SetWidth(self.width or CONTENT_W)
    -- under the widgets, they sit one level up on content
    card:SetFrameLevel(self.content:GetFrameLevel())
    local fill = ns.Shape(card, "round", "BACKGROUND", 1, 1, 1, 0.035)
    fill:SetAllPoints()
    local line = ns.Shape(card, "roundline", "BORDER", 1, 1, 1, 0.06)
    line:SetAllPoints()
    card.top = self.y
    self.card, self.inset = card, CARD_PAD
    self:Spacer(12)
    local f = self:Custom(22)
    local label = NewLabel(f, 10, UI.textDim)
    label:SetPoint("TOPLEFT", 0, 0)
    label:SetText(string.upper(text))
    self.header = text
    self:Find(f, text)
    return f
end

-- text can be a string or a function that gets re-read on refresh
function Builder:Text(text, color)
    local f = self:Custom(20)
    local label = NewLabel(f, 12, color or UI.textDim)
    label:SetPoint("LEFT", 0, 0)
    label:SetPoint("RIGHT", 0, 0)
    label:SetJustifyH("LEFT")
    if type(text) == "function" then
        self:OnRefresh(function() label:SetText(text()) end)
        label:SetText(text())
    else
        label:SetText(text)
    end
    f.label = label
    return f
end

-- wrapped text, as tall as it needs to be
function Builder:Note(text, color)
    local f = CreateFrame("Frame", nil, self.content)
    local label = NewLabel(f, 12, color or UI.textDim)
    label:SetPoint("TOPLEFT", 0, -2)
    label:SetWidth(self:W())
    label:SetJustifyH("LEFT")
    label:SetText(text)
    local h = math.max(20, math.ceil(label:GetStringHeight()) + 8)
    f:SetSize(self:W(), h)
    self:Place(f, h)
    self:Find(f, text, nil, true)
    return f
end

-- on/off switch on the right, the whole row is the click
function Builder:Check(text, get, set)
    local f = self:Custom(32)
    local box = CreateFrame("Button", nil, f)
    box:SetAllPoints()
    local track = ns.Shape(box, "round", "ARTWORK")
    track:SetSize(36, 20)
    track:SetPoint("RIGHT", 0, 0)
    local knob = ns.Shape(box, "circle", "OVERLAY")
    knob:SetSize(14, 14)
    local label = NewLabel(f, TEXT_SIZE, UI.text)
    label:SetPoint("LEFT", 0, 0)
    label:SetText(text)
    local line = f:CreateTexture(nil, "BACKGROUND")
    line:SetHeight(1)
    line:SetPoint("BOTTOMLEFT")
    line:SetPoint("BOTTOMRIGHT")
    line:SetColorTexture(1, 1, 1, 0.04)

    local function Sync()
        local on = get() and true or false
        knob:ClearAllPoints()
        if on then
            track:SetVertexColor(0.85, 0.48, 0.08, 1)
            knob:SetVertexColor(1, 0.95, 0.88, 1)
            knob:SetPoint("RIGHT", track, "RIGHT", -3, 0)
        else
            track:SetVertexColor(1, 1, 1, 0.12)
            knob:SetVertexColor(0.55, 0.55, 0.58, 1)
            knob:SetPoint("LEFT", track, "LEFT", 3, 0)
        end
    end
    box:SetScript("OnEnter", function() label:SetTextColor(1, 1, 1) end)
    box:SetScript("OnLeave", function() label:SetTextColor(unpack(UI.text)) end)
    box:SetScript("OnClick", function()
        set(not get())
        Sync()
    end)
    self:OnRefresh(Sync)
    Sync()
    local function Flip() box:Click() end
    self:Item(f, text, Flip, Flip, Flip)
    return f
end

function Builder:Slider(text, minVal, maxVal, step, get, set, fmt)
    local builder = self
    local f = self:Custom(50)
    fmt = fmt or function(v) return tostring(v) end

    local label = NewLabel(f, TEXT_SIZE, UI.text)
    label:SetPoint("TOPLEFT", 0, 0)
    label:SetText(text)
    local value = NewLabel(f, TEXT_SIZE, { 1, 0.70, 0.36, 1 })
    value:SetPoint("TOPRIGHT", 0, 0)

    local track = f:CreateTexture(nil, "BACKGROUND")
    track:SetHeight(6)
    track:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -12)
    track:SetPoint("RIGHT", f, "RIGHT", 0, 0)
    track:SetColorTexture(1, 1, 1, 0.08)

    local fill = f:CreateTexture(nil, "ARTWORK")
    fill:SetHeight(6)
    fill:SetPoint("LEFT", track, "LEFT")
    fill:SetColorTexture(unpack(UI.sliderFill))

    local slider = CreateFrame("Slider", nil, f, "MinimalSliderTemplate")
    slider:SetPoint("TOPLEFT", track, "TOPLEFT", 0, 6)
    slider:SetPoint("BOTTOMRIGHT", track, "BOTTOMRIGHT", 0, -6)
    slider:SetMinMaxValues(minVal, maxVal)
    slider:SetValueStep(step)
    slider:SetObeyStepOnDrag(true)

    -- round thumb with a soft halo
    local thumb = slider:GetThumbTexture() or slider:CreateTexture(nil, "OVERLAY")
    thumb:SetTexture(ns.UI_TEX .. "circle")
    thumb:SetSize(16, 16)
    thumb:SetVertexColor(1, 0.60, 0.18, 1)
    slider:SetThumbTexture(thumb)
    local halo = ns.Shape(slider, "circle", "ARTWORK", 1, 0.55, 0, 0.25)
    halo:SetSize(24, 24)
    halo:SetPoint("CENTER", thumb, "CENTER")
    if slider.NineSlice then slider.NineSlice:Hide() end
    if slider.Background then slider.Background:Hide() end

    local function Show(v)
        value:SetText(fmt(v))
        local pct = (v - minVal) / (maxVal - minVal)
        fill:SetWidth(math.max(1, pct * track:GetWidth()))
    end

    slider:SetScript("OnValueChanged", function(_, v)
        v = math.floor(v / step + 0.5) * step
        Show(v)
        if not builder.refreshing then set(v) end
    end)
    -- track has no width til its shown
    f:SetScript("OnShow", function() Show(get()) end)

    self:OnRefresh(function()
        slider:SetValue(get())
        Show(get())
    end)
    self.refreshing = true
    slider:SetValue(get())
    self.refreshing = false

    -- pad: about 40 presses end to end, hold L2 for single steps
    local function Nudge(dir)
        return function()
            local span = (maxVal - minVal) / step
            local d = step * ((IsShiftKeyDown() or span <= 40) and 1 or math.floor(span / 40))
            slider:SetValue(math.max(minVal, math.min(maxVal, slider:GetValue() + dir * d)))
        end
    end
    self:Item(f, text, nil, Nudge(-1), Nudge(1)).slider = true
    return f
end

function Builder:Dropdown(text, getText, setupMenu)
    local f = self:Custom(56)
    local label = NewLabel(f, TEXT_SIZE, UI.text)
    label:SetPoint("TOPLEFT", 0, 0)
    label:SetText(text)
    local dd = CreateFrame("DropdownButton", nil, f, "WowStyle1DropdownTemplate")
    dd:SetPoint("TOPLEFT", label, "BOTTOMLEFT", 0, -8)
    dd:SetWidth(self:W())
    dd:SetDefaultText(getText())
    dd:SetupMenu(setupMenu)
    self:OnRefresh(function()
        dd:GenerateMenu()
        dd:SetDefaultText(getText())
    end)
    -- blizzards menu cant be walked with the pad, ns.PickList redraws it as a plain list
    local builder = self
    self:Item(f, text, function() ns.PickList(text, setupMenu, dd, builder) end)
    return f
end

-- rounded button. fill alpha moves on hover / press
-- lives in Core now so the other windows can use it too
function Builder:NewButton(parent, text, width, height, onClick)
    return ns.Button(parent, text, width, height, onClick, TEXT_SIZE)
end

-- row of buttons, list = { {text, fn}, {text, fn} }
function Builder:Buttons(list)
    local f = self:Custom(36)
    local x = 0
    for _, item in ipairs(list) do
        local width = item[3] or 140
        local btn = self:NewButton(f, item[1], width, 28, item[2])
        btn:SetPoint("LEFT", x, 0)
        x = x + width + 8
        if item.key then f[item.key] = btn end
        self:Item(btn, item[1], function() btn:Click() end)
    end
    return f
end

-- radio style row, options = { {label, value}, ... }
function Builder:Toggle(text, options, get, set)
    local f = self:Custom(40)
    local label = NewLabel(f, TEXT_SIZE, UI.text)
    label:SetPoint("LEFT", 0, 0)
    label:SetText(text)

    -- segmented control: dark well, the picked one is a filled amber pill
    -- 4 options at 100 ran past the card, squeeze them to fit
    local bw = math.min(100, math.floor((self:W() - 186) / #options))
    local well = CreateFrame("Frame", nil, f)
    well:SetPoint("LEFT", 180, 0)
    -- well:SetSize(#options * 100 + 6, 34)
    well:SetSize(#options * bw + 6, 34)
    local wf = ns.Shape(well, "round", "BACKGROUND", 0, 0, 0, 0.35)
    wf:SetAllPoints()
    local wl = ns.Shape(well, "roundline", "BORDER", 1, 1, 1, 0.06)
    wl:SetAllPoints()

    local btns = {}
    local function Sync()
        for _, b in ipairs(btns) do
            local on = b.value == get()
            b.fill:SetVertexColor(0.85, 0.48, 0.08, on and 1 or 0)
            b.label:SetTextColor(on and 0.10 or 0.66, on and 0.07 or 0.66, on and 0.02 or 0.69)
        end
    end
    local x = 3
    for _, opt in ipairs(options) do
        local b = self:NewButton(well, opt[1], bw, 28, function()
            set(opt[2])
            Sync()
        end)
        b.value = opt[2]
        b:SetPoint("LEFT", x, 0)
        b.line:Hide()
        -- no hover color on these, it fights the selected state
        b:SetScript("OnEnter", nil)
        b:SetScript("OnLeave", nil)
        b:SetScript("OnMouseDown", nil)
        b:SetScript("OnMouseUp", nil)
        btns[#btns + 1] = b
        x = x + bw
    end
    self:OnRefresh(Sync)
    Sync()
    local function Step(d, wrap)
        return function()
            local i = 1
            for k, opt in ipairs(options) do
                if opt[2] == get() then i = k end
            end
            i = i + d
            if wrap then i = (i - 1) % #options + 1 end
            if options[i] then
                set(options[i][2])
                Sync()
            end
        end
    end
    self:Item(f, text, Step(1, true), Step(-1), Step(1))
    return f
end

-- click to go to the next value, options = { {label, value}, ... }
function Builder:Cycle(text, options, get, set)
    local f = self:Custom(32)
    local label = NewLabel(f, TEXT_SIZE, UI.text)
    label:SetPoint("LEFT", 0, 0)
    label:SetText(text)

    local btn
    local function Sync()
        local cur = get()
        local shown = cur
        for _, opt in ipairs(options) do
            if opt[2] == cur then shown = opt[1] end
        end
        btn.label:SetText(shown)
    end
    btn = self:NewButton(f, "", 200, 26, function()
        local cur, nextIndex = get(), 1
        for i, opt in ipairs(options) do
            if opt[2] == cur then nextIndex = i % #options + 1 end
        end
        set(options[nextIndex][2])
        Sync()
    end)
    btn:SetPoint("LEFT", 180, 0)
    self:OnRefresh(Sync)
    Sync()
    local function Back()
        local cur, i = get(), 1
        for k, opt in ipairs(options) do
            if opt[2] == cur then i = (k - 2) % #options + 1 end
        end
        set(options[i][2])
        Sync()
    end
    local function Next() btn:Click() end
    self:Item(f, text, Next, Back, Next)
    return f
end

function Builder:NewEditBox(parent, width, height)
    local box = CreateFrame("EditBox", nil, parent)
    box:SetSize(width, height)
    box:SetFontObject(ChatFontNormal)
    box:SetAutoFocus(false)
    box:SetMaxLetters(50)
    box:SetTextInsets(10, 10, 0, 0)
    local fill = ns.Shape(box, "round", "BACKGROUND", 0, 0, 0, 0.30)
    fill:SetAllPoints()
    local line = ns.Shape(box, "roundline", "BORDER", 1, 1, 1, 0.10)
    line:SetAllPoints()
    box:SetScript("OnEditFocusGained", function() line:SetVertexColor(1, 0.60, 0.18, 0.8) end)
    box:SetScript("OnEditFocusLost", function() line:SetVertexColor(1, 1, 1, 0.10) end)
    box:SetScript("OnEscapePressed", function(s) s:ClearFocus() end)
    box:SetScript("OnEnterPressed", function(s) s:ClearFocus() end)
    return box
end

-- label + text box, get is re-read on refresh
function Builder:Input(text, get)
    local f = self:Custom(34)
    local label = NewLabel(f, TEXT_SIZE, UI.text)
    label:SetPoint("LEFT", 0, 0)
    label:SetText(text)
    local box = self:NewEditBox(f, 340, 26)
    box:SetPoint("LEFT", 180, 0)
    box:SetText(get() or "")
    self:OnRefresh(function() box:SetText(get() or "") end)
    f.box = box
    self:Item(f, text, function() box:SetFocus() end)
    return f
end

-- builder for a page outside this window (prog auras has its own). caller sets the
-- content as its scroll child and calls CloseCard when done adding
function ns.NewBuilder(parent, width)
    local content = CreateFrame("Frame", nil, parent)
    content:SetSize(width, 1)
    return setmetatable({ content = content, y = 0, refreshers = {}, items = {}, found = {}, width = width }, Builder)
end

-------------------------------------------------------------------------------
-- Shared menu helpers
-------------------------------------------------------------------------------
-- long lists go into columns. blizzards scroll mode reads its scrollbar size, which 12.1.7
-- hands our (tainted) menus as a secret, so open and close both error
function ns.MenuColumns(root, count)
    local cols = math.ceil(count / 18)
    if cols > 1 and root.SetGridMode and MenuConstants and MenuConstants.VerticalGridDirection then
        root:SetGridMode(MenuConstants.VerticalGridDirection, cols, 10)
    end
end

function ns.BuildMediaMenu(root, mediaType, get, set)
    -- root:SetScrollMode(400)
    ns.MenuColumns(root, #ns.LSM:List(mediaType))
    for _, name in ipairs(ns.LSM:List(mediaType)) do
        root:CreateRadio(name,
            function() return get() == name end,
            function() set(name) end)
    end
end

-------------------------------------------------------------------------------
-- Window
-------------------------------------------------------------------------------
local window, activeTab
local tabs = {}
local nav = { i = 1 } -- pad cursor, index into the open page's visible items
local overlay, search, flash

-- sidebar rows, a group only lists its pages while it's open. the list scrolls
-- under the search box once it runs past the bottom
local ROW_H = 34
local sideRows, openGroup = {}, nil
local sideScroll, sideList
local function LayoutSidebar()
    local row = 0
    for _, r in ipairs(sideRows) do
        local show = r.head or not r.group or r.group == openGroup
        r.frame:SetShown(show)
        if show then
            -- r.frame:SetPoint("TOPLEFT", 10, -52 - row * 34) -- search box on top
            r.frame:ClearAllPoints()
            r.frame:SetPoint("TOPLEFT", 10, -row * ROW_H)
            r.frame.sideY = row * ROW_H
            row = row + 1
        end
        if r.head then r.frame.label:SetText((r.group == openGroup and "-  " or "+  ") .. string.upper(r.group)) end
    end
    sideList:SetHeight(math.max(1, row * ROW_H))
    sideScroll:UpdateScrollChildRect()
    sideScroll:SetVerticalScroll(math.min(sideScroll:GetVerticalScroll(), sideScroll:GetVerticalScrollRange()))
end

-- keep the picked page in view, the pad shoulders can land anywhere
local function SidebarShow(btn)
    local y, top, h = btn.sideY, sideScroll:GetVerticalScroll(), sideScroll:GetHeight()
    if not y then return end
    if y < top then
        sideScroll:SetVerticalScroll(y)
    elseif y + ROW_H > top + h then
        sideScroll:SetVerticalScroll(math.min(y + ROW_H - h, sideScroll:GetVerticalScrollRange()))
    end
end

local function EnsureBuilt(tab)
    if tab.builder then return false end
    local content = CreateFrame("Frame", nil, tab.scroll)
    content:SetSize(CONTENT_W, 1)
    tab.scroll:SetScrollChild(content)
    tab.builder = setmetatable({ content = content, y = 0, refreshers = {}, items = {}, found = {} }, Builder)
    tab.info.build(tab.builder)
    tab.builder:CloseCard()
    return true
end

local function ShowTab(tab)
    if overlay and overlay:IsShown() then overlay:Hide() end
    if activeTab then
        activeTab.panel:Hide()
        activeTab.button.bg:SetVertexColor(1, 0.55, 0, 0)
        activeTab.button.label:SetTextColor(unpack(UI.text))
    end
    activeTab = tab
    if openGroup ~= tab.info.group then
        openGroup = tab.info.group
        LayoutSidebar()
    end
    SidebarShow(tab.button)
    -- picked page: tinted pill, warm text
    tab.button.bg:SetVertexColor(1, 0.55, 0, 0.16)
    tab.button.label:SetTextColor(1, 0.70, 0.36)

    -- build on first look so opening the window stays quick. search builds the rest
    if not EnsureBuilt(tab) then tab.builder:Refresh() end
    nav.i = 1
    tab.panel:Show()
end

-- controls on the open page the pad can land on, greyed out rows get skipped
local function Items()
    local out = {}
    if not (activeTab and activeTab.builder) then return out end
    for _, it in ipairs(activeTab.builder.items) do
        if it.frame:IsVisible() and it.frame:GetEffectiveAlpha() > 0.5 then out[#out + 1] = it end
    end
    return out
end

local function ScrollTo(frame)
    local scroll = activeTab.scroll
    local content = scroll:GetScrollChild()
    if not (content:GetTop() and frame:GetTop()) then return end
    local top = content:GetTop() - frame:GetTop()
    local bottom = content:GetTop() - frame:GetBottom()
    local cur, h = scroll:GetVerticalScroll(), scroll:GetHeight()
    if top - 24 < cur then
        scroll:SetVerticalScroll(math.max(0, top - 24))
    elseif bottom + 24 > cur + h then
        scroll:SetVerticalScroll(math.min(scroll:GetVerticalScrollRange(), bottom + 24 - h))
    end
end

local function Flash(frame)
    flash:SetParent(frame)
    flash:ClearAllPoints()
    flash:SetPoint("TOPLEFT", frame, "TOPLEFT", -6, 4)
    flash:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", 6, -4)
    flash:SetFrameLevel(frame:GetFrameLevel() + 3)
    flash.anim:Stop()
    flash:Show()
    flash.anim:Play()
end

local function Plain(s)
    return (s:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("|T.-|t", ""):gsub("\n", " "))
end

-- header without its "(hint)"
local function Short(s)
    return (Plain(s):gsub("%s*%(.*%)%s*$", ""))
end

-------------------------------------------------------------------------------
-- List overlay over the page: dropdowns on the pad, and search results
-------------------------------------------------------------------------------
local OV_ROWS, OV_ROW_H = 13, 36

local function OverlayPaint()
    local o = overlay
    local n = #o.entries
    o.sel = math.max(1, math.min(o.sel, n))
    if o.sel <= o.top then
        o.top = o.sel - 1
    elseif o.sel > o.top + OV_ROWS then
        o.top = o.sel - OV_ROWS
    end
    o.top = math.max(0, math.min(o.top, n - OV_ROWS))
    for i, row in ipairs(o.rows) do
        local e = o.entries[o.top + i]
        row.entry = e
        row:SetShown(e ~= nil)
        if e then
            row.text:SetText(e.text)
            row.sub:SetText(e.sub or "")
            if e.title then
                row.text:SetTextColor(unpack(UI.textDim))
            elseif e.on then
                row.text:SetTextColor(1, 0.70, 0.36)
            else
                row.text:SetTextColor(unpack(UI.text))
            end
            row.fill:SetVertexColor(1, 0.55, 0, o.top + i == o.sel and 0.10 or 0)
        end
    end
    o.empty:SetShown(n == 0)
    o.count:SetText(n > OV_ROWS and string.format("%d-%d of %d", o.top + 1, math.min(n, o.top + OV_ROWS), n) or "")
end

-- titles cant be picked, step over them
local function OverlayMove(d)
    local o, n = overlay, #overlay.entries
    for _ = 1, n do
        o.sel = (o.sel - 1 + d) % n + 1
        if not o.entries[o.sel].title then return end
    end
end

local function OpenOverlay(title, entries, mode)
    local o = overlay
    o.title:SetText(title)
    o.entries, o.mode, o.top, o.sel = entries, mode, 0, 1
    if entries[1] and entries[1].title then OverlayMove(1) end
    for i, e in ipairs(entries) do
        if e.on then o.sel = i end
    end
    o:Show()
    OverlayPaint()
end

local function CloseOverlay()
    overlay:Hide()
    if overlay.mode == "search" and search:GetText() ~= "" then search:SetText("") end
end

local function OverlayPick(e)
    if not e or e.title or not e.pick then return end
    overlay:Hide()
    e.pick()
end

-- run a dropdown's menu builder against a stand in root and keep what it adds.
-- dividers, scroll mode and tooltips fall through to the no-op
local function MenuEntries(setupMenu, dd)
    local list = {}
    local Root
    local function Add(depth, e)
        e.text = string.rep("    ", depth) .. (e.text or "")
        if not e.pick then e.title = true end
        list[#list + 1] = e
        return Root(depth + 1)
    end
    Root = function(depth)
        local r = {}
        function r:CreateRadio(text, isSel, pick, data)
            return Add(depth, { text = text, on = isSel and isSel(data), pick = pick and function() pick(data) end })
        end
        r.CreateCheckbox = r.CreateRadio
        function r:CreateButton(text, pick, data)
            return Add(depth, { text = text, pick = pick and function() pick(data) end })
        end
        function r:CreateTitle(text)
            return Add(depth, { text = text, title = true })
        end
        return setmetatable(r, { __index = function() return function() return r end end })
    end
    setupMenu(dd, Root(0))
    return list
end

function ns.PickList(label, setupMenu, dd, builder)
    local entries = MenuEntries(setupMenu, dd)
    for _, e in ipairs(entries) do
        local pick = e.pick
        if pick then e.pick = function() pick(); builder:Refresh() end end
    end
    OpenOverlay(Short(label), entries, "pick")
end

-------------------------------------------------------------------------------
-- Search: every page gets built once, then labels, headers and notes are matched
-------------------------------------------------------------------------------
local function Jump(tab, e)
    search:SetText("")
    search:ClearFocus()
    ShowTab(tab)
    if not e then return end
    local list = Items()
    local top = e.frame:GetTop() or 0
    for i, it in ipairs(list) do
        if it == e.item or (not e.item and (it.frame:GetTop() or 0) <= top + 1) then
            nav.i = i
            break
        end
    end
    -- give the page a frame to lay out before measuring
    C_Timer.After(0, function()
        ScrollTo(e.frame)
        Flash(e.frame)
        if ns.js and ns.js.PanelChanged then ns.js.PanelChanged() end
    end)
end

local function Snip(text, q)
    local at = text:lower():find(q, 1, true) or 1
    local s = math.max(1, at - 24)
    return (s > 1 and "..." or "") .. text:sub(s, s + 64) .. (s + 64 < #text and "..." or "")
end

local function Search(q)
    q = q:lower()
    local out = {}
    for _, tab in ipairs(tabs) do
        EnsureBuilt(tab)
        local page, group = tab.info.name, tab.info.group
        if page:lower():find(q, 1, true) or (group and group:lower():find(q, 1, true)) then
            out[#out + 1] = { text = page, sub = group and (group .. "  >  page") or "page", pick = function() Jump(tab) end }
        end
        for _, e in ipairs(tab.builder.found) do
            local text = Plain(e.label)
            if text:lower():find(q, 1, true) then
                local where = page
                if e.header and e.header ~= e.label then where = where .. "  >  " .. Short(e.header) end
                out[#out + 1] = {
                    text = e.note and Snip(text, q) or text,
                    sub = where,
                    pick = function() Jump(tab, e) end,
                }
            end
        end
    end
    return out
end

-------------------------------------------------------------------------------
-- Pad: Interact.lua asks Menus.lua's MenuNav, that asks this while the window is up
-------------------------------------------------------------------------------
local function PageStep(d)
    local cur = 1
    for i, t in ipairs(tabs) do
        if t == activeTab then cur = i end
    end
    ShowTab(tabs[(cur - 1 + d) % #tabs + 1])
    activeTab.scroll:SetVerticalScroll(0)
end

local function OverlayKey(key)
    if key == "PADDUP" then
        OverlayMove(-1)
    elseif key == "PADDDOWN" then
        OverlayMove(1)
    elseif key == "PADDLEFT" or key == "PADDRIGHT" then
        -- a page at a time on long lists (fonts)
        for _ = 1, OV_ROWS - 1 do OverlayMove(key == "PADDLEFT" and -1 or 1) end
    elseif key == "PAD3" then
        OverlayPick(overlay.entries[overlay.sel])
        return
    elseif key == "PAD2" or key == "PADFORWARD" then
        CloseOverlay()
        search:ClearFocus()
        return
    end
    OverlayPaint()
end

local function G(key) return GetBindingText(key, 1) end

local cfgNav = {
    Key = function(key)
        if overlay:IsShown() then return OverlayKey(key) end
        local list = Items()
        nav.i = math.max(1, math.min(nav.i, #list))
        local it = list[nav.i]
        if key == "PADDUP" and #list > 0 then
            nav.i = nav.i > 1 and nav.i - 1 or #list
        elseif key == "PADDDOWN" and #list > 0 then
            nav.i = nav.i < #list and nav.i + 1 or 1
        elseif key == "PADDLEFT" then
            if it and it.left then it.left() end
        elseif key == "PADDRIGHT" then
            if it and it.right then it.right() end
        elseif key == "PAD3" then
            if it and it.act then it.act() end
        elseif key == "PADLSHOULDER" or key == "PADRSHOULDER" then
            PageStep(key == "PADLSHOULDER" and -1 or 1)
        elseif key == "PAD4" then
            search:SetFocus()
            return
        elseif key == "PAD2" or key == "PADFORWARD" then
            window:Hide()
            return
        end
        local now = not overlay:IsShown() and Items()[nav.i]
        if now then ScrollTo(now.frame) end
    end,
    Current = function()
        if overlay:IsShown() then
            local row = overlay.rows[overlay.sel - overlay.top]
            return row and row:IsShown() and row or nil
        end
        local it = Items()[nav.i]
        return it and it.frame
    end,
    Legend = function()
        if overlay:IsShown() then
            return { { "PAD3", "Pick" }, { "PAD2", "Back" }, { "PADDLEFT", G("PADDRIGHT") .. " Page" }, { "NAV", "Move" } }
        end
        local it = Items()[nav.i]
        local list = {}
        if it and it.act then list[#list + 1] = { "PAD3", "Select" } end
        if it and it.left then
            list[#list + 1] = { "PADDLEFT", G("PADDRIGHT") .. (it.slider and (" Adjust, hold " .. G("PADLTRIGGER") .. " for fine") or " Change") }
        end
        list[#list + 1] = { "PADLSHOULDER", G("PADRSHOULDER") .. " Page" }
        list[#list + 1] = { "PAD4", "Search" }
        list[#list + 1] = { "PAD2", "Close" }
        list[#list + 1] = { "NAV", "Move" }
        return list
    end,
    Anchor = function() return window end,
}

function ns.ConfigNav()
    if window and window:IsShown() then return cfgNav end
end

local function CreateWindow()
    if window then return window end

    table.sort(ns.panelList, function(a, b) return a.order < b.order end)

    local f = CreateFrame("Frame", "JarForeverConfig", UIParent)
    window = f
    f:SetSize(WINDOW_W, WINDOW_H)
    f:SetPoint("CENTER")
    -- smoked glass, the world shows through a little
    ns.Glass(f, 0.84, "round", true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetFrameStrata("DIALOG")
    f:SetScale(ns.db.general.configScale)
    f:Hide()
    tinsert(UISpecialFrames, "JarForeverConfig")

    local titleBar = CreateFrame("Frame", nil, f)
    titleBar:SetHeight(48)
    titleBar:SetPoint("TOPLEFT", 0, 0)
    titleBar:SetPoint("TOPRIGHT", 0, 0)
    local titleLine = titleBar:CreateTexture(nil, "BORDER")
    titleLine:SetHeight(1)
    titleLine:SetPoint("BOTTOMLEFT", 1, 0)
    titleLine:SetPoint("BOTTOMRIGHT", -1, 0)
    titleLine:SetColorTexture(1, 1, 1, 0.06)

    local iconRing = ns.Shape(titleBar, "circle", "ARTWORK", 1, 0.55, 0, 0.35)
    iconRing:SetSize(30, 30)
    iconRing:SetPoint("LEFT", 14, 0)
    local titleIcon = titleBar:CreateTexture(nil, "ARTWORK", nil, 2)
    titleIcon:SetSize(26, 26)
    titleIcon:SetPoint("CENTER", iconRing, "CENTER")
    titleIcon:SetTexture(CONFIG_ICON)
    ns.RoundIcon(titleIcon)

    local title = NewLabel(titleBar, 17, { 0.95, 0.95, 0.96, 1 })
    title:SetPoint("LEFT", iconRing, "RIGHT", 10, 0)
    title:SetText("Itsu:UI")
    local version = NewLabel(titleBar, 12, UI.textDim)
    version:SetPoint("BOTTOMLEFT", title, "BOTTOMRIGHT", 8, 1)
    version:SetText(C_AddOns.GetAddOnMetadata("ItsuUI", "Version") or "")

    local closeBtn = ns.CloseButton(titleBar, function() f:Hide() end)
    closeBtn:SetPoint("RIGHT", -12, 0)

    local sidebar = CreateFrame("Frame", nil, f)
    sidebar:SetPoint("TOPLEFT", titleBar, "BOTTOMLEFT", 0, 0)
    sidebar:SetPoint("BOTTOMLEFT", 0, 0)
    sidebar:SetWidth(SIDEBAR_W)
    local sideLine = sidebar:CreateTexture(nil, "BORDER")
    sideLine:SetWidth(1)
    sideLine:SetPoint("TOPRIGHT", 0, 0)
    sideLine:SetPoint("BOTTOMRIGHT", 0, 1)
    sideLine:SetColorTexture(1, 1, 1, 0.06)

    search = Builder:NewEditBox(sidebar, SIDEBAR_W - 20, 30)
    search:SetPoint("TOPLEFT", 10, -12)
    search:SetFontObject(GameFontHighlight)
    search:SetTextInsets(28, 8, 0, 0)
    local glass = sidebar:CreateTexture(nil, "OVERLAY")
    glass:SetSize(14, 14)
    glass:SetPoint("LEFT", search, "LEFT", 9, 0)
    glass:SetTexture("Interface\\Common\\UI-Searchbox-Icon")
    glass:SetVertexColor(0.7, 0.7, 0.72)
    local hint = NewLabel(search, 12, UI.textDim)
    hint:SetPoint("LEFT", 28, 0)
    hint:SetText("Search")
    search:SetScript("OnTextChanged", function(self)
        local q = strtrim(self:GetText())
        hint:SetShown(self:GetText() == "")
        if #q >= 2 then
            OpenOverlay("Search:  " .. q, Search(q), "search")
        elseif overlay.mode == "search" and overlay:IsShown() then
            CloseOverlay()
        end
    end)
    search:SetScript("OnEnterPressed", function(self)
        if overlay:IsShown() and overlay.mode == "search" then OverlayPick(overlay.entries[overlay.sel]) end
        self:ClearFocus()
    end)
    search:SetScript("OnEscapePressed", function(self)
        self:SetText("")
        self:ClearFocus()
    end)
    search:SetScript("OnArrowPressed", function(_, key)
        if not overlay:IsShown() then return end
        if key == "UP" then OverlayMove(-1) elseif key == "DOWN" then OverlayMove(1) end
        OverlayPaint()
    end)

    sideScroll = CreateFrame("ScrollFrame", nil, sidebar)
    sideScroll:SetPoint("TOPLEFT", 0, -52) -- search box on top
    sideScroll:SetPoint("BOTTOMRIGHT", -1, 8)
    sideList = CreateFrame("Frame", nil, sideScroll)
    sideList:SetSize(SIDEBAR_W, 1)
    sideScroll:SetScrollChild(sideList)
    sideScroll:EnableMouseWheel(true)
    sideScroll:SetScript("OnMouseWheel", function(self, delta)
        local y = self:GetVerticalScroll() - delta * ROW_H * 2
        self:SetVerticalScroll(math.max(0, math.min(y, self:GetVerticalScrollRange())))
    end)

    -- panels in a group get a heading row and sit indented under it.
    -- clicking the heading opens the groups first page, clicking it again folds it
    local lastGroup
    for i, info in ipairs(ns.panelList) do
        if info.group and info.group ~= lastGroup then
            local group = info.group
            local head = CreateFrame("Button", nil, sideList)
            head:SetSize(SIDEBAR_W - 20, 32)
            head.label = NewLabel(head, 10, UI.textDim)
            head.label:SetPoint("LEFT", 12, 0)
            head:SetScript("OnEnter", function() head.label:SetTextColor(unpack(UI.text)) end)
            head:SetScript("OnLeave", function() head.label:SetTextColor(unpack(UI.textDim)) end)
            head:SetScript("OnClick", function()
                if openGroup == group then
                    openGroup = nil
                    LayoutSidebar()
                    return
                end
                for _, t in ipairs(tabs) do
                    if t.info.group == group then
                        ShowTab(t)
                        return
                    end
                end
            end)
            sideRows[#sideRows + 1] = { frame = head, head = true, group = group }
        end
        lastGroup = info.group
        local btn = CreateFrame("Button", nil, sideList)
        btn:SetSize(SIDEBAR_W - 20, 32)
        sideRows[#sideRows + 1] = { frame = btn, group = info.group }
        btn.bg = ns.Shape(btn, "round", "BACKGROUND", 1, 0.55, 0, 0)
        btn.bg:SetAllPoints()
        btn.label = NewLabel(btn, TEXT_SIZE, UI.text)
        btn.label:SetPoint("LEFT", info.group and 22 or 12, 0)
        -- btn.label:SetText(info.group and ("> " .. info.name) or info.name)
        btn.label:SetText(info.name)
        btn:SetScript("OnEnter", function()
            if activeTab and activeTab.button == btn then return end
            btn.bg:SetVertexColor(1, 1, 1, 0.05)
        end)
        btn:SetScript("OnLeave", function()
            if activeTab and activeTab.button == btn then return end
            btn.bg:SetVertexColor(1, 0.55, 0, 0)
        end)

        local panel = CreateFrame("Frame", nil, f)
        panel:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 20, -16)
        panel:SetPoint("BOTTOMRIGHT", -10, 12)
        panel:Hide()
        -- page title over the scroll area
        local pageTitle = NewLabel(panel, 20, { 0.96, 0.96, 0.97, 1 })
        pageTitle:SetPoint("TOPLEFT", 0, 0)
        pageTitle:SetText(info.name)
        local scroll = CreateFrame("ScrollFrame", nil, panel, "UIPanelScrollFrameTemplate")
        scroll:SetPoint("TOPLEFT", 0, -36)
        scroll:SetPoint("BOTTOMRIGHT", -28, 0)

        local tab = { info = info, button = btn, panel = panel, scroll = scroll }
        tabs[info.name] = tab
        tabs[i] = tab
        btn:SetScript("OnClick", function() ShowTab(tab) end)
    end
    LayoutSidebar()

    -- dropdown picks + search results sit over the page area
    overlay = CreateFrame("Frame", nil, f)
    overlay:SetPoint("TOPLEFT", sidebar, "TOPRIGHT", 10, -8)
    overlay:SetPoint("BOTTOMRIGHT", -10, 10)
    overlay:SetFrameLevel(f:GetFrameLevel() + 40)
    overlay:EnableMouse(true)
    overlay:EnableMouseWheel(true)
    overlay:Hide()
    overlay.entries, overlay.rows, overlay.top, overlay.sel = {}, {}, 0, 1
    ns.Glass(overlay, 0.97, "round")
    overlay.title = NewLabel(overlay, 17, { 0.96, 0.96, 0.97, 1 })
    overlay.title:SetPoint("TOPLEFT", 18, -16)
    overlay.title:SetPoint("RIGHT", -150, 0)
    overlay.title:SetJustifyH("LEFT")
    overlay.title:SetWordWrap(false)
    overlay.count = NewLabel(overlay, 11, UI.textDim)
    overlay.count:SetPoint("TOPRIGHT", -48, -20)
    local ovClose = ns.CloseButton(overlay, function() CloseOverlay() end, 24)
    ovClose:SetPoint("TOPRIGHT", -10, -10)
    overlay.empty = NewLabel(overlay, 13, UI.textDim)
    overlay.empty:SetPoint("TOP", 0, -80)
    overlay.empty:SetText("Nothing matches")
    for i = 1, OV_ROWS do
        local row = CreateFrame("Button", nil, overlay)
        row:SetHeight(OV_ROW_H - 4)
        row:SetPoint("TOPLEFT", 10, -48 - (i - 1) * OV_ROW_H)
        row:SetPoint("RIGHT", -10, 0)
        row.fill = ns.Shape(row, "round", "BACKGROUND", 1, 0.55, 0, 0)
        row.fill:SetAllPoints()
        row.sub = NewLabel(row, 11, UI.textDim)
        row.sub:SetPoint("RIGHT", -12, 0)
        row.text = NewLabel(row, TEXT_SIZE, UI.text)
        row.text:SetPoint("LEFT", 12, 0)
        row.text:SetPoint("RIGHT", row.sub, "LEFT", -12, 0)
        row.text:SetJustifyH("LEFT")
        row.text:SetWordWrap(false)
        row:SetScript("OnEnter", function()
            if row.entry and not row.entry.title then
                overlay.sel = overlay.top + i
                OverlayPaint()
            end
        end)
        row:SetScript("OnClick", function() OverlayPick(row.entry) end)
        overlay.rows[i] = row
    end
    overlay:SetScript("OnMouseWheel", function(_, d)
        overlay.top = math.max(0, math.min(overlay.top - d * 3, #overlay.entries - OV_ROWS))
        overlay.sel = math.max(overlay.top + 1, math.min(overlay.sel, overlay.top + OV_ROWS))
        OverlayPaint()
    end)

    -- amber glow on whatever search jumped to, fades out
    flash = CreateFrame("Frame", nil, f)
    local glow = ns.Shape(flash, "round", "BACKGROUND", 1, 0.55, 0, 0.22)
    glow:SetAllPoints()
    local glowLine = ns.Shape(flash, "roundline", "BORDER", 1, 0.67, 0.31, 0.9)
    glowLine:SetAllPoints()
    flash:Hide()
    flash.anim = flash:CreateAnimationGroup()
    local fade = flash.anim:CreateAnimation("Alpha")
    fade:SetFromAlpha(1)
    fade:SetToAlpha(0)
    fade:SetStartDelay(0.8)
    fade:SetDuration(0.8)
    flash.anim:SetScript("OnFinished", function() flash:Hide() end)

    f:SetScript("OnShow", function()
        if activeTab then activeTab.builder:Refresh() end
    end)
    f:SetScript("OnHide", function()
        overlay:Hide()
        search:SetText("")
        search:ClearFocus()
    end)
    return f
end

function ns.OpenConfig(tabName)
    local fresh = not window
    local f = CreateWindow()
    -- controller mode: hang its probe on the window before the first show so the pad takes it
    if fresh and ns.js and ns.js.AttachLateProbes then ns.js.AttachLateProbes() end
    f:Show()
    f:Raise()
    local tab = tabName and tabs[tabName] or activeTab or tabs[1]
    if tab then ShowTab(tab) end
    if ns.js and ns.js.PokeUI then ns.js.PokeUI() end
end

function ns.ToggleConfig()
    if window and window:IsShown() then
        window:Hide()
    else
        ns.OpenConfig()
    end
end

function ns.RefreshPanel(name)
    local tab = tabs[name]
    if tab and tab.builder and window:IsShown() and activeTab == tab then
        tab.builder:Refresh()
    end
end

-------------------------------------------------------------------------------
-- General panel
-------------------------------------------------------------------------------
StaticPopupDialogs["JARFOREVER_RESET"] = {
    text = "Reset every Itsu:UI setting and reload?",
    button1 = YES,
    button2 = NO,
    OnAccept = function()
        JarForeverDB = nil
        JarForeverCharDB = nil
        ReloadUI()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

ns.RegisterPanel(10, "General", function(b)
    local g = ns.db.general

    b:Header("Look")
    b:Dropdown("Bar Texture  (unit frames, cast bars, combo points)",
        function() return g.texture end,
        function(_, root)
            ns.BuildMediaMenu(root, "statusbar",
                function() return g.texture end,
                function(name) g.texture = name; ns.ApplyShared() end)
        end)
    b:Dropdown("Font  (the whole game + everything in Itsu:UI)",
        function() return g.globalFont end,
        function(_, root)
            local function IsFont(name) return g.globalFont == name end
            local function SetFont(name)
                g.globalFont = name
                ns.ApplyShared()
            end
            root:CreateRadio(ns.FONT_DEFAULT,
                function() return IsFont(ns.FONT_DEFAULT) end,
                function() SetFont(ns.FONT_DEFAULT) end)
            ns.BuildMediaMenu(root, "font", function() return g.globalFont end, SetFont)
        end)
    b:Text("Damage numbers + names over heads change after a relog. Bags + bar numbers need a /reload.")
    b:Slider("Background Opacity  (unit frames, combo points)", 0, 1, 0.05,
        function() return g.bgAlpha end,
        function(v) g.bgAlpha = v; ns.ApplyShared() end,
        function(v) return string.format("%.0f%%", v * 100) end)
    b:Check("Unlock Frames  (drag the orange tab over each frame)",
        function() return g.unlocked end,
        function(v) g.unlocked = v; ns.ApplyShared() end)

    b:Header("Action Bars")
    b:Toggle("Bars are for", { { "Keyboard", "bars" }, { "Controller", "controller" } },
        ns.BarMode, ns.AskBarMode)
    b:Text("Switching reloads. Keyboard is the G13 bars, controller is the gamepad layout. Each one keeps its own action slot layout per character, put back when you switch.")

    b:Header("Modules  (changes need a /reload)")
    -- a-z so a module is easy to spot, the toc order means nothing here
    local mods = {}
    for _, m in ipairs(ns.moduleList) do mods[#mods + 1] = m end
    table.sort(mods, function(x, y) return x.label < y.label end)
    for _, m in ipairs(mods) do
        -- the two action bar modes are the switch above
        if m.key ~= "bars" and m.key ~= "controller" then
            -- say why a module has no tab instead of just leaving it out
            local label = m.label
            if ns.IsModuleBlocked(m.key) then
                label = label .. "  (not running, " .. ns.OLD_ADDONS[m.key] .. " is still on)"
            end
            b:Check(label,
                function() return ns.db.modules[m.key] ~= false end,
                function(v) ns.db.modules[m.key] = v end)
        end
    end

    local old = ns.GetOldAddonsOn()
    if #old > 0 then
        b:Header("Old Addons")
        b:Text("Still turned on: " .. table.concat(old, ", "), UI.accent)
        b:Text("A module wont run while its old addon is on.")
        b:Buttons({ { "Turn Off + Reload", ns.DisableOldAddons, 180 } })
    end

    b:Header("Window")
    b:Slider("Config Window Scale", 0.5, 1.5, 0.05,
        function() return g.configScale end,
        function(v) g.configScale = v; window:SetScale(v) end,
        function(v) return string.format("%.2f", v) end)
    b:Buttons({
        { "Reload UI", function() ReloadUI() end },
        { "Reset Everything", function() StaticPopup_Show("JARFOREVER_RESET") end, 160 },
    })
end)

-------------------------------------------------------------------------------
-- Tools panel, grid + memory list
-------------------------------------------------------------------------------
local function FormatMemory(kb)
    if kb >= 1024 then return string.format("%.1f MB", kb / 1024) end
    return string.format("%.0f KB", kb)
end

ns.RegisterPanel(90.1, "Grid + Memory", function(b)
    if ns.grid then
        b:Header("Screen Grid")
        b:Check("Show Grid  (/grid)",
            function() return ns.grid.IsShown() end,
            function() ns.grid.Toggle() end)
        b:Slider("Grid Spacing", 10, 200, 10,
            function() return ns.db.grid.spacing or 50 end,
            function(v) ns.grid.SetSpacing(v) end,
            function(v) return v .. "px" end)
    end

    b:Header("Addon Memory")
    local sortBy = "memory"
    local listParent
    local rows = {}
    local ROW_H = 18

    local function RefreshMemory(rescan)
        if rescan then UpdateAddOnMemoryUsage() end
        local data = {}
        for i = 1, C_AddOns.GetNumAddOns() do
            if C_AddOns.IsAddOnLoaded(i) then
                data[#data + 1] = { name = C_AddOns.GetAddOnInfo(i), memory = GetAddOnMemoryUsage(i) }
            end
        end
        if sortBy == "memory" then
            table.sort(data, function(x, y) return x.memory > y.memory end)
        else
            table.sort(data, function(x, y) return x.name < y.name end)
        end

        local top = data[1] and math.max(data[1].memory, 1) or 1
        if sortBy == "name" then
            for _, d in ipairs(data) do top = math.max(top, d.memory) end
        end
        local total = 0
        for i, d in ipairs(data) do
            local row = rows[i]
            if not row then
                row = CreateFrame("Frame", nil, listParent)
                row:SetHeight(ROW_H)
                row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
                row:SetPoint("RIGHT", 0, 0)
                row.name = NewLabel(row, 10, UI.text)
                row.name:SetPoint("LEFT", 4, 0)
                row.mem = NewLabel(row, 10, UI.accent)
                row.mem:SetPoint("RIGHT", -4, 0)
                row.bar = row:CreateTexture(nil, "ARTWORK")
                row.bar:SetHeight(3)
                row.bar:SetPoint("BOTTOMLEFT", 4, 1)
                row.bar:SetColorTexture(unpack(UI.sliderFill))
                rows[i] = row
            end
            row.name:SetText(d.name)
            row.mem:SetText(FormatMemory(d.memory))
            row.bar:SetWidth(math.max(1, d.memory / top * 400))
            row:Show()
            total = total + d.memory
        end
        for i = #data + 1, #rows do rows[i]:Hide() end
        listParent:SetHeight(#data * ROW_H)
        listParent.total:SetText("Total: " .. FormatMemory(total))
        b.content:SetHeight(math.abs(b.y) + #data * ROW_H + 20)
    end

    local bar = b:Buttons({
        { "Refresh", function() RefreshMemory(true) end, 100 },
        { "Sort: Memory", function(self)
            sortBy = sortBy == "memory" and "name" or "memory"
            self.label:SetText(sortBy == "memory" and "Sort: Memory" or "Sort: Name")
            RefreshMemory()
        end, 120 },
    })
    local total = NewLabel(bar, 11, UI.text)
    total:SetPoint("RIGHT", 0, 0)

    listParent = b:Custom(1)
    listParent.total = total
    b:OnRefresh(function() RefreshMemory(true) end)
    RefreshMemory(true)
end, "Tools")

-------------------------------------------------------------------------------
-- Minimap button
-------------------------------------------------------------------------------
local function PositionIcon(icon, angle)
    -- square minimap module puts it on the map edge instead
    if ns.SquareMinimapIcon then return ns.SquareMinimapIcon(icon, angle) end
    local radius = Minimap:GetWidth() / 2 + 5
    icon:ClearAllPoints()
    icon:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

-- right click: bar mode + straight into prog auras
local function QuickMenu(_, root)
    root:CreateTitle("Itsu:UI")
    local function IsMode(m) return ns.BarMode() == m end
    local function SetMode(m) ns.AskBarMode(m) end
    root:CreateRadio("Keyboard bars", IsMode, SetMode, "bars")
    root:CreateRadio("Controller mode", IsMode, SetMode, "controller")
    root:CreateDivider()
    if ns.OpenProgAuras then
        root:CreateButton("Prog Auras", function()
            if JarForeverConfig then JarForeverConfig:Hide() end
            ns.OpenProgAuras()
        end)
    else
        local off = root:CreateButton("Prog Auras (turned off)")
        off:SetEnabled(false)
    end
    -- retail only, forever has no caFiles so nothing shows there
    if ns.OpenClassAction then
        root:CreateButton("ClassAction", ns.OpenClassAction)
    elseif ns.caFiles then
        local off = root:CreateButton("ClassAction (turned off)")
        off:SetEnabled(false)
    end
    root:CreateButton("Options", function() ns.ToggleConfig() end)
end

function ns.CreateMinimapButton()
    local icon = CreateFrame("Button", "JarForeverMinimapButton", Minimap)
    ns.minimapButton = icon
    icon:SetSize(32, 32)
    icon:SetFrameStrata("MEDIUM")
    icon:SetFrameLevel(8)
    icon:RegisterForDrag("LeftButton")
    -- icon:RegisterForClicks("LeftButtonUp")
    icon:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    PositionIcon(icon, ns.db.general.minimapAngle)

    icon.bg = icon:CreateTexture(nil, "BACKGROUND")
    icon.bg:SetSize(20, 20)
    icon.bg:SetPoint("CENTER")
    icon.bg:SetTexture("Interface\\Minimap\\UI-Minimap-Background")

    icon.texture = icon:CreateTexture(nil, "ARTWORK")
    icon.texture:SetSize(22, 22)
    icon.texture:SetPoint("CENTER")
    icon.texture:SetTexture(CONFIG_ICON)
    -- round it off so the corners dont poke past the ring
    icon.texture:SetMask("Interface\\CharacterFrame\\TempPortraitAlphaMask")

    icon.border = icon:CreateTexture(nil, "OVERLAY")
    icon.border:SetSize(52, 52)
    -- ring art sits in the top left of its texture, not the middle. same anchor blizz uses, scaled to 52
    icon.border:SetPoint("TOPLEFT", icon, "CENTER", -15.5, 14.5)
    icon.border:SetTexture("Interface\\Minimap\\MiniMap-TrackingBorder")

    icon:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Itsu:UI")
        GameTooltip:AddLine("Click for options", 0.5, 0.5, 1)
        GameTooltip:AddLine("Right click for the quick menu", 0.5, 0.5, 1)
        GameTooltip:AddLine("Drag to move", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    icon:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- icon:SetScript("OnClick", ns.ToggleConfig)
    icon:SetScript("OnClick", function(self, button)
        if button == "RightButton" and MenuUtil and MenuUtil.CreateContextMenu then
            GameTooltip:Hide()
            MenuUtil.CreateContextMenu(self, QuickMenu)
        else
            ns.ToggleConfig()
        end
    end)

    icon:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function(s)
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            local angle = math.atan2(py / scale - my, px / scale - mx)
            PositionIcon(s, angle)
            ns.db.general.minimapAngle = angle
        end)
    end)
    icon:SetScript("OnDragStop", function(self) self:SetScript("OnUpdate", nil) end)
end
