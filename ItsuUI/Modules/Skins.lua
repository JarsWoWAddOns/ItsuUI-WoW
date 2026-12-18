-- Itsu:UI: glass over blizzards loot window, confirm popups, tooltips and the big windows
-- (map, character, spellbook...). only textures get added or faded out, no sizes or
-- anchors change. the controller probes sit on the popups + loot window so those lock up in combat

local _, ns = ...

-- ns.RegisterModule("skins", "Window Skins  (loot, popups, tooltips)", function()
ns.RegisterModule("skins", "Window Skins  (Blizzard windows, loot, popups, tooltips)", function()

local function Fade(...)
    for i = 1, select("#", ...) do
        local r = select(i, ...)
        if r then r:SetAlpha(0) end
    end
end

-- loot ------------------------------------------------------------------------

-- one card per row. the line takes the item quality color blizzard puts on NameFrame
local function SkinLootRow(_, row)
    if row.itsuCard or not row.NameFrame then return end
    local fill = ns.Shape(row, "round", "BACKGROUND", 1, 1, 1, 0.04, -6)
    fill:SetAllPoints()
    local line = ns.Shape(row, "roundline", "BORDER", 1, 1, 1, 0.10, -6)
    line:SetAllPoints()
    row.itsuCard = fill
    Fade(row.NameFrame, row.BorderFrame, row.QualityStripe, row.HighlightNameFrame, row.PushedNameFrame)
    hooksecurefunc(row.NameFrame, "SetVertexColor", function(_, r, g, b)
        line:SetVertexColor(r, g, b, 0.55)
    end)
    if row.HighlightNameFrame then
        hooksecurefunc(row.HighlightNameFrame, "Show", function() fill:SetVertexColor(1, 0.55, 0, 0.16) end)
        hooksecurefunc(row.HighlightNameFrame, "Hide", function() fill:SetVertexColor(1, 1, 1, 0.04) end)
    end
end

local function SkinLoot()
    local f = LootFrame
    if not f or f.glassFill then return end
    Fade(f.NineSlice, f.Bg, f.TopTileStreaks)
    ns.Glass(f, 0.88, "round", true)
    local title = f.TitleContainer and f.TitleContainer.TitleText
    if title then
        title:SetFont(ns.GetFont(), 14, "")
        title:SetTextColor(0.95, 0.95, 0.96)
    end
    -- blizzards x stays for the gamepad close path, ours sits on top of it
    if f.ClosePanelButton then
        f.ClosePanelButton:SetAlpha(0)
        local close = ns.CloseButton(f, CloseLoot, 22)
        close:SetPoint("TOPRIGHT", -5, -5)
        close:SetFrameLevel(f.ClosePanelButton:GetFrameLevel() + 2)
    end
    if f.ScrollBox then
        if f.ScrollBox.GetUpperShadowTexture then
            Fade(f.ScrollBox:GetUpperShadowTexture(), f.ScrollBox:GetLowerShadowTexture())
        end
        ScrollUtil.AddAcquiredFrameCallback(f.ScrollBox, SkinLootRow, f)
    end
end

-- popups ----------------------------------------------------------------------

local function SkinPopup(p)
    if not p or p.glassFill then return end
    Fade(p.BG, p.NineSlice, p.Border)
    ns.Glass(p, 0.92, "round", true)
    for i = 1, 4 do
        local b = p.GetButton and p:GetButton(i) or p["button" .. i]
        if b then ns.SkinButton(b, 12) end
    end
    if p.ExtraButton then ns.SkinButton(p.ExtraButton, 12) end
end

-- tooltips --------------------------------------------------------------------

local function SkinTip(tt)
    if not tt or tt.glassFill then return end
    Fade(tt.NineSlice)
    ns.Glass(tt, 0.92, "round")
end

-- windows ---------------------------------------------------------------------
-- same trick on the big blizzard windows: their frame art goes to alpha 0 and glass
-- goes under it. nothing moves or resizes, the windows work exactly like before.
-- parchment pages (quest text, gossip, books) stay so the dark text stays readable

local WINDOWS = {
    "CharacterFrame", "WorldMapFrame", "FriendsFrame", "PVEFrame", "MerchantFrame",
    "MailFrame", "OpenMailFrame", "GossipFrame", "QuestFrame", "SettingsPanel",
    "AddonList", "DressUpFrame", "BankFrame", "TradeFrame", "ItemTextFrame",
    "TabardFrame", "HelpFrame", "ChannelFrame", "QuestLogPopupDetailFrame", "RaidInfoFrame",
    -- load on demand, picked up when their addon loads
    "PlayerSpellsFrame", "CollectionsJournal", "WardrobeFrame", "EncounterJournal",
    "CommunitiesFrame", "ProfessionsFrame", "ProfessionsBookFrame", "MacroFrame",
    "InspectFrame", "AuctionHouseFrame", "ClassTrainerFrame", "GuildBankFrame",
    "TimeManagerFrame", "ItemSocketingFrame", "ItemUpgradeFrame", "StableFrame",
    "ClickBindingFrame",
}

-- the map canvas is thousands of pins, dont crawl it. filled in SkinWindow
local SKIP = {}

-- atlases that are only frame art. lowercase
local CHROME = {
    "^questlog%-frame$", "^questlog%-frame%-filigree", "^questlog%-frame%-gradient",
    -- "^questlog%-main%-background",  -- list text might be dark, keep it till seen in game
}

local GLYPH = { ["redbutton-exit"] = "x", ["redbutton-expand"] = "+", ["redbutton-condense"] = "-" }

local done = {}

local function IsChrome(tex)
    local a = tex.GetAtlas and tex:GetAtlas()
    if not a then return false end
    a = a:lower()
    for _, p in ipairs(CHROME) do
        if a:find(p) then return true end
    end
    return false
end

-- soft inner panel, for insets and edit boxes
local function Card(f, a, inset)
    local fill = ns.Shape(f, "round", "BACKGROUND", 1, 1, 1, a or 0.03, -6)
    local line = ns.Shape(f, "roundline", "BORDER", 1, 1, 1, 0.08, -6)
    for _, t in ipairs({ fill, line }) do
        t:SetPoint("TOPLEFT", inset or 0, -(inset or 0))
        t:SetPoint("BOTTOMRIGHT", -(inset or 0), inset or 0)
    end
    return fill, line
end

local function FadeButtonArt(b)
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
        local t = b[get](b)
        if t then t:SetAlpha(0) end
    end
end

-- red square x / + / - in the corner -> round glass button. still blizzards button so
-- the click path stays theirs
local function SkinRedButton(b, glyph)
    FadeButtonArt(b)
    local bg = ns.Shape(b, "circle", "BACKGROUND", 1, 1, 1, 0.05)
    local ring = ns.Shape(b, "ring", "BORDER", 1, 1, 1, 0.12)
    for _, t in ipairs({ bg, ring }) do
        t:SetPoint("TOPLEFT", 2, -2)
        t:SetPoint("BOTTOMRIGHT", -2, 2)
    end
    local x = b:CreateFontString(nil, "OVERLAY")
    x:SetFont(ns.GetFont(), 14, "")
    x:SetTextColor(0.78, 0.78, 0.80)
    x:SetPoint("CENTER", 0, 1)
    x:SetText(glyph)
    local hot = glyph == "x" and { 1, 0.45, 0.45 } or { 1, 0.55, 0 }
    b:HookScript("OnEnter", function()
        x:SetTextColor(hot[1], hot[2], hot[3])
        bg:SetVertexColor(hot[1], hot[2] * 0.6, hot[3] * 0.6, 0.14)
    end)
    b:HookScript("OnLeave", function()
        x:SetTextColor(0.78, 0.78, 0.80)
        bg:SetVertexColor(1, 1, 1, 0.05)
    end)
end

-- bottom / top tabs. picked one = the Active textures are shown, so follow those
local function SkinTab(tab)
    for _, t in ipairs(tab.TabTextures or tab.RotatedTextures or {}) do t:SetAlpha(0) end
    local fill, line = Card(tab, 0.05, 3)
    local hi = ns.Shape(tab, "round", "HIGHLIGHT", 1, 1, 1, 0.06)
    hi:SetPoint("TOPLEFT", 3, -3)
    hi:SetPoint("BOTTOMRIGHT", -3, 3)
    local A = ns.UI.accent
    local function Paint()
        if tab.MiddleActive:IsShown() then
            fill:SetVertexColor(A[1], A[2], A[3], 0.18)
            line:SetVertexColor(A[1], A[2], A[3], 0.55)
        else
            fill:SetVertexColor(1, 1, 1, 0.05)
            line:SetVertexColor(1, 1, 1, 0.10)
        end
    end
    for _, m in ipairs({ "Show", "Hide", "SetShown" }) do
        hooksecurefunc(tab.MiddleActive, m, Paint)
    end
    Paint()
end

-- thin rail + knob. blizzard swaps thumb atlases on hover, alpha 0 sticks through that
local function SkinScrollBar(sb)
    local track = sb.Track
    local thumb = track.Thumb or sb.Thumb
    for _, f in ipairs({ track, thumb }) do
        for _, r in ipairs({ f:GetRegions() }) do
            if r:IsObjectType("Texture") then r:SetAlpha(0) end
        end
    end
    if sb.Backplate then sb.Backplate:SetAlpha(0) end
    local rail = track:CreateTexture(nil, "BACKGROUND")
    rail:SetColorTexture(1, 1, 1, 0.05)
    rail:SetPoint("TOP")
    rail:SetPoint("BOTTOM")
    rail:SetWidth(4)
    local knob = thumb:CreateTexture(nil, "ARTWORK")
    knob:SetColorTexture(1, 1, 1, 0.28)
    knob:SetPoint("TOP", 0, -1)
    knob:SetPoint("BOTTOM", 0, 1)
    knob:SetWidth(4)
    thumb:HookScript("OnEnter", function() knob:SetColorTexture(1, 0.55, 0, 0.8) end)
    thumb:HookScript("OnLeave", function() knob:SetColorTexture(1, 1, 1, 0.28) end)
    for _, b in ipairs({ sb.Back, sb.Forward }) do
        if b and b.Texture then
            b.Texture:SetDesaturated(true)
            b.Texture:SetAlpha(0.45)
        end
    end
end

local function SkinOne(c)
    local kind = c:GetObjectType()
    local norm = c.GetNormalTexture and c:GetNormalTexture()
    local atlas = norm and norm:GetAtlas()
    if atlas and GLYPH[atlas:lower()] then
        SkinRedButton(c, GLYPH[atlas:lower()])
    elseif c.MiddleActive and c.Left and c.Middle then
        SkinTab(c)
    elseif c.Track and (c.Track.Thumb or c.Thumb) then
        SkinScrollBar(c)
    elseif kind == "DropdownButton" and c.Background and c.Arrow then
        c.Background:SetAlpha(0)
        Card(c, 0.05, 1)
    elseif kind == "EditBox" and c.Left and c.Middle and c.Right then
        c.Left:SetAlpha(0)
        c.Middle:SetAlpha(0)
        c.Right:SetAlpha(0)
        Card(c, 0.05, -2)
    elseif kind == "Button" and c.Left and c.Middle and c.Right and c.Left.SetAlpha and c:GetFontString() then
        ns.SkinButton(c, 12)
    elseif c.NineSlice and c.Bg then
        -- insets and other boxed panels
        c.NineSlice:SetAlpha(0)
        c.Bg:SetAlpha(0)
        Card(c, 0.03)
    end
end

-- crawl kids, skin each thing once. runs again on every open to catch late kids
local function Walk(f, depth)
    if depth > 7 then return end
    for _, r in ipairs({ f:GetRegions() }) do
        if not done[r] and r:IsObjectType("Texture") and IsChrome(r) then
            done[r] = true
            r:SetAlpha(0)
        end
    end
    for _, c in ipairs({ f:GetChildren() }) do
        if not c:IsForbidden() and not SKIP[c] then
            if not done[c] then
                done[c] = true
                SkinOne(c)
            end
            Walk(c, depth + 1)
        end
    end
end

local function SkinWindow(f)
    if not done[f] then
        done[f] = true
        -- the map's art lives on BorderFrame, which sits over the map, so glass goes on the map frame
        local art = f == WorldMapFrame and f.BorderFrame or f
        if f.ScrollContainer then SKIP[f.ScrollContainer] = true end
        Fade(art.NineSlice, art.Bg, art.TopTileStreaks, art.PortraitContainer, art.InsetBorderTop)
        if not f.glassFill then ns.Glass(f, 0.9, "round", true) end
        local title = art.TitleContainer and art.TitleContainer.TitleText
        if title then
            title:SetFont(ns.GetFont(), 14, "")
            title:SetTextColor(0.95, 0.95, 0.96)
        end
    end
    Walk(f, 0)
end

local hooked = {}
local function HookWindows()
    for _, name in ipairs(WINDOWS) do
        local f = _G[name]
        if f and not hooked[name] and not f:IsForbidden() then
            hooked[name] = true
            f:HookScript("OnShow", function() ns.RunWhenSafe("skin" .. name, function() SkinWindow(f) end) end)
            if f:IsShown() then SkinWindow(f) end
        end
    end
end

local lod = CreateFrame("Frame")
lod:RegisterEvent("ADDON_LOADED")
lod:SetScript("OnEvent", function() ns.RunWhenSafe("skinHook", HookWindows) end)

ns.RunWhenSafe("skins", function()
    HookWindows()
    SkinLoot()
    for i = 1, 4 do SkinPopup(_G["StaticPopup" .. i]) end
    for _, name in ipairs({ "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }) do
        SkinTip(_G[name])
    end
end)

end)
