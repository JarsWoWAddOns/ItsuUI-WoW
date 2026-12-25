-- Itsu:UI: enemy nameplates in the hairline unit frame look. thin flat bar, name + numbers on a row above
-- reskins blizzards own plates, so all their logic (threat, casts, auras, size setting) still runs

local _, ns = ...

ns.RegisterModule("nameplates", "Enemy Nameplates  (thin hairline bars)", function()

local FLAT = "Interface\\Buttons\\WHITE8X8"
local GAP = 3
-- same softer reaction colors the hairline frames use
local SOFT = {
    { 1, 0, 0, 0.83, 0.28, 0.25 },
    { 1, 1, 0, 0.95, 0.80, 0.25 },
    { 0, 1, 0, 0.30, 0.80, 0.35 },
}

local hooked = {}
local skinned = setmetatable({}, { __mode = "k" })
local lines = setmetatable({}, { __mode = "k" })
local movedLevel = setmetatable({}, { __mode = "k" })

local function Near(a, b) return math.abs(a - b) < 0.05 end

local function Soften(uf)
    local bar = uf.HealthBarsContainer.healthBar
    local r, g, b = bar:GetStatusBarColor()
    if issecretvalue(r) then return end
    for _, c in ipairs(SOFT) do
        if Near(r, c[1]) and Near(g, c[2]) and Near(b, c[3]) then
            bar:SetStatusBarColor(c[4], c[5], c[6])
            return
        end
    end
end

local function SetFont(fs, size)
    fs:SetFont(ns.GetFont(), size, "")
    fs:SetShadowColor(0, 0, 0, 1)
    fs:SetShadowOffset(1, -1)
end

-- target / focus get a 1px line under the bar instead of blizzards border
local function SyncTarget(uf)
    local line = lines[uf]
    if not line then return end
    local border = uf.HealthBarsContainer.healthBar.selectedBorder
    line:SetShown(skinned[uf] and border:IsShown())
    line:SetVertexColor(border:GetVertexColor())
end

local function Unskin(uf)
    if not skinned[uf] then return end
    skinned[uf] = nil
    local bar = uf.HealthBarsContainer.healthBar
    bar.bgTexture:SetVertexColor(1, 1, 1, 1)
    bar.selectedBorder:SetAlpha(1)
    -- plates get reused, blizz doesnt reset these
    bar.LeftText:SetTextColor(1, 1, 1)
    bar.RightText:SetTextColor(1, 1, 1)
    -- level box back to its xml anchors
    local lvl = uf.PlayerLevelDiffFrame
    if movedLevel[uf] then
        movedLevel[uf] = nil
        lvl:ClearAllPoints()
        lvl:SetPoint("TOPLEFT", bar, "TOPRIGHT", 5, 3)
        lvl:SetPoint("BOTTOMLEFT", bar, "BOTTOMRIGHT", 5, -2)
    end
    SyncTarget(uf)
end

-- runs after blizzards UpdateAnchors, so their sizes are already set
local function Skin(uf)
    -- enemy vs friendly the same way blizzard picks it, optionTable is set right before UpdateAnchors
    if uf.optionTable ~= NamePlateEnemyFrameOptions or uf:IsShowOnlyName() then
        Unskin(uf)
        return
    end
    skinned[uf] = true

    local opts = NamePlateSetupOptions
    local box = uf.HealthBarsContainer
    local bar = box.healthBar
    local h = math.max(4, math.floor(opts.healthBarHeight * 0.35 + 0.5))
    local size = math.max(8, math.floor(opts.healthBarFontHeight * 0.75 + 0.5))

    box:SetHeight(h)
    bar.barTexture:SetTexture(FLAT)
    bar.bgTexture:SetTexture(FLAT)
    bar.bgTexture:SetTexCoord(0, 1, 0, 1)
    bar.bgTexture:SetDrawLayer("BACKGROUND")
    bar.bgTexture:ClearAllPoints()
    bar.bgTexture:SetAllPoints(bar)
    bar.bgTexture:SetVertexColor(1, 1, 1, 0.08)
    bar.selectedBorder:SetAlpha(0)

    -- name left, numbers right, one row above the bar
    local pct, num, extra = bar.LeftText, bar.RightText, bar.Text
    for _, fs in ipairs({ uf.name, pct, num, extra }) do
        SetFont(fs, size)
        fs:ClearAllPoints()
    end
    pct:SetPoint("BOTTOMRIGHT", box, "TOPRIGHT", 0, GAP)
    num:SetPoint("BOTTOMRIGHT", pct, "BOTTOMLEFT", -4, 0)
    extra:SetPoint("BOTTOMRIGHT", num, "BOTTOMLEFT", -4, 0)
    pct:SetTextColor(0.92, 0.92, 0.94)
    num:SetTextColor(0.63, 0.63, 0.67)
    uf.name:SetJustifyH("LEFT")
    uf.name:SetPoint("BOTTOMLEFT", box, "TOPLEFT", 0, GAP)
    uf.name:SetPoint("RIGHT", extra, "LEFT", -4, 0)

    -- forever's level box hangs off the bar top + bottom, the thin bar would squash it.
    -- keep a RIGHT anchor, blizz reads that to leave room for it. retail's is one point, left side
    local lvl = uf.PlayerLevelDiffFrame
    if lvl and lvl:GetNumPoints() > 1 then
        lvl:ClearAllPoints()
        lvl:SetPoint("LEFT", box, "RIGHT", 5, 0)
        lvl:SetHeight(opts.playerLevelDiffHeight)
        movedLevel[uf] = true
    end

    if not lines[uf] then
        local line = bar:CreateTexture(nil, "OVERLAY")
        line:SetTexture(FLAT)
        line:SetHeight(1)
        line:SetPoint("TOPLEFT", bar, "BOTTOMLEFT", 0, -2)
        line:SetPoint("TOPRIGHT", bar, "BOTTOMRIGHT", 0, -2)
        lines[uf] = line
    end
    SyncTarget(uf)
    Soften(uf)
end

local function Hook(uf)
    if hooked[uf] then return end
    hooked[uf] = true
    hooksecurefunc(uf, "UpdateAnchors", Skin)
    hooksecurefunc(uf.HealthBarsContainer.healthBar, "UpdateSelectionBorder", function() SyncTarget(uf) end)
end

hooksecurefunc("CompactUnitFrame_UpdateHealthColor", function(frame)
    if skinned[frame] then Soften(frame) end
end)

local f = CreateFrame("Frame")
f:RegisterEvent("NAME_PLATE_UNIT_ADDED")
f:SetScript("OnEvent", function(_, _, unit)
    -- forbidden plates (friendlies in instances) never come back from this
    local plate = C_NamePlate.GetNamePlateForUnit(unit)
    local uf = plate and plate.UnitFrame
    if not uf or not uf.HealthBarsContainer then return end
    Hook(uf)
    Skin(uf)
end)

end)
