-- Itsu:UI: prog auras window. groups + trackers listed on the left, whatever is picked
-- gets its settings on the right. pages use the config window's builder so they match.
-- ProgAuras.lua calls this with its shared bits once the module is on

local _, ns = ...

function ns.ProgAurasWindow(pa)

local UI = ns.UI
local DB = pa.DB
DB.collapsed = DB.collapsed or {}

local WIN_W, WIN_H = 880, 680
local LIST_W, PAGE_W = 250, 564
local ROW_H = 30
local ICON_FILE = "Interface\\AddOns\\ItsuUI\\textures\\icon.tga"

-- right side shows one of: el, group, import, lookup, examples, none
local view = { kind = DB.sel and "el" or "none" }
local win, Redraw

local function Cur() return (pa.FindEl(DB.sel)) end
local function CurGroup() return (pa.FindGroup(DB.selGroup)) end

local function Members(gid)
    local out = {}
    for _, el in ipairs(DB.elements) do
        if el.positioning == "grouped" and el.groupId == gid then out[#out + 1] = el end
    end
    table.sort(out, function(a, b) return a.groupOrder < b.groupOrder end)
    return out
end

local function Renumber(gid)
    for i, el in ipairs(Members(gid)) do el.groupOrder = i end
end

local function Pick(kind, id)
    view.kind = kind
    if kind == "el" then DB.sel = id elseif kind == "group" then DB.selGroup = id end
    Redraw()
end

-------------------------------------------------------------------------------
-- edits
-------------------------------------------------------------------------------
local function Edited(styleOnly)
    pa.Changed(Cur(), styleOnly)
    Redraw()
end

-- looks only, nothing else on screen moves
local function Quiet()
    pa.Changed(Cur(), true)
end

local function SetGroup(el, gid)
    if gid then
        el.positioning, el.groupId = "grouped", gid
        el.groupOrder = #Members(gid) + 1
    else
        local old = el.groupId
        el.positioning, el.groupId = "independent", nil
        if old then Renumber(old) end
    end
    pa.Changed(el, true)
end

local function MoveInGroup(el, d)
    Renumber(el.groupId)
    local list = Members(el.groupId)
    local i = el.groupOrder
    local other = list[i + d]
    if not other then return end
    other.groupOrder, el.groupOrder = i, i + d
    pa.LayoutGroups()
    Redraw()
end

local function NewElement(kind)
    local el = CopyTable(pa.DEFAULT_ELEMENT)
    el.id = DB.nextId
    DB.nextId = DB.nextId + 1
    el.elementType = kind
    el.name = kind == "icon" and "New icon" or "New bar"
    DB.elements[#DB.elements + 1] = el
    pa.Changed(el)
    Pick("el", el.id)
end

local function NewGroup()
    local g = CopyTable(pa.DEFAULT_GROUP)
    g.id = DB.nextGroupId
    DB.nextGroupId = DB.nextGroupId + 1
    g.name = "Group " .. g.id
    DB.groups[#DB.groups + 1] = g
    pa.LayoutGroups()
    Pick("group", g.id)
end

local function Duplicate(el)
    local copy = CopyTable(el)
    copy.id = DB.nextId
    DB.nextId = DB.nextId + 1
    copy.name = el.name .. " copy"
    copy.position.x, copy.position.y = copy.position.x + 20, copy.position.y - 20
    if copy.positioning == "grouped" then copy.groupOrder = #Members(copy.groupId) + 1 end
    DB.elements[#DB.elements + 1] = copy
    pa.Changed(copy)
    Pick("el", copy.id)
end

local function RemoveElement(el)
    local _, i = pa.FindEl(el.id)
    if not i then return end
    table.remove(DB.elements, i)
    pa.Drop(el)
    if el.groupId then Renumber(el.groupId) end
    local nextEl = DB.elements[math.min(i, #DB.elements)]
    DB.sel = nextEl and nextEl.id
    if not nextEl then view.kind = "none" end
    pa.Changed(nil)
    Redraw()
end

local function RemoveGroup(g)
    local _, i = pa.FindGroup(g.id)
    if not i then return end
    for _, el in ipairs(Members(g.id)) do el.positioning, el.groupId = "independent", nil end
    table.remove(DB.groups, i)
    local box = pa.groupFrames[g.id]
    if box then
        box.used = false
        box:Hide()
    end
    DB.collapsed[g.id] = nil
    pa.SetupAll()
    view.kind = DB.sel and "el" or "none"
    Redraw()
end

StaticPopupDialogs["ITSUUI_PROGAURA_DELETE"] = {
    text = "Delete %s?",
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, data)
        if data.group then RemoveGroup(data.group) else RemoveElement(data.el) end
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

-------------------------------------------------------------------------------
-- small widgets the builder doesnt have
-------------------------------------------------------------------------------
-- typed id, or a spell name thats in your book
local function ResolveSpell(text)
    text = (text or ""):trim()
    if text == "" then return 0 end
    local n = tonumber(text)
    if n then return math.floor(n) end
    local info = C_Spell.GetSpellInfo(text)
    return info and info.spellID or nil
end

local function SmallText(parent, size, color)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(ns.GetFont(), size or 12, "")
    fs:SetTextColor(unpack(color or UI.text))
    fs:SetJustifyH("LEFT")
    fs:SetWordWrap(false)
    return fs
end

-- spell id box + icon + name. commits on enter or leaving the box
local function SpellBox(b, row, x, get, set, label)
    local box = b:NewEditBox(row, 90, 26)
    box:SetPoint("LEFT", x, 0)
    local icon = row:CreateTexture(nil, "ARTWORK")
    icon:SetSize(22, 22)
    icon:SetPoint("LEFT", box, "RIGHT", 8, 0)
    icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    local name = SmallText(row, 12)
    name:SetPoint("LEFT", icon, "RIGHT", 6, 0)
    name:SetWidth(170)
    local function Show()
        local id = get() or 0
        box:SetText(id > 0 and tostring(id) or "")
        icon:SetTexture(pa.SpellIcon(id) or 134400)
        icon:SetShown(id > 0)
        name:SetTextColor(unpack(UI.text))
        name:SetText(id > 0 and (pa.SpellName(id) or "unknown id") or "")
    end
    box:HookScript("OnEditFocusLost", function()
        local id = ResolveSpell(box:GetText())
        if not id then
            name:SetTextColor(1, 0.4, 0.4)
            name:SetText("not in your spellbook, use the id")
            return
        end
        if id ~= (get() or 0) then set(id) end
        Show()
    end)
    b:OnRefresh(Show)
    Show()
    b:Item(box, label or "Spell", function() box:SetFocus() end)
    return box
end

local function NumBox(b, row, x, w, get, set, label)
    local box = b:NewEditBox(row, w, 26)
    box:SetPoint("LEFT", x, 0)
    box:SetJustifyH("CENTER")
    box:SetTextInsets(4, 4, 0, 0)
    local function Show() box:SetText(tostring(get() or 0)) end
    box:HookScript("OnEditFocusLost", function()
        local n = tonumber(box:GetText())
        if n and n ~= get() then set(n) end
        Show()
    end)
    b:OnRefresh(Show)
    Show()
    b:Item(box, label, function() box:SetFocus() end)
    return box
end

local function SpellRow(b, label, get, set)
    local row = b:Custom(34)
    local text = SmallText(row, 13)
    text:SetPoint("LEFT", 0, 0)
    text:SetText(label)
    SpellBox(b, row, 180, get, set, label)
    return row
end

local function RemoveButton(b, row, fn)
    local x = ns.CloseButton(row, fn, 24)
    x:SetPoint("RIGHT", 0, 0)
    b:Item(x, "Remove", function() x:Click() end)
end

-- rule rows read thru their index, so a kept page works for any tracker
local function RuleRow(b, kind, i)
    local function List()
        local el = Cur()
        if kind == "add" then return el.spellcast.addRules end
        if kind == "clear" then return el.spellcast.clearRules end
        if kind == "extra" then return el.cooldown.extraSpellIds end
        return el.cooldown.reductions
    end
    local function Rule() return List()[i] end
    local row = b:Custom(34)
    if kind == "extra" then
        SpellBox(b, row, 0, function() return List()[i] end, function(v) List()[i] = v; Edited() end)
    else
        SpellBox(b, row, 0, function() return Rule().spellId end, function(v) Rule().spellId = v; Edited() end)
        local sign = SmallText(row, 13, UI.textDim)
        sign:SetPoint("LEFT", 300, 0)
        sign:SetText(kind == "add" and "+" or kind == "clear" and "-" or "-sec")
        local key = kind == "cut" and "amount" or "stacks"
        NumBox(b, row, kind == "cut" and 334 or 316, 50,
            function() return Rule()[key] or 0 end,
            function(v) Rule()[key] = math.max(0, v); Edited() end,
            kind == "cut" and "Seconds off" or "Stacks")
    end
    if kind == "clear" then
        local tog
        local function Sync()
            local on = Rule().refresh
            tog.label:SetText(on and "refreshes" or "no refresh")
            tog.label:SetTextColor(unpack(on and { 1, 0.70, 0.36 } or UI.textDim))
        end
        tog = ns.Button(row, "", 92, 24, function()
            Rule().refresh = not Rule().refresh or nil
            Sync()
        end, 11)
        tog:SetPoint("LEFT", 374, 0)
        b:OnRefresh(Sync)
        Sync()
        b:Item(tog, "Refreshes duration", function() tog:Click() end)
    end
    RemoveButton(b, row, function()
        table.remove(List(), i)
        Edited()
    end)
end

local function ColorRow(b, label, get, alpha)
    local row = b:Custom(34)
    local text = SmallText(row, 13)
    text:SetPoint("LEFT", 0, 0)
    text:SetText(label)
    local sw = CreateFrame("Button", nil, row)
    sw:SetSize(44, 22)
    sw:SetPoint("LEFT", 180, 0)
    local fill = ns.Shape(sw, "round", "ARTWORK")
    fill:SetAllPoints()
    local line = ns.Shape(sw, "roundline", "BORDER", 1, 1, 1, 0.25)
    line:SetAllPoints()
    local function Sync()
        local c = get()
        fill:SetVertexColor(c.r, c.g, c.b, 1)
    end
    sw:SetScript("OnClick", function()
        local c = get()
        local old = { r = c.r, g = c.g, b = c.b, a = c.a }
        local function Take()
            c.r, c.g, c.b = ColorPickerFrame:GetColorRGB()
            if alpha then c.a = ColorPickerFrame:GetColorAlpha() end
            Sync()
            Quiet()
        end
        ColorPickerFrame:SetupColorPickerAndShow({
            r = c.r, g = c.g, b = c.b, opacity = c.a or 1, hasOpacity = alpha,
            swatchFunc = Take, opacityFunc = Take,
            cancelFunc = function()
                c.r, c.g, c.b, c.a = old.r, old.g, old.b, old.a
                Sync()
                Quiet()
            end,
        })
    end)
    b:OnRefresh(Sync)
    Sync()
    b:Item(row, label, function() sw:Click() end)
end

local function SpotMenu(get, set)
    return function(_, root)
        for _, s in ipairs(pa.SPOTS) do
            root:CreateRadio(s[2], function() return get() == s[1] end, function() set(s[1]) end)
        end
    end
end

local function SpotName(key)
    for _, s in ipairs(pa.SPOTS) do
        if s[1] == key then return s[2] end
    end
    return key
end

local function TriggerName(key)
    for _, t in ipairs(pa.TRIGGERS) do
        if t[2] == key then return t[1] end
    end
    return key
end

-- getter/setter pair on the current tracker, path like "spellcast.maxStacks"
local function Opt(path, styleOnly)
    local a, k = path:match("^(%w+)%.(%w+)$")
    local function T()
        local el = Cur()
        return a and el[a] or el, a and k or path
    end
    return function()
            local t, key = T()
            return t[key]
        end,
        function(v)
            local t, key = T()
            t[key] = v
            if styleOnly then Quiet() else Edited() end
        end
end

-- x/y sliders + 1px nudges for a saved position. after = what to redo
local function Mover(b, getPos, after)
    local function Set(axis, v)
        local p = getPos()
        -- old saves can have another anchor, the sliders work off center
        if p.point ~= "CENTER" then p.point, p.x, p.y = "CENTER", 0, 0 end
        p[axis] = v
        after()
    end
    b:Slider("X", -1200, 1200, 1, function() return getPos().x end, function(v) Set("x", v) end)
    b:Slider("Y", -800, 800, 1, function() return getPos().y end, function(v) Set("y", v) end)
    local function Nudge(dx, dy)
        return function()
            local p = getPos()
            Set("x", p.x + dx)
            Set("y", p.y + dy)
            b:Refresh()
        end
    end
    b:Buttons({
        { "<", Nudge(-1, 0), 60 }, { ">", Nudge(1, 0), 60 },
        { "Up", Nudge(0, 1), 60 }, { "Down", Nudge(0, -1), 60 },
    })
    b:Check("Unlock frames to drag them", function() return ns.db.general.unlocked end, function(v)
        ns.db.general.unlocked = v
        ns.ApplyShared()
        Redraw()
    end)
end

-------------------------------------------------------------------------------
-- pages
-------------------------------------------------------------------------------
-- class, spec, talent. trackers and groups both. after = what to run on a change
local function ClassSpecTalentRows(b, LC, after)
    b:Dropdown("Class", function()
        for _, c in ipairs(pa.CLASSES) do
            if c[1] == LC().class then return c[2] end
        end
        return "Any class"
    end, function(_, root)
        root:CreateRadio("Any class", function() return LC().class == nil end, function()
            LC().class, LC().specIndex = nil, nil
            after()
        end)
        for _, c in ipairs(pa.CLASSES) do
            root:CreateRadio(c[2], function() return LC().class == c[1] end, function()
                if LC().class ~= c[1] then LC().specIndex = nil end
                LC().class = c[1]
                after()
            end)
        end
    end)
    local function SpecName(i)
        for _, c in ipairs(pa.CLASSES) do
            if c[1] == LC().class and GetSpecializationInfoForClassID then
                local _, name = GetSpecializationInfoForClassID(c[3], i)
                if name then return name end
            end
        end
        return "Spec " .. i
    end
    b:Dropdown("Spec", function()
        return LC().specIndex and SpecName(LC().specIndex) or "Any spec"
    end, function(_, root)
        root:CreateRadio("Any spec", function() return LC().specIndex == nil end, function()
            LC().specIndex = nil
            after()
        end)
        for i = 1, 4 do
            root:CreateRadio(SpecName(i), function() return LC().specIndex == i end, function()
                LC().specIndex = i
                after()
            end)
        end
    end)
    SpellRow(b, "Knows talent", function() return LC().talentSpellId or 0 end, function(v)
        LC().talentSpellId = v > 0 and v or nil
        after()
    end)
end

local function BuildElement(b)
    local el = Cur()
    local icon = el.elementType == "icon"
    local t = el.triggerType

    b:Header("Tracker")
    local nameRow = b:Input("Name", function() return Cur().name end)
    nameRow.box:HookScript("OnEditFocusLost", function(box)
        local name = box:GetText():trim()
        if name ~= "" and name ~= Cur().name then
            Cur().name = name
            Edited(true)
        end
    end)
    b:Check("Enabled", Opt("enabled"))
    b:Toggle("Shows as", { { "Icon", "icon" }, { "Bar", "progressbar" } }, Opt("elementType"))
    b:Toggle("Trigger", pa.TRIGGERS, function() return Cur().triggerType end, function(v)
        pa.ResetState(Cur())
        Cur().triggerType = v
        Edited()
    end)
    b:Buttons({
        { "Duplicate", function() Duplicate(Cur()) end, 140 },
        { "Delete", function()
            StaticPopup_Show("ITSUUI_PROGAURA_DELETE", Cur().name, nil, { el = Cur() })
        end, 140 },
    })

    if t == "spellcast" then
        b:Header("Spell casts")
        b:Slider("Max stacks", 1, 20, 1, Opt("spellcast.maxStacks"))
        b:Slider("Lasts", 0, 120, 1, Opt("spellcast.duration"),
            function(v) return v == 0 and "until spent" or v .. "s" end)
        b:Text("Builders, casting one adds stacks", UI.accent)
        for i = 1, #el.spellcast.addRules do RuleRow(b, "add", i) end
        b:Buttons({ { "+ Builder", function()
            table.insert(Cur().spellcast.addRules, { spellId = 0, stacks = 1 })
            Edited()
        end, 140 } })
        b:Text("Spenders, take stacks off (0 = all)", UI.accent)
        for i = 1, #el.spellcast.clearRules do RuleRow(b, "clear", i) end
        b:Buttons({ { "+ Spender", function()
            table.insert(Cur().spellcast.clearRules, { spellId = 0, stacks = 1 })
            Edited()
        end, 140 } })
        b:Note("Refreshes: a spend that leaves stacks restarts the timer. Off by default since most spenders dont.")
        b:Check("Clear when leaving combat", Opt("spellcast.leaveCombat"))

    elseif t == "aura" then
        b:Header("Buff / debuff")
        SpellRow(b, "Aura", function() return Cur().aura.spellId end, function(v)
            Cur().aura.spellId = v
            Edited()
        end)
        b:Toggle("On", { { "Player", "player" }, { "Target", "target" } }, Opt("aura.unit"))
        b:Note(pa.CanUseContainer()
            and "The game draws the live aura, it works in combat. Size and fonts apply out of combat."
            or "Aura container isnt available on this client, only your own unsecret auras show.")

    else
        b:Header("Cooldown")
        SpellRow(b, "Spell", function() return Cur().cooldown.spellId end, function(v)
            Cur().cooldown.spellId = v
            Edited()
        end)
        b:Check("Show while ready", Opt("cooldown.alwaysShow"))
        b:Text(function()
            local f = pa.frames[Cur().id]
            return f and f.apiSpell and "Using the game's cooldown for this spell." or "Using the manual timer below."
        end, UI.accent)
        b:Note("Spells you know use the game's own cooldown. The manual timer is for when the game wont say.")
        b:Slider("Manual cooldown", 0, 600, 1, Opt("cooldown.cooldown"), function(v) return v .. "s" end)
        b:Slider("Charges", 1, 10, 1, function() return math.max(1, Cur().cooldown.stacks) end, function(v)
            Cur().cooldown.stacks = v
            pa.ResetState(Cur())
            Edited()
        end)
        b:Check("Haste shortens it", Opt("cooldown.haste"))
        SpellRow(b, "Reset by", function() return Cur().cooldown.resetId end, function(v)
            Cur().cooldown.resetId = v
            Edited()
        end)
        b:Text("Also counts as a cast", UI.accent)
        for i = 1, #el.cooldown.extraSpellIds do RuleRow(b, "extra", i) end
        b:Buttons({ { "+ Spell", function()
            table.insert(Cur().cooldown.extraSpellIds, 0)
            Edited()
        end, 140 } })
        b:Text("Cuts the cooldown", UI.accent)
        for i = 1, #el.cooldown.reductions do RuleRow(b, "cut", i) end
        b:Buttons({ { "+ Reduction", function()
            table.insert(Cur().cooldown.reductions, { spellId = 0, amount = 1 })
            Edited()
        end, 140 } })
    end

    if icon then
        b:Header("Icon")
        if t ~= "cooldown" then
            SpellRow(b, "Icon from spell", function() return Cur().iconSpellId or 0 end, function(v)
                Cur().iconSpellId = v > 0 and v or nil
                Edited(true)
            end)
        end
        b:Slider("Size", 16, 128, 1, Opt("iconSize", true))
        b:Slider("Opacity", 0.1, 1, 0.05, Opt("iconAlpha", true), function(v) return math.floor(v * 100 + 0.5) .. "%" end)
        b:Check("Dim when inactive", Opt("desaturateInactive", true))
        b:Check(t == "cooldown" and "Show charges" or "Show stacks", Opt("showStacks", true))
        b:Slider("Stack text size", 8, 48, 1, Opt("stackFontSize", true))
        b:Dropdown("Stack text spot", function() return SpotName(Cur().stackPosition) end,
            SpotMenu(Opt("stackPosition", true)))
        b:Check("Show timer", Opt("showTimer", true))
        b:Slider("Timer text size", 8, 32, 1, Opt("timerFontSize", true))
        b:Dropdown("Timer text spot", function() return SpotName(Cur().timerPosition) end,
            SpotMenu(Opt("timerPosition", true)))
        if t ~= "cooldown" then
            b:Check(t == "spellcast" and "Glow at max stacks" or "Glow while up", Opt("showGlow", true))
            b:Toggle("Glow", { { "Static", "glow" }, { "Pulse", "pulse" }, { "Proc", "proc" }, { "Border", "border" } },
                Opt("glowStyle", true))
        end
    else
        b:Header("Bar")
        b:Slider("Width", 40, 600, 1, Opt("barWidth", true))
        b:Slider("Height", 6, 60, 1, Opt("barHeight", true))
        b:Dropdown("Texture", function() return Cur().barTexture or "Itsu:UI texture" end, function(_, root)
            root:CreateRadio("Itsu:UI texture", function() return Cur().barTexture == nil end, function()
                Cur().barTexture = nil
                Edited(true)
            end)
            ns.BuildMediaMenu(root, "statusbar", function() return Cur().barTexture end, function(v)
                Cur().barTexture = v
                Edited(true)
            end)
        end)
        ColorRow(b, "Bar color", function() return Cur().barColor end)
        ColorRow(b, "Background", function() return Cur().barBgColor end, true)
        b:Check("Show name + stacks", Opt("showBarText", true))
        b:Check("Show timer", Opt("showBarTimer", true))
        b:Check("Fill from the right", Opt("barInverse", true))
        b:Slider("Text size", 8, 24, 1, Opt("barFontSize", true))
    end

    b:Header("Position")
    b:Dropdown("Group", function()
        local g = Cur().positioning == "grouped" and pa.FindGroup(Cur().groupId)
        return g and g.name or "None, placed on its own"
    end, function(_, root)
        root:CreateRadio("None, placed on its own", function() return Cur().positioning ~= "grouped" end, function()
            SetGroup(Cur(), nil)
            Redraw()
        end)
        for _, g in ipairs(DB.groups) do
            root:CreateRadio(g.name, function()
                return Cur().positioning == "grouped" and Cur().groupId == g.id
            end, function()
                if Cur().groupId ~= g.id then SetGroup(Cur(), g.id) end
                Redraw()
            end)
        end
    end)
    if el.positioning == "grouped" then
        b:Note("Spot and order come from the group.")
        b:Buttons({ { "Open the group", function() Pick("group", Cur().groupId) end, 180 } })
    else
        Mover(b, function() return Cur().position end, Quiet)
    end

    b:Header("Load when")
    local function LC() return Cur().loadConditions end
    ClassSpecTalentRows(b, LC, Edited)
    if el.positioning == "grouped" then
        b:Note("The group can have its own class / spec / talent too, both have to pass.")
    end
    --[[ moved to ClassSpecTalentRows, groups use it too
    b:Dropdown("Class", function()
        for _, c in ipairs(pa.CLASSES) do
            if c[1] == LC().class then return c[2] end
        end
        return "Any class"
    end, function(_, root)
        root:CreateRadio("Any class", function() return LC().class == nil end, function()
            LC().class, LC().specIndex = nil, nil
            Edited()
        end)
        for _, c in ipairs(pa.CLASSES) do
            root:CreateRadio(c[2], function() return LC().class == c[1] end, function()
                if LC().class ~= c[1] then LC().specIndex = nil end
                LC().class = c[1]
                Edited()
            end)
        end
    end)
    local function SpecName(i)
        for _, c in ipairs(pa.CLASSES) do
            if c[1] == LC().class and GetSpecializationInfoForClassID then
                local _, name = GetSpecializationInfoForClassID(c[3], i)
                if name then return name end
            end
        end
        return "Spec " .. i
    end
    b:Dropdown("Spec", function()
        return LC().specIndex and SpecName(LC().specIndex) or "Any spec"
    end, function(_, root)
        root:CreateRadio("Any spec", function() return LC().specIndex == nil end, function()
            LC().specIndex = nil
            Edited()
        end)
        for i = 1, 4 do
            root:CreateRadio(SpecName(i), function() return LC().specIndex == i end, function()
                LC().specIndex = i
                Edited()
            end)
        end
    end)
    SpellRow(b, "Knows talent", function() return LC().talentSpellId or 0 end, function(v)
        LC().talentSpellId = v > 0 and v or nil
        Edited()
    end)
    ]]
    b:Toggle("Combat", { { "Any", "any" }, { "In", true }, { "Out", false } },
        function()
            local v = LC().inCombat
            if v == nil then return "any" end
            return v
        end,
        function(v)
            if v == "any" then LC().inCombat = nil else LC().inCombat = v end
            Edited()
        end)
    b:Toggle("Group", { { "Any", "any" }, { "Solo", "solo" }, { "Party", "group" }, { "Raid", "raid" } },
        function() return LC().inGroup or "any" end,
        function(v)
            LC().inGroup = v ~= "any" and v or nil
            Edited()
        end)
    b:Dropdown("Where", function()
        for _, it in ipairs(pa.INSTANCES) do
            if it[1] == LC().instanceType then return it[2] end
        end
        return "Anywhere"
    end, function(_, root)
        root:CreateRadio("Anywhere", function() return LC().instanceType == nil end, function()
            LC().instanceType = nil
            Edited()
        end)
        for _, it in ipairs(pa.INSTANCES) do
            root:CreateRadio(it[2], function() return LC().instanceType == it[1] end, function()
                LC().instanceType = it[1]
                Edited()
            end)
        end
    end)
    local who = b:Input("Only on character", function() return LC().playerName end)
    who.box:HookScript("OnEditFocusLost", function(box)
        local name = box:GetText():trim()
        LC().playerName = name ~= "" and name or nil
        Edited()
    end)

    b:Header("Export")
    local share = b:Custom(34)
    local box = b:NewEditBox(share, b:W(), 26)
    box:SetPoint("LEFT", 0, 0)
    box:SetMaxLetters(0)
    box:SetScript("OnEditFocusGained", function(s) s:HighlightText() end)
    b:OnRefresh(function() box:SetText("") end)
    b:Buttons({ { "Export", function()
        box:SetText(pa.Export(Cur()))
        box:SetFocus()
        box:HighlightText()
    end, 140 } })
    b:Note("Ctrl+C the text, paste it into Import on another character.")
end

local function BuildGroup(b)
    local function G() return CurGroup() end
    local function Done()
        pa.LayoutGroups()
    end

    b:Header("Group")
    b:Check("Enabled", function() return G().enabled end, function(v)
        G().enabled = v
        pa.SetupAll()
        Redraw()
    end)
    local nameRow = b:Input("Name", function() return G().name end)
    nameRow.box:HookScript("OnEditFocusLost", function(box)
        local name = box:GetText():trim()
        if name ~= "" and name ~= G().name then
            G().name = name
            Done()
            Redraw()
        end
    end)
    b:Toggle("Grows", { { "Across", "horizontal" }, { "Down", "vertical" } },
        function() return G().layout end,
        function(v) G().layout = v; Done() end)
    b:Slider("Spacing", 0, 40, 1, function() return G().spacing end, function(v) G().spacing = v; Done() end)
    b:Buttons({ { "Delete group", function()
        StaticPopup_Show("ITSUUI_PROGAURA_DELETE", G().name, nil, { group = G() })
    end, 160 } })

    b:Header("Position")
    Mover(b, function() return G().position end, Done)

    b:Header("Load when  (optional)")
    ClassSpecTalentRows(b, function() return G().loadConditions end, function()
        pa.SetupAll()
        Redraw()
    end)
    b:Note("Every tracker in the group only loads when these match, on top of its own Load when. Leave them on Any to skip.")

    b:Header("Order")
    b:Note(G().layout == "vertical" and "Top of the list sits at the top." or "Top of the list sits on the left.")
    local count = #Members(G().id)
    for i = 1, count do
        local row = b:Custom(36)
        local function El() return Members(G().id)[i] end
        local num = SmallText(row, 12, UI.textDim)
        num:SetPoint("LEFT", 0, 0)
        num:SetText(i .. ".")
        local tex = row:CreateTexture(nil, "ARTWORK")
        tex:SetSize(24, 24)
        tex:SetPoint("LEFT", 24, 0)
        tex:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        local name = SmallText(row, 13)
        name:SetPoint("LEFT", tex, "RIGHT", 8, 0)
        name:SetWidth(240)
        local up = ns.Button(row, "Up", 60, 26, function() MoveInGroup(El(), -1) end, 12)
        up:SetPoint("LEFT", 318, 0)
        local down = ns.Button(row, "Down", 60, 26, function() MoveInGroup(El(), 1) end, 12)
        down:SetPoint("LEFT", up, "RIGHT", 6, 0)
        b:Item(up, "Up", function() up:Click() end)
        b:Item(down, "Down", function() down:Click() end)
        RemoveButton(b, row, function()
            SetGroup(El(), nil)
            Redraw()
        end)
        local function Sync()
            local el = El()
            tex:SetTexture(pa.IconFor(el))
            name:SetText(el.name)
            up:SetAlpha(i > 1 and 1 or 0.3)
            down:SetAlpha(i < count and 1 or 0.3)
        end
        b:OnRefresh(Sync)
        Sync()
    end
    b:Dropdown("Add a tracker", function() return "Pick one not in a group" end, function(_, root)
        local n = 0
        for _, el in ipairs(DB.elements) do
            if el.positioning ~= "grouped" then n = n + 1 end
        end
        ns.MenuColumns(root, n)
        local any
        for _, el in ipairs(DB.elements) do
            if el.positioning ~= "grouped" then
                any = true
                root:CreateButton(el.name, function()
                    SetGroup(el, G().id)
                    Redraw()
                end)
            end
        end
        if not any then root:CreateTitle("Every tracker is in a group") end
    end)
end

local function BuildImport(b)
    b:Header("Import")
    b:Note("Paste a Prog Aura string, an Export everything string, or an export from the old JarsEasyTracker.")
    local row = b:Custom(34)
    local box = b:NewEditBox(row, b:W(), 26)
    box:SetPoint("LEFT", 0, 0)
    box:SetMaxLetters(0)
    local result = b:Text("")
    b:Buttons({ { "Import", function()
        local text = box:GetText()
        if text:trim():match("^PAALL1:") then
            local first, ng, ne = pa.ImportAll(text)
            if not first and not ng then
                result.label:SetText("That export didnt read right, it might be cut off.")
                return
            end
            box:SetText("")
            result.label:SetText(string.format("Added %d groups and %d trackers.", ng, ne))
            if first then Pick("el", first.id) else Redraw() end
            return
        end
        local el = pa.Import(text)
        if not el then
            result.label:SetText("That didnt read as a Prog Aura or JET string.")
            return
        end
        DB.elements[#DB.elements + 1] = el
        box:SetText("")
        result.label:SetText("")
        pa.Changed(el)
        Pick("el", el.id)
    end, 140 } })

    b:Header("Export everything")
    b:Note("Every group and tracker on this character in one string. Importing it adds to what's there, nothing gets replaced.")
    local allRow = b:Custom(34)
    local all = b:NewEditBox(allRow, b:W(), 26)
    all:SetPoint("LEFT", 0, 0)
    all:SetMaxLetters(0)
    all:SetScript("OnEditFocusGained", function(s) s:HighlightText() end)
    b:OnRefresh(function() all:SetText("") end)
    b:Buttons({ { "Export all", function()
        all:SetText(pa.ExportAll())
        all:SetFocus()
        all:HighlightText()
    end, 140 } })
    b:Note("Ctrl+C the text, paste it into Import on another character.")
end

-- ready made trackers, checked against live 12.1.7. spells = {id, stacks}, 0 stacks on a spend clears it all
local EXAMPLES = {
    { class = "WARRIOR", spec = 2, name = "Whirlwind cleave", max = 4, dur = 20,
      add = { { 190411, 4 } },
      spend = { { 23881, 1 }, { 335096, 1 }, { 85288, 1 }, { 335097, 1 }, { 184367, 1 }, { 5308, 1 }, { 280735, 1 }, { 315720, 1 } },
      note = "Improved Whirlwind. Running Crashing Thunder? add Thunder Clap (6343) +4." },
    { class = "MONK", spec = 2, name = "Teachings of the Monastery", max = 4, dur = 20, icon = 100784, glow = true,
      add = { { 100780, 2 }, { 325197, 4 } }, spend = { { 100784, 0 } },
      note = "Tiger Palm +2 is with Way of the Crane, set it to 1 without. Chi-Ji +4 is Celestial Harmony." },
    { class = "MONK", spec = 2, name = "Thunder Focus Tea", max = 1, dur = 30,
      add = { { 116680, 1 } }, spend = { { 124682, 1 }, { 115151, 1 }, { 107428, 1 } },
      note = "With Focused Thunder set Tea to +2 and max to 2." },
    { class = "MONK", spec = 3, name = "Teachings of the Monastery", max = 4, dur = 20, icon = 100784, glow = true,
      add = { { 100780, 1 } }, spend = { { 100784, 0 } },
      note = "Cap is 4 on the live tooltip, one guide says 8. Bump max if it glows early." },
    { class = "MONK", spec = 1, name = "Blackout Combo", max = 1, dur = 15,
      add = { { 205523, 1 } }, spend = { { 100780, 1 }, { 121253, 1 } } },
    { class = "WARLOCK", spec = 3, name = "Backdraft", max = 2, dur = 10,
      add = { { 17962, 1 } }, spend = { { 29722, 1 }, { 116858, 1 }, { 6353, 1 }, { 434506, 1 } } },
    { class = "HUNTER", spec = 3, name = "Tip of the Spear", max = 3, dur = 10,
      add = { { 259489, 1 } }, spend = { { 186270, 1 }, { 259495, 1 }, { 1250646, 1 } },
      note = "Primal Surge: set Kill Command to +2. Add Raptor Swipe as a spend if you take it." },
    { class = "HUNTER", spec = 2, name = "Precise Shots", max = 1, dur = 15,
      add = { { 19434, 1 } }, spend = { { 185358, 1 }, { 342049, 1 }, { 257620, 1 }, { 53351, 1 }, { 466930, 1 } },
      note = "No Scope: add Rapid Fire (257044) +1." },
    { class = "SHAMAN", spec = 3, name = "Tidal Waves", max = 2, dur = 15,
      add = { { 61295, 1 } }, spend = { { 77472, 1 }, { 1064, 1 } },
      note = "Farseer with Primordial Capacity: max 3." },
    { class = "PRIEST", spec = 2, name = "Holy Word: Serenity", cd = 2050, len = 60, cuts = { { 2061, 6 } } },
    { class = "PRIEST", spec = 2, name = "Holy Word: Sanctify", cd = 34861, len = 60, cuts = { { 596, 6 } } },
    { class = "PRIEST", spec = 2, name = "Holy Word: Chastise", cd = 88625, len = 60, cuts = { { 585, 4 }, { 132157, 4 } } },
}

local function AddExample(ex)
    local el = CopyTable(pa.DEFAULT_ELEMENT)
    el.id = DB.nextId
    DB.nextId = DB.nextId + 1
    el.name = ex.name
    el.loadConditions = { class = ex.class, specIndex = ex.spec }
    el.iconSpellId = ex.icon
    el.showGlow = ex.glow or false
    if ex.cd then
        el.triggerType = "cooldown"
        el.cooldown.spellId, el.cooldown.cooldown = ex.cd, ex.len
        for _, c in ipairs(ex.cuts) do table.insert(el.cooldown.reductions, { spellId = c[1], amount = c[2] }) end
    else
        local sc = el.spellcast
        sc.maxStacks, sc.duration = ex.max, ex.dur
        for _, a in ipairs(ex.add) do table.insert(sc.addRules, { spellId = a[1], stacks = a[2] }) end
        for _, s in ipairs(ex.spend) do table.insert(sc.clearRules, { spellId = s[1], stacks = s[2] }) end
    end
    DB.elements[#DB.elements + 1] = el
    pa.Changed(el)
    Pick("el", el.id)
end

local function BuildExamples(b)
    b:Header("Examples")
    b:Note("Spell cast trackers count off your own casts. Add one and it lands in your list, loaded for that spec. "
        .. "Holy Words use the game's cooldown when it can, the cuts are the fallback.")
    -- your class first
    local mine = select(2, UnitClass("player"))
    local list = {}
    for _, ex in ipairs(EXAMPLES) do if ex.class == mine then list[#list + 1] = ex end end
    for _, ex in ipairs(EXAMPLES) do if ex.class ~= mine then list[#list + 1] = ex end end
    local last
    for _, ex in ipairs(list) do
        local key = ex.class .. ex.spec
        if key ~= last then
            last = key
            local cname, cid
            for _, c in ipairs(pa.CLASSES) do if c[1] == ex.class then cname, cid = c[2], c[3] end end
            local _, sname = GetSpecializationInfoForClassID(cid, ex.spec)
            b:Header(cname .. "  " .. (sname or ""))
        end
        local row = b:Custom(40)
        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(28, 28)
        icon:SetPoint("LEFT", 0, 0)
        icon:SetTexture(pa.SpellIcon(ex.icon or ex.cd or ex.add[1][1]) or 134400)
        ns.RoundIcon(icon)
        local name = SmallText(row, 13, { 0.95, 0.95, 0.96, 1 })
        name:SetPoint("TOPLEFT", icon, "TOPRIGHT", 10, 0)
        name:SetText(ex.name)
        local sub = SmallText(row, 11, UI.textDim)
        sub:SetPoint("BOTTOMLEFT", icon, "BOTTOMRIGHT", 10, 0)
        sub:SetText(ex.cd and ("cooldown " .. ex.len .. "s") or ("max " .. ex.max .. ", " .. ex.dur .. "s"))
        local btn = ns.Button(row, "Add", 80, 26, function() AddExample(ex) end, 12)
        btn:SetPoint("RIGHT", 0, 0)
        b:Item(btn, ex.name, function() btn:Click() end)
        if ex.note then b:Note(ex.note) end
    end
end

-- spell lookup: book first, then walks ids in batches like the old dialog did
local lookup = { results = {}, rows = {} }

local function LookupPaint()
    for i, row in ipairs(lookup.rows) do
        local r = lookup.results[i]
        row:SetShown(r ~= nil)
        if r then
            row.icon:SetTexture(r.icon or 134400)
            row.name:SetText(r.name)
            row.id:SetText(r.id)
        end
    end
end

local function LookupRun(q)
    q = (q or ""):trim():lower()
    wipe(lookup.results)
    lookup.token = (lookup.token or 0) + 1
    if q == "" then
        lookup.status:SetText("Type part of a name, then Find.")
        LookupPaint()
        return
    end
    local seen, token = {}, lookup.token
    local function Add(id)
        local name = C_Spell.GetSpellName(id)
        if name and not seen[id] and name:lower():find(q, 1, true) then
            seen[id] = true
            lookup.results[#lookup.results + 1] = { id = id, name = name, icon = C_Spell.GetSpellTexture(id) }
        end
    end
    for line = 1, C_SpellBook.GetNumSpellBookSkillLines() do
        local info = C_SpellBook.GetSpellBookSkillLineInfo(line)
        if info then
            for slot = info.itemIndexOffset + 1, info.itemIndexOffset + info.numSpellBookItems do
                local kind, id = C_SpellBook.GetSpellBookItemType(slot, Enum.SpellBookSpellBank.Player)
                if kind == Enum.SpellBookItemType.Spell and id then Add(id) end
            end
        end
    end
    LookupPaint()
    local MAX, STEP = 500000, 5000
    local function Batch(from)
        if token ~= lookup.token then return end
        for id = from, math.min(from + STEP - 1, MAX) do Add(id) end
        LookupPaint()
        local nextId = from + STEP
        if nextId <= MAX and #lookup.results < #lookup.rows * 3 then
            lookup.status:SetText(string.format("Searching... %d%%  (%d found)", math.floor(nextId * 100 / MAX), #lookup.results))
            C_Timer.After(0.01, function() Batch(nextId) end)
        else
            lookup.status:SetText(#lookup.results .. " found. Click one to copy its id.")
        end
    end
    Batch(1)
end

local function BuildLookup(b)
    b:Header("Spell lookup")
    b:Note("For buff ids that arent in your spellbook. Finds the id, you paste it in.")
    local find = b:Custom(34)
    local q = b:NewEditBox(find, 360, 26)
    q:SetPoint("LEFT", 0, 0)
    q:SetScript("OnEnterPressed", function(s)
        s:ClearFocus()
        LookupRun(s:GetText())
    end)
    b:Item(q, "Spell name", function() q:SetFocus() end)
    local go = ns.Button(find, "Find", 110, 26, function() LookupRun(q:GetText()) end, 13)
    go:SetPoint("LEFT", q, "RIGHT", 8, 0)
    b:Item(go, "Find", function() go:Click() end)
    lookup.status = b:Text("Type part of a name, then Find.").label
    local copy = b:Custom(34)
    local copyBox = b:NewEditBox(copy, 120, 26)
    copyBox:SetPoint("LEFT", 0, 0)
    copyBox:SetScript("OnEditFocusGained", function(s) s:HighlightText() end)
    local hint = SmallText(copy, 12, UI.textDim)
    hint:SetPoint("LEFT", copyBox, "RIGHT", 10, 0)
    hint:SetText("picked id lands here, Ctrl+C")
    local list = b:Custom(10 * 28)
    for i = 1, 10 do
        local row = CreateFrame("Button", nil, list)
        row:SetSize(b:W(), 26)
        row:SetPoint("TOPLEFT", 0, -(i - 1) * 28)
        local hl = ns.Shape(row, "round", "BACKGROUND", 1, 1, 1, 0)
        hl:SetAllPoints()
        row.icon = row:CreateTexture(nil, "ARTWORK")
        row.icon:SetSize(22, 22)
        row.icon:SetPoint("LEFT", 4, 0)
        row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
        row.name = SmallText(row, 12)
        row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
        row.name:SetWidth(330)
        row.id = SmallText(row, 12, UI.textDim)
        row.id:SetPoint("RIGHT", -8, 0)
        row:SetScript("OnEnter", function() hl:SetVertexColor(1, 1, 1, 0.06) end)
        row:SetScript("OnLeave", function() hl:SetVertexColor(1, 1, 1, 0) end)
        row:SetScript("OnClick", function()
            copyBox:SetText(row.id:GetText())
            copyBox:SetFocus()
            copyBox:HighlightText()
        end)
        row:Hide()
        lookup.rows[i] = row
    end
end

local function BuildNone(b)
    b:Header("Nothing picked")
    b:Note("Make an icon, a bar or a group with the buttons on the left. "
        .. "Icons and bars are the trackers, groups line a few of them up and move them as one.")
end

-------------------------------------------------------------------------------
-- right side: one builder per page shape, kept and reused
-------------------------------------------------------------------------------
local pageTitle, pageScroll
local kept, current = {}, nil

local function PageKey()
    if view.kind == "el" then
        local el = Cur()
        if not el then return "none" end
        return table.concat({ "el", el.elementType, el.triggerType, #el.spellcast.addRules, #el.spellcast.clearRules,
            #el.cooldown.extraSpellIds, #el.cooldown.reductions, el.positioning }, ":")
    elseif view.kind == "group" then
        local g = CurGroup()
        if not g then return "none" end
        return "group:" .. #Members(g.id) .. ":" .. g.layout
    end
    return view.kind
end

local BUILDERS = { el = BuildElement, group = BuildGroup, import = BuildImport, lookup = BuildLookup, examples = BuildExamples, none = BuildNone }

local function ShowPage()
    local key = PageKey()
    local kind = key:match("^(%a+)")
    if kind == "none" then view.kind = "none" end
    local titles = { import = "Import / Export", lookup = "Spell lookup", examples = "Examples", none = "Prog Auras" }
    pageTitle:SetText(kind == "el" and Cur().name or kind == "group" and CurGroup().name or titles[kind])
    if current and current.key == key then
        current:Refresh()
        return
    end
    if current then current.content:Hide() end
    local b = kept[key]
    if b then
        b.content:Show()
        pageScroll:SetScrollChild(b.content)
        b:Refresh()
    else
        b = ns.NewBuilder(pageScroll, PAGE_W)
        b.key = key
        pageScroll:SetScrollChild(b.content)
        BUILDERS[kind](b)
        b:CloseCard()
        kept[key] = b
    end
    current = b
end

-------------------------------------------------------------------------------
-- left side: groups with their members, then the loose ones
-------------------------------------------------------------------------------
local listContent, unlockBtn
local rows = {}

local function Row(i)
    local row = rows[i]
    if row then return row end
    row = CreateFrame("Button", nil, listContent)
    row:SetHeight(ROW_H - 2)
    row:SetPoint("TOPLEFT", 0, -(i - 1) * ROW_H)
    row:SetPoint("RIGHT", listContent, "RIGHT", 0, 0)
    row.bg = ns.Shape(row, "round", "BACKGROUND", 1, 0.55, 0, 0)
    row.bg:SetAllPoints()
    row.fold = CreateFrame("Button", nil, row)
    row.fold:SetSize(20, ROW_H - 2)
    row.fold:SetPoint("LEFT", 4, 0)
    row.fold.text = SmallText(row.fold, 13, UI.textDim)
    row.fold.text:SetPoint("CENTER")
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(20, 20)
    row.icon:SetTexCoord(0.07, 0.93, 0.07, 0.93)
    row.name = SmallText(row, 13)
    row.tag = SmallText(row, 10, UI.textDim)
    row.tag:SetPoint("RIGHT", -8, 0)
    row.name:SetPoint("RIGHT", row.tag, "LEFT", -6, 0)
    row:SetScript("OnEnter", function(self)
        if not self.on then self.bg:SetVertexColor(1, 1, 1, 0.05) end
    end)
    row:SetScript("OnLeave", function(self)
        if not self.on then self.bg:SetVertexColor(1, 0.55, 0, 0) end
    end)
    row:SetScript("OnClick", function(self)
        if self.entry.kind == "el" then Pick("el", self.entry.el.id)
        elseif self.entry.kind == "group" then Pick("group", self.entry.g.id) end
    end)
    row.fold:SetScript("OnClick", function()
        local g = row.entry.g
        DB.collapsed[g.id] = not DB.collapsed[g.id] or nil
        Redraw()
    end)
    rows[i] = row
    return row
end

local function PaintList()
    local entries = {}
    for _, g in ipairs(DB.groups) do
        local members = Members(g.id)
        entries[#entries + 1] = { kind = "group", g = g, count = #members }
        if not DB.collapsed[g.id] then
            for _, el in ipairs(members) do entries[#entries + 1] = { kind = "el", el = el, indent = true } end
        end
    end
    local loose = {}
    for _, el in ipairs(DB.elements) do
        if el.positioning ~= "grouped" then loose[#loose + 1] = el end
    end
    if #DB.groups > 0 and #loose > 0 then entries[#entries + 1] = { kind = "head", text = "NOT IN A GROUP" } end
    for _, el in ipairs(loose) do entries[#entries + 1] = { kind = "el", el = el } end

    for i, e in ipairs(entries) do
        local row = Row(i)
        row.entry = e
        row:Show()
        row:EnableMouse(e.kind ~= "head")
        row.fold:SetShown(e.kind == "group")
        row.icon:ClearAllPoints()
        row.name:ClearAllPoints()
        row.name:SetPoint("RIGHT", row.tag, "LEFT", -6, 0)
        if e.kind == "group" then
            row.on = view.kind == "group" and DB.selGroup == e.g.id
            row.fold.text:SetText(DB.collapsed[e.g.id] and "+" or "-")
            row.icon:Hide()
            row.name:SetPoint("LEFT", 26, 0)
            row.name:SetText(e.g.name)
            -- off groups go grey like off trackers
            if e.g.enabled then
                row.name:SetTextColor(1, 0.70, 0.36)
            else
                row.name:SetTextColor(unpack(UI.textDim))
            end
            row.tag:SetText(e.count .. (e.g.enabled and "" or ", off"))
        elseif e.kind == "head" then
            row.on = false
            row.icon:Hide()
            row.name:SetPoint("LEFT", 8, 0)
            row.name:SetText(e.text)
            row.name:SetTextColor(unpack(UI.textDim))
            row.tag:SetText("")
        else
            local el = e.el
            row.on = view.kind == "el" and DB.sel == el.id
            row.icon:Show()
            row.icon:SetPoint("LEFT", e.indent and 30 or 8, 0)
            row.icon:SetTexture(pa.IconFor(el))
            row.icon:SetDesaturated(not el.enabled)
            row.name:SetPoint("LEFT", row.icon, "RIGHT", 8, 0)
            row.name:SetText(el.name)
            row.name:SetTextColor(unpack(el.enabled and UI.text or UI.textDim))
            row.tag:SetText((el.elementType == "icon" and "icon" or "bar") .. (el.enabled and "" or ", off"))
        end
        if row.on then
            row.bg:SetVertexColor(1, 0.55, 0, 0.16)
        else
            row.bg:SetVertexColor(1, 0.55, 0, 0)
        end
    end
    for i = #entries + 1, #rows do rows[i]:Hide() end
    listContent:SetHeight(math.max(1, #entries * ROW_H))
    unlockBtn.label:SetText(ns.db.general.unlocked and "Lock frames" or "Unlock frames")
end

Redraw = function()
    if not (win and win:IsShown()) then return end
    PaintList()
    ShowPage()
end
pa.Redraw = Redraw

-------------------------------------------------------------------------------
-- window
-------------------------------------------------------------------------------
local function CreateWindow()
    local f = CreateFrame("Frame", "ItsuUIProgAuras", UIParent)
    win = f
    f:SetSize(WIN_W, WIN_H)
    f:SetPoint("CENTER")
    ns.Glass(f, 0.84, "round", true)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:SetClampedToScreen(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    -- under DIALOG so the color picker + delete popup land on top
    f:SetFrameStrata("HIGH")
    f:SetScale(ns.db.general.configScale)
    f:Hide()
    tinsert(UISpecialFrames, "ItsuUIProgAuras")

    local bar = CreateFrame("Frame", nil, f)
    bar:SetHeight(48)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("TOPRIGHT")
    local barLine = bar:CreateTexture(nil, "BORDER")
    barLine:SetHeight(1)
    barLine:SetPoint("BOTTOMLEFT", 1, 0)
    barLine:SetPoint("BOTTOMRIGHT", -1, 0)
    barLine:SetColorTexture(1, 1, 1, 0.06)
    local ring = ns.Shape(bar, "circle", "ARTWORK", 1, 0.55, 0, 0.35)
    ring:SetSize(30, 30)
    ring:SetPoint("LEFT", 14, 0)
    local logo = bar:CreateTexture(nil, "ARTWORK", nil, 2)
    logo:SetSize(26, 26)
    logo:SetPoint("CENTER", ring, "CENTER")
    logo:SetTexture(ICON_FILE)
    ns.RoundIcon(logo)
    local title = SmallText(bar, 17, { 0.95, 0.95, 0.96, 1 })
    title:SetPoint("LEFT", ring, "RIGHT", 10, 0)
    title:SetText("Prog Auras")
    local close = ns.CloseButton(bar, function() f:Hide() end)
    close:SetPoint("RIGHT", -12, 0)

    local side = CreateFrame("Frame", nil, f)
    side:SetPoint("TOPLEFT", bar, "BOTTOMLEFT")
    side:SetPoint("BOTTOMLEFT")
    side:SetWidth(LIST_W)
    local sideLine = side:CreateTexture(nil, "BORDER")
    sideLine:SetWidth(1)
    sideLine:SetPoint("TOPRIGHT")
    sideLine:SetPoint("BOTTOMRIGHT", 0, 1)
    sideLine:SetColorTexture(1, 1, 1, 0.06)

    local bw = math.floor((LIST_W - 20 - 12) / 3)
    local x = 10
    for _, item in ipairs({
        { "+ Icon", function() NewElement("icon") end },
        { "+ Bar", function() NewElement("progressbar") end },
        { "+ Group", NewGroup },
    }) do
        local btn = ns.Button(side, item[1], bw, 28, item[2], 12)
        btn:SetPoint("TOPLEFT", x, -12)
        x = x + bw + 6
    end

    local listScroll = CreateFrame("ScrollFrame", nil, side, "UIPanelScrollFrameTemplate")
    listScroll:SetPoint("TOPLEFT", 10, -52)
    listScroll:SetPoint("BOTTOMRIGHT", -28, 92)
    listContent = CreateFrame("Frame", nil, listScroll)
    listContent:SetSize(LIST_W - 38, 1)
    listScroll:SetScrollChild(listContent)

    -- local half = math.floor((LIST_W - 26) / 2)
    -- local import = ns.Button(side, "Import", half, 28, function() Pick("import") end, 12)
    -- import:SetPoint("BOTTOMLEFT", 10, 48)
    -- local find = ns.Button(side, "Spell lookup", half, 28, function() Pick("lookup") end, 12)
    -- find:SetPoint("LEFT", import, "RIGHT", 6, 0)
    local import = ns.Button(side, "Import", bw, 28, function() Pick("import") end, 12)
    import:SetPoint("BOTTOMLEFT", 10, 48)
    local find = ns.Button(side, "Lookup", bw, 28, function() Pick("lookup") end, 12)
    find:SetPoint("LEFT", import, "RIGHT", 6, 0)
    local examples = ns.Button(side, "Examples", bw, 28, function() Pick("examples") end, 12)
    examples:SetPoint("LEFT", find, "RIGHT", 6, 0)
    unlockBtn = ns.Button(side, "", LIST_W - 20, 28, function()
        ns.db.general.unlocked = not ns.db.general.unlocked
        ns.ApplyShared()
        Redraw()
    end, 12)
    unlockBtn:SetPoint("BOTTOMLEFT", 10, 12)

    local page = CreateFrame("Frame", nil, f)
    page:SetPoint("TOPLEFT", side, "TOPRIGHT", 20, -16)
    page:SetPoint("BOTTOMRIGHT", -10, 12)
    pageTitle = SmallText(page, 20, { 0.96, 0.96, 0.97, 1 })
    pageTitle:SetPoint("TOPLEFT")
    pageTitle:SetWidth(PAGE_W)
    pageScroll = CreateFrame("ScrollFrame", nil, page, "UIPanelScrollFrameTemplate")
    pageScroll:SetPoint("TOPLEFT", 0, -36)
    pageScroll:SetPoint("BOTTOMRIGHT", -28, 0)

    f:SetScript("OnShow", Redraw)
    return f
end

function ns.OpenProgAuras()
    if not win then CreateWindow() end
    win:SetScale(ns.db.general.configScale)
    win:Show()
end

-------------------------------------------------------------------------------
-- stub page in the Itsu:UI config so it can be found
-------------------------------------------------------------------------------
ns.RegisterPanel(90.3, "Prog Auras", function(b)
    b:Text("Homemade auras. Stacks off your own casts, a buff, or a cooldown.")
    b:Header("Prog Auras")
    b:Text(function()
        return #DB.elements .. " trackers, " .. #DB.groups .. " groups"
    end)
    b:Buttons({ { "Open Prog Auras", function()
        if JarForeverConfig then JarForeverConfig:Hide() end
        ns.OpenProgAuras()
    end, 200 } })
    b:Check("Unlock frames to drag them", function() return ns.db.general.unlocked end, function(v)
        ns.db.general.unlocked = v
        ns.ApplyShared()
    end)
end, "Tools")

end
