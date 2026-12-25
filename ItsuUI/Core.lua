-- Itsu:UI for retail WoW 12.1
-- all of Jar's addons in one, this file is the shared stuff

local addonName, ns = ...

ns.UI = {
    bg        = { 0.10, 0.10, 0.12, 0.95 },
    header    = { 0.13, 0.13, 0.16, 1 },
    accent    = { 1.0,  0.55, 0.0,  1 },
    accentDim = { 0.70, 0.35, 0.0,  1 },
    text      = { 0.90, 0.90, 0.90, 1 },
    textDim   = { 0.55, 0.55, 0.58, 1 },
    section   = { 0.16, 0.16, 0.19, 1 },
    border    = { 0.22, 0.22, 0.26, 1 },
    sliderBg  = { 0.18, 0.18, 0.22, 1 },
    sliderFill= { 1.0,  0.55, 0.0,  0.6 },
    btnNormal = { 0.18, 0.18, 0.22, 1 },
    btnHover  = { 0.24, 0.24, 0.28, 1 },
    btnPress  = { 0.14, 0.14, 0.17, 1 },
    checkOff  = { 0.22, 0.22, 0.26, 1 },
}

ns.BACKDROP = {
    bgFile   = "Interface\\Buttons\\WHITE8X8",
    edgeFile = "Interface\\Buttons\\WHITE8X8",
    edgeSize = 1,
}

-------------------------------------------------------------------------------
-- Glass look: white shapes from gen_ui_textures.js, sliced so corners keep their size
-------------------------------------------------------------------------------
ns.UI_TEX = "Interface\\AddOns\\ItsuUI\\textures\\ui_"
local SLICE = {
    round = { 8, 8, 8, 8 },
    roundline = { 8, 8, 8, 8 },
    pill = { 16, 15, 16, 15 },
    pillline = { 16, 15, 16, 15 },
    shadow = { 24, 24, 24, 24 },
}

-- one tinted texture, stretched over whatever its anchored to
function ns.Shape(parent, shape, layer, r, g, b, a, sub)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub)
    t:SetTexture(ns.UI_TEX .. shape)
    local m = SLICE[shape]
    if m then t:SetTextureSliceMargins(m[1], m[2], m[3], m[4]) end
    t:SetVertexColor(r or 1, g or 1, b or 1, a or 1)
    return t
end

-- smoked panel: dark fill, white hairline, optional soft shadow under it.
-- kind is "round" (default) or "pill"
function ns.Glass(f, alpha, kind, shadow)
    kind = kind or "round"
    if shadow then
        f.glassShadow = ns.Shape(f, "shadow", "BACKGROUND", 0, 0, 0, 1, -8)
        f.glassShadow:SetPoint("TOPLEFT", -18, 14)
        f.glassShadow:SetPoint("BOTTOMRIGHT", 18, -22)
    end
    f.glassFill = ns.Shape(f, kind, "BACKGROUND", 0.06, 0.06, 0.075, alpha or 0.82, -7)
    f.glassFill:SetAllPoints()
    f.glassLine = ns.Shape(f, kind .. "line", "BORDER", 1, 1, 1, 0.10)
    f.glassLine:SetAllPoints()
    return f
end

