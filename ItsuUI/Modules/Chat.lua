-- Itsu:UI chat. glass behind the chat windows, flat tabs, no button column.
-- looks only. messages can be secret in 12.1 so nothing here reads or touches them

local _, ns = ...

ns.RegisterModule("chat", "Chat  (glass windows + tabs)", function()

ns.db.chat = ns.db.chat or {}
local DB = ns.db.chat
local DEFAULTS = {
    bgAlpha = 0.55,     -- same as the quest list
    fade = true,
    fontSize = 14,
    icons = true,
}
for k, v in pairs(DEFAULTS) do
    if DB[k] == nil then DB[k] = v end
end

local ACCENT = ns.UI.accent
local ICON, GAP = 20, 2
local FADE_IN, FADE_OUT = 0.15, 1.5

-- blizzard art we dont want gets parked in here
local hider = CreateFrame("Frame")
hider:Hide()

-- all our bits live in these, keyed by the blizzard frame. never written onto their frames
local panels, tabs, boxes = {}, {}, {}
local faded = {}     -- chat frame -> true while blizz has it faded in
local selected = {}  -- tab -> last selected flag from FCFTab_UpdateColors
local holder

local function Blank(tex)
    if tex and tex:IsObjectType("Texture") then tex:SetTexture(nil) end
end

-------------------------------------------------------------------------------
-- fonts
-------------------------------------------------------------------------------

local tabFont = CreateFont("ItsuUIChatTabFont")
local function SyncTabFont()
    tabFont:SetFont(ns.GetFont(), 12, "")
    tabFont:SetShadowOffset(1, -1)
    tabFont:SetShadowColor(0, 0, 0, 0.8)
end
SyncTabFont()

-- straight on the frame, so blizzards saved size per window stays as it was
local function ApplyFont(cf)
    local font, size = ns.GetFont(), DB.fontSize
    cf:SetFont(font, size, "")
    cf:SetShadowOffset(1, -1)
    cf:SetShadowColor(0, 0, 0, 0.85)
    if cf.editBox then cf.editBox:SetFont(font, size, "") end
end

-------------------------------------------------------------------------------
-- glass panel, fades with blizzards own fade in / out
-------------------------------------------------------------------------------

local function ApplyLook(p)
    local a = DB.bgAlpha
    p.glassFill:SetVertexColor(0.06, 0.06, 0.075, a)
    p.glassLine:SetVertexColor(1, 1, 1, math.min(0.10, a * 0.2))
    p.glassShadow:SetVertexColor(0, 0, 0, a)
end

local function FadeStep(p, elapsed)
    if p.want > p.cur then
        p.cur = math.min(p.want, p.cur + elapsed / FADE_IN)
    else
        p.cur = math.max(p.want, p.cur - elapsed / FADE_OUT)
    end
    p:SetAlpha(p.cur)
    if p.cur == p.want then p:SetScript("OnUpdate", nil) end
end

-- stays up while blizz has the window faded in or you're typing in it
local function SyncPanel(cf, instant)
    local p = panels[cf]
    if not p then return end
    local typing = cf.editBox and cf.editBox:HasFocus()
    p.want = (not DB.fade or faded[cf] or typing) and 1 or 0
    if instant or not p:IsVisible() then
        p:SetScript("OnUpdate", nil)
        p.cur = p.want
        p:SetAlpha(p.cur)
    elseif p.cur ~= p.want then
        p:SetScript("OnUpdate", FadeStep)
    end
end

local function NewPanel(cf)
    local bg = _G[cf:GetName() .. "Background"]
    -- own strata under the chat frame, a plain child would draw over the text
    local p = CreateFrame("Frame", nil, cf)
    p:SetFrameStrata("BACKGROUND")
    p:SetPoint("TOPLEFT", bg, "TOPLEFT", -2, 0)
    p:SetPoint("BOTTOMRIGHT", bg, "BOTTOMRIGHT", 2, 2)
    ns.Glass(p, DB.bgAlpha, "round", true)
    ApplyLook(p)
    p.cur, p.want = 1, 1
    p:SetScript("OnShow", function() SyncPanel(cf, true) end)
    return p
end

-------------------------------------------------------------------------------
-- tabs: flat chips, amber underline on the picked one, soft amber when a tell comes in
-------------------------------------------------------------------------------

local TAB_ART = { "Left", "Middle", "Right", "ActiveLeft", "ActiveMiddle", "ActiveRight",
    "HighlightLeft", "HighlightMiddle", "HighlightRight", "glow" }

local function StyleTab(tab)
    local t = tabs[tab]
    if not t then return end
    local sel = selected[tab]
    local alert = not sel and ChatFrameUtil.IsTabAlerting(tab)
    t.line:SetShown(sel and true or false)
    if alert then
        t.fill:SetVertexColor(ACCENT[1], ACCENT[2], ACCENT[3], 0.25)
    else
        t.fill:SetVertexColor(1, 1, 1, sel and 0.10 or 0.04)
    end
    -- whisper tabs keep their chat color
    if tab.selectedColorTable then return end
    local fs = tab:GetFontString()
    if alert then
        fs:SetTextColor(1, 0.70, 0.36)
    elseif sel then
        fs:SetTextColor(0.95, 0.95, 0.95)
    else
        fs:SetTextColor(0.62, 0.62, 0.66)
    end
end

local function SkinTab(tab, cf)
    if not tab or tabs[tab] then return end
    for _, k in ipairs(TAB_ART) do Blank(tab[k]) end
    -- old style tab flash, its one texture
    local flash = _G[tab:GetName() .. "Flash"]
    if flash then
        for _, r in ipairs({ flash:GetRegions() }) do Blank(r) end
    end
    local t = {}
    -- the art is 32 tall but the text sits low, chip goes around the text
    t.fill = ns.Shape(tab, "round", "BACKGROUND", 1, 1, 1, 0.04, 1)
    t.fill:SetPoint("TOPLEFT", 1, -11)
    t.fill:SetPoint("BOTTOMRIGHT", -1, 2)
    t.hover = ns.Shape(tab, "round", "HIGHLIGHT", 1, 1, 1, 0.06)
    t.hover:SetAllPoints(t.fill)
    t.line = tab:CreateTexture(nil, "ARTWORK")
    t.line:SetHeight(2)
    t.line:SetPoint("BOTTOMLEFT", t.fill, "BOTTOMLEFT", 6, 0)
    t.line:SetPoint("BOTTOMRIGHT", t.fill, "BOTTOMRIGHT", -6, 0)
    t.line:SetColorTexture(ACCENT[1], ACCENT[2], ACCENT[3], 1)
    tab:SetNormalFontObject(tabFont)
    tabs[tab] = t
    selected[tab] = not cf.isDocked or cf == FCFDock_GetSelectedWindow(GENERAL_CHAT_DOCK)
    StyleTab(tab)
end

-------------------------------------------------------------------------------
-- edit box: glass only while typing, blizz colors the channel header already
-------------------------------------------------------------------------------

local BOX_ART = { "Left", "Mid", "Right", "FocusLeft", "FocusMid", "FocusRight" }

local function SyncBox(box)
    local b = boxes[box]
    local on = box:HasFocus()
    b.fill:SetShown(on)
    b.line:SetShown(on)
    SyncPanel(b.cf)
end

local function SkinBox(cf)
    local box = cf.editBox
    if not box or boxes[box] then return end
    local name = box:GetName()
    for _, k in ipairs(BOX_ART) do Blank(_G[name .. k]) end
    -- lines up with the panel edges above it
    local fill = ns.Shape(box, "round", "BACKGROUND", 0.06, 0.06, 0.075, 0.85, -8)
    fill:SetPoint("TOPLEFT", 1, -5)
    fill:SetPoint("BOTTOMRIGHT", 1, 5)
    local line = ns.Shape(box, "roundline", "BORDER", 1, 1, 1, 0.12)
    line:SetAllPoints(fill)
    boxes[box] = { fill = fill, line = line, cf = cf }
    box:HookScript("OnEditFocusGained", SyncBox)
    box:HookScript("OnEditFocusLost", SyncBox)
    box:HookScript("OnShow", SyncBox)
    SyncBox(box)
end

-------------------------------------------------------------------------------
-- one chat window
-------------------------------------------------------------------------------

local function SkinFrame(cf)
    if not cf or panels[cf] then return end
    local name = cf:GetName()
    -- blizz fades these, a blank texture fades fine and shows nothing
    for _, k in ipairs(CHAT_FRAME_TEXTURES) do Blank(_G[name .. k]) end
    -- button column. parked, since blizzards fades call Show on it
    if cf.buttonFrame then cf.buttonFrame:SetParent(hider) end
    panels[cf] = NewPanel(cf)
    faded[cf] = cf.hasBeenFaded and true or nil
    SkinTab(_G[name .. "Tab"], cf)
    SkinBox(cf)
    ApplyFont(cf)
    SyncPanel(cf, true)
end

-- new windows and whisper tabs can show up any time
local function SkinAll()
    for _, name in ipairs(CHAT_FRAMES) do SkinFrame(_G[name]) end
end

local function RefreshAll()
    SkinAll()
    for cf, p in pairs(panels) do
        ApplyLook(p)
        ApplyFont(cf)
        SyncPanel(cf, true)
    end
end

-------------------------------------------------------------------------------
-- social + menu: blizzards own buttons, moved onto the tab row
-------------------------------------------------------------------------------

-- tabs start after the icons
local function PlaceDock()
    local dock = GENERAL_CHAT_DOCK
    if not dock or not dock.primary then return end
    local x = (holder and DB.icons) and (ICON * 2 + GAP + 4) or 0
    dock:SetPoint("BOTTOMLEFT", dock.primary.Background, "TOPLEFT", x, 0)
end

-- the alert container re-anchors quick join on every toast, put it back after
local function PlaceSocial()
    local q = QuickJoinToastButton
    if not q or not holder then return end
    q:ClearAllPoints()
    q:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT")
end

local function DressIcon(btn)
    btn:SetParent(holder)
    -- up with the tabs, so the quick join toast slides out over them not under
    btn:SetFrameStrata("MEDIUM")
    btn:SetFrameLevel(30)
    btn:SetSize(ICON, ICON)
    local chip = ns.Shape(btn, "circle", "BACKGROUND", 0.06, 0.06, 0.075, 0.85, -8)
    chip:SetPoint("TOPLEFT", -2, 2)
    chip:SetPoint("BOTTOMRIGHT", 2, -2)
    local ring = ns.Shape(btn, "ring", "BORDER", 1, 1, 1, 0.12, -8)
    ring:SetAllPoints(chip)
end

local function BuildIcons()
    local dock = GENERAL_CHAT_DOCK
    if holder or not dock then return end
    -- child of the dock so it hides with chat (controller's select hold hides the dock)
    holder = CreateFrame("Frame", nil, dock)
    holder:SetSize(ICON * 2 + GAP, ICON)
    holder:SetPoint("BOTTOMLEFT", dock.primary.Background, "TOPLEFT", 2, 2)
    holder:SetShown(DB.icons)

    if QuickJoinToastButton then
        DressIcon(QuickJoinToastButton)
        PlaceSocial()
    end
    if ChatFrameMenuButton then
        DressIcon(ChatFrameMenuButton)
        ChatFrameMenuButton:ClearAllPoints()
        ChatFrameMenuButton:SetPoint("BOTTOMLEFT", holder, "BOTTOMLEFT", ICON + GAP, 0)
    end
    -- the rest of the chat toasts (bnet, tts) stack up from above the tab row
    if ChatAlertFrame then
        ChatAlertFrame:ClearAllPoints()
        ChatAlertFrame:SetPoint("BOTTOMLEFT", holder, "TOPLEFT", 0, 4)
        hooksecurefunc(ChatAlertFrame, "UpdateAnchors", PlaceSocial)
    end
    -- voice buttons hang off UIParent, not the button column
    for _, b in ipairs({ ChatFrameToggleVoiceDeafenButton, ChatFrameToggleVoiceMuteButton }) do
        if b then b:SetParent(hider) end
    end
    PlaceDock()
end

local function SyncIcons()
    if not holder then return end
    holder:SetShown(DB.icons)
    PlaceDock()
end

-------------------------------------------------------------------------------
-- hooks
-------------------------------------------------------------------------------

hooksecurefunc("FCF_FadeInChatFrame", function(cf)
    faded[cf] = true
    SyncPanel(cf)
end)
hooksecurefunc("FCF_FadeOutChatFrame", function(cf)
    faded[cf] = nil
    SyncPanel(cf)
end)

hooksecurefunc("FCFTab_UpdateColors", function(tab, sel)
    selected[tab] = sel and true or false
    StyleTab(tab)
end)
-- blizzards glow is blanked, these light the chip instead
hooksecurefunc("FCF_StartAlertFlash", function(cf) StyleTab(_G[cf:GetName() .. "Tab"]) end)
hooksecurefunc("FCF_StopAlertFlash", function(cf) StyleTab(_G[cf:GetName() .. "Tab"]) end)

-- the tab menu's font size, ours wins
hooksecurefunc("FCF_SetChatWindowFontSize", function(_, cf)
    cf = cf or FCF_GetCurrentChatFrame()
    if cf and panels[cf] then ApplyFont(cf) end
end)

hooksecurefunc("FCF_OpenTemporaryWindow", SkinAll)
hooksecurefunc("FCF_OpenNewWindow", SkinAll)
hooksecurefunc("FCFDock_SetPrimary", PlaceDock)

local queued = false
local function QueueRefresh()
    if queued then return end
    queued = true
    -- next frame, after blizz has set the windows up from its saved settings
    C_Timer.After(0, function()
        queued = false
        RefreshAll()
    end)
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("UPDATE_CHAT_WINDOWS")
ev:RegisterEvent("UPDATE_FLOATING_CHAT_WINDOWS")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then BuildIcons() end
    QueueRefresh()
end)

ns.OnShared(function()
    SyncTabFont()
    for cf in pairs(panels) do ApplyFont(cf) end
end)

SkinAll()

ns.RegisterPanel(50.36, "Chat", function(b)
    b:Header("Chat Windows")
    b:Slider("Background opacity", 0, 1, 0.05,
        function() return DB.bgAlpha end,
        function(v) DB.bgAlpha = v; RefreshAll() end,
        function(v) return string.format("%.0f%%", v * 100) end)
    b:Check("Fade out when the mouse is away",
        function() return DB.fade end,
        function(v) DB.fade = v; RefreshAll() end)
    b:Slider("Font size", 10, 24, 1,
        function() return DB.fontSize end,
        function(v) DB.fontSize = v; RefreshAll() end)
    b:Note("This size is used for every chat window, the font size on the chat tab menu won't change it.")
    b:Check("Social and menu icons on the tab row",
        function() return DB.icons end,
        function(v) DB.icons = v; SyncIcons() end)
end, "Interface")

end)
