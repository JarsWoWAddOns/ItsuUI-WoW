-- Itsu:UI: glass over blizzards loot window, confirm popups and tooltips
-- only textures get added or faded out, no sizes or anchors change. the controller
-- probes sit on the popups + loot window so those lock up in combat

local _, ns = ...

ns.RegisterModule("skins", "Window Skins  (loot, popups, tooltips)", function()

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

ns.RunWhenSafe("skins", function()
    SkinLoot()
    for i = 1, 4 do SkinPopup(_G["StaticPopup" .. i]) end
    for _, name in ipairs({ "GameTooltip", "ItemRefTooltip", "ShoppingTooltip1", "ShoppingTooltip2" }) do
        SkinTip(_G[name])
    end
end)

end)