-- round icon: circle mask on a texture that already has its art
function ns.RoundIcon(tex)
    local mask = tex:GetParent():CreateMaskTexture()
    mask:SetTexture(ns.UI_TEX .. "circle", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    mask:SetAllPoints(tex)
    tex:AddMaskTexture(mask)
    return mask
end

-- rounded button like the config window's. fill alpha moves on hover / press
function ns.Button(parent, text, width, height, onClick, size)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(width, height)
    btn.fill = ns.Shape(btn, "round", "BACKGROUND", 1, 1, 1, 0.06)
    btn.fill:SetAllPoints()
    btn.line = ns.Shape(btn, "roundline", "BORDER", 1, 1, 1, 0.12)
    btn.line:SetAllPoints()
    btn.label = btn:CreateFontString(nil, "OVERLAY")
    btn.label:SetFont(ns.GetFont(), size or 13, "")
    btn.label:SetTextColor(1, 0.70, 0.36)
    btn.label:SetPoint("CENTER")
    btn.label:SetText(text)
    btn:SetScript("OnEnter", function(s) s.fill:SetVertexColor(1, 1, 1, 0.11) end)
    btn:SetScript("OnLeave", function(s) s.fill:SetVertexColor(1, 1, 1, 0.06) end)
    btn:SetScript("OnMouseDown", function(s) s.fill:SetVertexColor(1, 1, 1, 0.03) end)
    btn:SetScript("OnMouseUp", function(s) s.fill:SetVertexColor(1, 1, 1, 0.11) end)
    if onClick then btn:SetScript("OnClick", onClick) end
    return btn
end

-- font objects per size, a template button swaps these on hover so SetFont alone wont stick
local btnFonts = {}
local function ButtonFont(size)
    local f = btnFonts[size]
    if not f then
        -- first one in, follow the font setting from here on
        if not next(btnFonts) then
            ns.OnShared(function()
                for s, font in pairs(btnFonts) do font:SetFont(ns.GetFont(), s, "") end
            end)
        end
        f = CreateFont("ItsuUIButtonFont" .. size)
        f:SetTextColor(1, 0.70, 0.36)
        btnFonts[size] = f
    end
    f:SetFont(ns.GetFont(), size, "")
    return f
end

-- a blizzard UIPanelButtonTemplate button dressed like ns.Button. keeps its name + scripts
function ns.SkinButton(b, size)
    for _, k in ipairs({ "Left", "Middle", "Right" }) do
        if b[k] then b[k]:SetAlpha(0) end
    end
    -- some of these can be nil, so no ipairs
    for _, get in ipairs({ "GetNormalTexture", "GetPushedTexture", "GetHighlightTexture", "GetDisabledTexture" }) do
        local t = b[get](b)
        if t then t:SetAlpha(0) end
    end
    b.fill = ns.Shape(b, "round", "BACKGROUND", 1, 1, 1, 0.06, -6)
    b.fill:SetAllPoints()
    b.line = ns.Shape(b, "roundline", "BORDER", 1, 1, 1, 0.12)
    b.line:SetAllPoints()
    local font = ButtonFont(size or 13)
    b:SetNormalFontObject(font)
    b:SetHighlightFontObject(font)
    b:HookScript("OnEnter", function(s) s.fill:SetVertexColor(1, 1, 1, 0.11) end)
    b:HookScript("OnLeave", function(s) s.fill:SetVertexColor(1, 1, 1, 0.06) end)
    return b
end

-- round x, goes red on hover
function ns.CloseButton(parent, onClick, size)
    local btn = CreateFrame("Button", nil, parent)
    btn:SetSize(size or 30, size or 30)
    local bg = ns.Shape(btn, "circle", "BACKGROUND", 1, 1, 1, 0.05)
    bg:SetAllPoints()
    local ring = ns.Shape(btn, "ring", "BORDER", 1, 1, 1, 0.12)
    ring:SetAllPoints()
    local x = btn:CreateFontString(nil, "OVERLAY")
    x:SetFont(ns.GetFont(), 14, "")
    x:SetTextColor(0.78, 0.78, 0.80)
    x:SetPoint("CENTER", 0, 1)
    x:SetText("x")
    btn:SetScript("OnEnter", function()
        x:SetTextColor(1, 0.45, 0.45)
        bg:SetVertexColor(1, 0.3, 0.3, 0.14)
    end)
    btn:SetScript("OnLeave", function()
        x:SetTextColor(0.78, 0.78, 0.80)
        bg:SetVertexColor(1, 1, 1, 0.05)
    end)
    btn:SetScript("OnClick", onClick)
    return btn
end

-- swap a BackdropTemplate frame's flat look for glass. keeps old callers working
function ns.GlassBackdrop(f, alpha, shadow)
    if f.SetBackdrop then f:SetBackdrop(nil) end
    if not f.glassFill then ns.Glass(f, alpha or 0.84, "round", shadow) end
    return f
end

ns.DEFAULT_FONT = "Fonts\\FRIZQT__.TTF"
-- font setting that means leave the game's fonts alone
ns.FONT_DEFAULT = "Blizzard Default"

-------------------------------------------------------------------------------
-- Media
-------------------------------------------------------------------------------
local LSM = LibStub("LibSharedMedia-3.0")
ns.LSM = LSM

local TEXTURE_PATH = "Interface\\AddOns\\ItsuUI\\textures\\"
local TEXTURES = {
    ["Smooth"]  = "smooth",
    ["Soft"]    = "soft",
    ["Gloss"]   = "gloss",
    ["Tube"]    = "tube",
    ["Bevel"]   = "bevel",
    ["Inset"]   = "inset",
    ["Chrome"]  = "chrome",
    ["Edge"]    = "edge",
    ["Fade"]    = "fade",
    ["Stripes"] = "stripes",
    ["Hatch"]   = "hatch",
    ["Lines"]   = "lines",
    ["Brushed"] = "brushed",
    -- from bar-textures
    ["Bevel 2"]   = "bevel2",
    ["Brushed 2"] = "brushed2",
    ["Chevron"]   = "chevron",
    ["Cloud"]     = "cloud",
    ["Dualtone"]  = "dualtone",
    ["Frosted"]   = "frosted",
    ["Glossy"]    = "glossy",
    ["Hammered"]  = "hammered",
    ["Scanline"]  = "scanline",
    ["Segmented"] = "segmented",
    ["Smooth 2"]  = "smooth2",
    ["Stone"]     = "stone",
    ["Striped"]   = "striped",
    ["Tube 2"]    = "tube2",
    ["Wave"]      = "wave",
    ["Woodgrain"] = "woodgrain",
}
for name, file in pairs(TEXTURES) do
    LSM:Register(LSM.MediaType.STATUSBAR, name, TEXTURE_PATH .. file .. ".tga")
end

-- fonts ship with us, no font pack needed. names match SharedMediaAdditionalFonts
local FONT_PATH = "Interface\\AddOns\\ItsuUI\\fonts\\"
local FONTS = {
    ["Abel"]                      = "Abel-Regular.ttf",
    ["Accidental Presidency"]     = "Accidental Presidency.ttf",
    ["ACTION MAN"]                = "ActionMan.ttf",
    ["Alatsi"]                    = "Alatsi-Regular.ttf",
    ["Alba Super"]                = "ALBAS___.ttf",
    ["Alexandria"]                = "Alexandria.ttf",
    ["Alyamama"]                  = "Alyamama.ttf",
    ["Arm Wrestler"]              = "ArmWrestler.ttf",
    ["Baar Sophia"]               = "BAARS___.TTF",
    ["Blazed"]                    = "Blazed.ttf",
    ["Boris Black Bloxx"]         = "BorisBlackBloxx.ttf",
    ["Boris Black Bloxx Dirty"]   = "BorisBlackBloxxDirty.ttf",
    ["Collegiate"]                = "COLLEGIA.ttf",
    ["Continuum Medium"]          = "ContinuumMedium.ttf",
    ["Dangrek"]                   = "Dangrek-Regular.ttf",
    ["DejaVu Sans"]               = "DejaVuSans.ttf",
    ["DejaVu Sans, Bold"]         = "DejaVuSans-Bold.ttf",
    ["DieDieDie"]                 = "DieDieDie.ttf",
    ["Diogenes"]                  = "DIOGENES.ttf",
    ["Disko"]                     = "Disko.ttf",
    ["Expressway, Bold"]          = "Expressway-Bold.ttf",
    ["Frakturika Spamless"]       = "FRAKS___.ttf",
    ["Homespun TT BRK"]           = "Homespun.ttf",
    ["IM Fell English SC"]        = "IMFeENsc28P.ttf",
    ["Impact"]                    = "impact.ttf",
    ["Liberation Sans"]           = "LiberationSans-Regular.ttf",
    ["Liberation Serif"]          = "LiberationSerif-Regular.ttf",
    ["Mystic Orbs"]               = "MystikOrbs.ttf",
    ["Pokemon Solid"]             = "Pokemon Solid.ttf",
    ["PT Sans Narrow, Bold"]      = "PTSansNarrow-Bold.ttf",
    ["Rock Show Whiplash"]        = "Rock Show Whiplash.ttf",
    ["SF Diego Sans"]             = "SF Diego Sans.ttf",
    ["Solange"]                   = "Solange.ttf",
    ["Star Cine"]                 = "starcine.ttf",
    ["Trashco"]                   = "trashco.ttf",
    ["Ubuntu Condensed"]          = "Ubuntu-C.ttf",
    ["Ubuntu Light"]              = "Ubuntu-L.ttf",
    ["Waltograph UI"]             = "waltographUI.ttf",
    ["X360"]                      = "X360.ttf",
    ["Yanone Kaffeesatz Regular"] = "YanoneKaffeesatz-Regular.ttf",
}
for name, file in pairs(FONTS) do
    LSM:Register(LSM.MediaType.FONT, name, FONT_PATH .. file)
end

function ns.GetTexture()
    return LSM:Fetch("statusbar", ns.db.general.texture)
end

-- font packs go missing and SetFont errors on a bad path
local fontProbe, checkedFont
function ns.GetFont()
    if ns.db.general.globalFont == ns.FONT_DEFAULT then return ns.DEFAULT_FONT end
    local font = LSM:Fetch("font", ns.db.general.globalFont) or ns.DEFAULT_FONT
    if font == ns.DEFAULT_FONT or font == checkedFont then return font end
    fontProbe = fontProbe or UIParent:CreateFontString(nil, "OVERLAY")
    if pcall(fontProbe.SetFont, fontProbe, font, 12, "") then
        checkedFont = font
        return font
    end
    return ns.DEFAULT_FONT
end

-- modules hook this for the settings they share (texture, font, opacity, unlock)
local sharedCallbacks = {}
function ns.OnShared(fn)
    sharedCallbacks[#sharedCallbacks + 1] = fn
end

function ns.ApplyShared()
    for _, fn in ipairs(sharedCallbacks) do fn() end
end

-- drag tab over a frame while Unlock Frames is on. up in DIALOG so nothing on top eats
-- the mouse, and the frame's own OnDragStop does the saving
local dragTabs = {}
-- when: optional, tab only shows while it returns true
function ns.AddDragTab(frame, label, when)
    local tab = CreateFrame("Frame", nil, frame)
    tab:SetFrameStrata("DIALOG")
    tab:SetClampedToScreen(true)
    tab:SetPoint("BOTTOMLEFT", frame, "TOPLEFT", 0, 3)
    -- amber chip, same as a picked toggle in the config window
    local fill = ns.Shape(tab, "round", "BACKGROUND", 0.85, 0.48, 0.08, 0.95)
    fill:SetAllPoints()
    local line = ns.Shape(tab, "roundline", "BORDER", 0, 0, 0, 0.5)
    line:SetAllPoints()
    tab.text = tab:CreateFontString(nil, "OVERLAY")
    tab.text:SetPoint("CENTER")
    tab.label = label
    tab.when = when
    tab:EnableMouse(true)
    tab:RegisterForDrag("LeftButton")
    tab:SetScript("OnDragStart", function()
        if InCombatLockdown() then return end
        frame:StartMoving()
    end)
    tab:SetScript("OnDragStop", function()
        local stop = frame:GetScript("OnDragStop")
        if stop then stop(frame) else frame:StopMovingOrSizing() end
    end)
    tab:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText("Drag to move " .. label)
        GameTooltip:Show()
    end)
    tab:SetScript("OnLeave", function() GameTooltip:Hide() end)
    dragTabs[#dragTabs + 1] = tab
    ns.SyncDragTabs()
    return tab
end

function ns.SyncDragTabs()
    local unlocked = ns.db.general.unlocked
    for _, tab in ipairs(dragTabs) do
        -- tab.text:SetFont(ns.GetFont(), 11, "OUTLINE")
        tab.text:SetFont(ns.GetFont(), 11, "")
        tab.text:SetTextColor(0.10, 0.07, 0.02)
        tab.text:SetText("+ " .. tab.label)
        tab:SetSize(tab.text:GetStringWidth() + 24, 20)
        tab:SetShown(unlocked and (not tab.when or tab.when()))
    end
end
ns.OnShared(ns.SyncDragTabs)

-------------------------------------------------------------------------------
-- Combat queue, anything touching secure frames goes thru here
-------------------------------------------------------------------------------
local pendingSafe = {}
function ns.RunWhenSafe(key, fn)
    if InCombatLockdown() then
        pendingSafe[key] = fn
    else
        pendingSafe[key] = nil
        fn()
    end
end

-------------------------------------------------------------------------------
-- Hiding blizz bars
-------------------------------------------------------------------------------
local barHider

-- clear a key w/o leaving taint on it
local function PurgeKey(t, k)
    t[k] = nil
    local c = 42
    repeat
        if t[c] == nil then
            t[c] = nil
        end
        c = c + 1
    until issecurevariable(t, k)
end

function ns.HideBlizzardBar(frame, clearEvents)
    if not frame then return end
    if not barHider then
        barHider = CreateFrame("Frame")
        barHider:Hide()
    end
    if clearEvents then
        frame:UnregisterAllEvents()
    end
    -- EditMode bits
    if frame.system then
        PurgeKey(frame, "isShownExternal")
    end
    if frame.HideBase then
        frame:HideBase()
    else
        frame:Hide()
    end
    frame:SetParent(barHider)
end

-------------------------------------------------------------------------------
-- Modules + panels
-------------------------------------------------------------------------------
ns.moduleList = {}
ns.panelList = {}

-- the old standalone addon for each module, both running at once would fight
ns.OLD_ADDONS = {
    bars       = "JarsG13Bars",
    unitFrames = "juf",
    cast       = "JarsCastbar",
    bags       = "JarsBags",
    npc        = "JarsNPCChat",
    rc         = "JarsResourceCounter",
    grid       = "JarGrid",
    fonts      = "JarsFontChanger",
    controller = "JarStick",
    mouseBars  = "JarsMouseActionBars",
    progAuras  = "JarsEasyTracker",
    tooltipIds = "JarsSpellIDTooltip",
    raid       = "JarsRaid",
    classAction = "ClassAction",
}
local OLD_NO_MODULE = { "JarsAddonConfig", "JarsTextures", "JarsErrorTrap" }

function ns.RegisterModule(key, label, fn)
    ns.moduleList[#ns.moduleList + 1] = { key = key, label = label, fn = fn }
end

-- group: panels with the same group sit indented under one sidebar heading
function ns.RegisterPanel(order, name, build, group)
    ns.panelList[#ns.panelList + 1] = { order = order, name = name, build = build, group = group }
end

-- toc has these as OptionalDeps so they load first, if on theyre already loaded by now
local function IsOldAddonOn(name)
    -- return C_AddOns.GetAddOnEnableState(name, UnitName("player")) > 0
    local loaded = C_AddOns.IsAddOnLoaded(name)
    return loaded
end

-- newer modules never had an old addon
function ns.IsModuleBlocked(key)
    local old = ns.OLD_ADDONS[key]
    return old and IsOldAddonOn(old)
end

function ns.IsModuleOn(key)
    return ns.db.modules[key] ~= false and not ns.IsModuleBlocked(key)
end

function ns.GetOldAddonsOn()
    local on = {}
    for _, name in pairs(ns.OLD_ADDONS) do
        if IsOldAddonOn(name) then on[#on + 1] = name end
    end
    for _, name in ipairs(OLD_NO_MODULE) do
        if IsOldAddonOn(name) then on[#on + 1] = name end
    end
    table.sort(on)
    return on
end

function ns.DisableOldAddons()
    -- blizz's addon list passes the guid here, not the name
    local me = UnitGUID("player")
    for _, name in ipairs(ns.GetOldAddonsOn()) do
        C_AddOns.DisableAddOn(name, me)
    end
    C_AddOns.SaveAddOns()
    ReloadUI()
end

-------------------------------------------------------------------------------
-- Saved variables
-------------------------------------------------------------------------------
local GENERAL_DEFAULTS = {
    texture      = "Solid",
    -- globalFont   = ns.FONT_DEFAULT,
    globalFont   = "Abel",
    bgAlpha      = 0,
    unlocked     = false,
    configScale  = 0.85, -- bumped x1.15 once below, so 0.98 on screen
    minimapAngle = -1.93,
}

local function InitDB()
    JarForeverDB = JarForeverDB or {}
    JarForeverCharDB = JarForeverCharDB or {}
    local db = JarForeverDB

    db.general = db.general or {}
    -- old font setting only ever covered this addon, friz was just its default
    if db.general.font then
        if db.general.font ~= "Friz Quadrata TT" then db.general.globalFont = db.general.font end
        db.general.font = nil
    end
    -- textures lost the Jar prefix
    if db.general.texture then db.general.texture = db.general.texture:gsub("^Jar ", "") end
    for k, v in pairs(GENERAL_DEFAULTS) do
        if db.general[k] == nil then db.general[k] = v end
    end
    -- abel is the new default, move people off blizzard default once
    if not db.general.fontBumped then
        if db.general.globalFont == ns.FONT_DEFAULT then db.general.globalFont = "Abel" end
        db.general.fontBumped = true
    end
    -- the window read a bit small, everyone gets 15% more once
    if not db.general.scaleBumped then
        db.general.configScale = math.min(1.5, db.general.configScale * 1.15)
        db.general.scaleBumped = true
    end
    db.modules = db.modules or {}
    -- keyboard bars by default, the controller is the other half of that switch
    if db.modules.controller == nil then db.modules.controller = false end
    -- mouse bars are opt in
    if db.modules.mouseBars == nil then db.modules.mouseBars = false end
    if db.modules.progAuras == nil then db.modules.progAuras = false end
    if db.modules.raid == nil then db.modules.raid = false end
    if db.modules.classAction == nil then db.modules.classAction = false end
    -- minimap + chat take over blizzard frames, opt in
    if db.modules.minimap == nil then db.modules.minimap = false end
    if db.modules.chat == nil then db.modules.chat = false end
    for _, key in ipairs({ "unitFrames", "bars", "cast", "bags", "npc", "rc", "grid", "xp", "gameMenu", "stance", "controller", "quests" }) do
        db[key] = db[key] or {}
    end
    JarForeverCharDB.bars = JarForeverCharDB.bars or {}
    JarForeverCharDB.controller = JarForeverCharDB.controller or {}

    -- coming from the standalone JarStick: take its settings over once. it's an OptionalDep
    -- so it has loaded by now if its still on
    if C_AddOns.IsAddOnLoaded("JarStick") then
        if not db.controller.imported and JarStickDB then
            db.controller = CopyTable(JarStickDB)
            db.controller.imported = true
        end
        if not JarForeverCharDB.controller.imported and JarStickCharDB then
            JarForeverCharDB.controller = CopyTable(JarStickCharDB)
            JarForeverCharDB.controller.imported = true
        end
    end

    ns.db = db
    ns.char = JarForeverCharDB
end

-- no blizzard tutorials or help tips, nobody needs them after 20 years
local TUTORIAL_CVARS = {
    showTutorials = "0",
    hideHelptips = "1",                                  -- retail only
    softTargetInteractionTutorialTotalInteractions = "2", -- interact key tip, 2 = done
}

local function HideTutorials()
    for cvar, want in pairs(TUTORIAL_CVARS) do
        local cur = C_CVar.GetCVar(cvar)
        if cur and cur ~= want then C_CVar.SetCVar(cvar, want) end
    end
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("PLAYER_REGEN_ENABLED")

eventFrame:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" then
        if arg1 ~= addonName then return end
        self:UnregisterEvent("ADDON_LOADED")
        InitDB()
        -- one broken module shouldnt take the rest down with it
        for _, m in ipairs(ns.moduleList) do
            if ns.IsModuleOn(m.key) then
                xpcall(m.fn, geterrorhandler())
            end
        end

    elseif event == "PLAYER_LOGIN" then
        HideTutorials()
        ns.CreateMinimapButton()
        print("|cffff8c00Itsu:UI|r loaded. Type |cff00ffff/jf|r for options.")
        local old = ns.GetOldAddonsOn()
        if #old > 0 then
            print("|cffff8c00Itsu:UI|r old addons still on: " .. table.concat(old, ", ") .. ". Type |cff00ffff/jf cleanup|r to turn them off.")
        end

    elseif event == "PLAYER_REGEN_ENABLED" then
        for key, fn in pairs(pendingSafe) do
            pendingSafe[key] = nil
            fn()
        end
    end
end)

-- what /js used to take, passed on to JarStick when controller mode is on
ns.JS_COMMANDS = {
    lock = true, unlock = true, mouse = true, reset = true, resetall = true, pad = true,
    debug = true, ring = true, book = true, spells = true, talents = true, ui = true,
    save = true, load = true, delete = true, list = true,
}

SLASH_JARFOREVER1 = "/jf"
SLASH_JARFOREVER2 = "/jarforever"
SLASH_JARFOREVER3 = "/jac"
SlashCmdList["JARFOREVER"] = function(msg)
    local raw = (msg or ""):trim() -- profile names keep their case
    msg = raw:lower()
    local cmd = msg:match("^(%S+)")
    if msg == "cleanup" then
        ns.DisableOldAddons()
    elseif cmd and ns.js and ns.js.SlashCommand and ns.JS_COMMANDS[cmd] then
        -- controller mode: JarStick's old /js commands live here now
        ns.js.SlashCommand(raw)
    else
        ns.ToggleConfig()
    end
end
