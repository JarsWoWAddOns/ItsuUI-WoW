-- Itsu:UI controller mode, started from JarStick. edit it here
-- JarStick wheels
-- Select wheel: hold Select, push the right stick, let go of Select to open the pick.
-- Also the R1 layer: party targets on the dpad, yourself on L1.

local _, jf = ...
jf.jsParts = jf.jsParts or {}
jf.jsParts[#jf.jsParts + 1] = function(ns, ADDON)

local PALETTE = {
    bg = { 0.10, 0.10, 0.12, 0.92 },
    accent = { 1.0, 0.55, 0.0, 1 },
    text = { 0.95, 0.95, 0.95, 1 },
    textDim = { 0.70, 0.70, 0.70, 1 },
    border = { 0.25, 0.25, 0.28, 1 },
}
local CIRCLE = "Interface\\CHARACTERFRAME\\TempPortraitAlphaMask"

-- clockwise from the top. no game menu, Start already does it and calling it from addon code taints.
-- RunBinding is blizzard only now (ADDON_ACTION_FORBIDDEN), so each item calls what its binding runs.
-- spellbook and talents are blizzards own here, L2 + R2 + A / Y open the jarstick book
local ITEMS = {
    { name = "Character", fn = function() ToggleCharacter("PaperDollFrame") end, icon = "Interface\\Icons\\INV_Chest_Cloth_17" },
    { name = "Bags", fn = function() ToggleAllBags() end, icon = "Interface\\Icons\\INV_Misc_Bag_08" },
    { name = "Map & quests", fn = function() ToggleWorldMap() end, icon = "Interface\\Icons\\INV_Misc_Map_01" },
    { name = "Group finder", fn = function() PVEFrame_ToggleFrame() end, icon = "Interface\\Icons\\INV_Sword_04" },
    { name = "Spellbook", fn = function() PlayerSpellsUtil.ToggleSpellBookFrame() end, icon = "Interface\\Icons\\INV_Misc_Book_09" },
    { name = "Talents", fn = function() PlayerSpellsUtil.ToggleClassTalentOrSpecFrame() end, icon = "Interface\\Icons\\Ability_Marksmanship" },
    { name = "Professions", fn = function() ToggleProfessionsBook() end, icon = "Interface\\Icons\\Trade_BlackSmithing" },
    { name = "Collections", fn = function() ToggleCollectionsJournal() end, icon = "Interface\\Icons\\Ability_Mount_RidingHorse" },
    { name = "Friends", fn = function() ToggleFriendsFrame() end, icon = "Interface\\Icons\\INV_Misc_GroupNeedMore" },
    { name = "Guild", fn = function() ToggleGuildFrame() end, icon = "Interface\\Icons\\INV_Shirt_GuildTabard_01" },
    { name = "Achievements", icon = "Interface\\Icons\\Achievement_General", fn = function()
        if (HasCompletedAnyAchievement() or IsInGuild()) and CanShowAchievementUI() then ToggleAchievementFrame() end
    end },
    { name = "Adventure guide", icon = "Interface\\Icons\\INV_Bone_Skull_04", fn = function()
        if CanShowEncounterJournal() then ToggleEncounterJournal() end
    end },
    { name = "Calendar", fn = function() ToggleCalendar() end, icon = "Interface\\Icons\\INV_Misc_Note_01" },
    { name = "Housing", fn = function() HousingFramesUtil.ToggleHousingDashboard() end, icon = "Interface\\Icons\\INV_Misc_Rune_01" },
    { name = "Shop", fn = function() ToggleStoreUI() end, icon = "Interface\\Icons\\INV_Misc_Coin_01" },
    -- the config window, the pad drives it (Config.lua cfgNav)
    { name = "Itsu:UI", fn = function() jf.ToggleConfig() end, icon = "Interface\\AddOns\\ItsuUI\\textures\\icon.tga" },
}

local R_ITEM, R_LABEL = 150, 222

local function Stick()
    local st = C_GamePad.GetDeviceMappedState()
    local s = st and st.sticks and st.sticks[ns.db.rightStick]
    if not s then return 0, 0 end
    -- retail invert flips the axes in the pad config, undo it so up is still up here
    local f = ns.stickFlip or { x = 1, y = 1 }
    return (s.x or 0) * f.x, (s.y or 0) * f.y
end

-- degrees clockwise from straight up, y up is positive on the pad
local function Angle(x, y)
    return (math.deg(math.atan2(x, y)) + 360) % 360
end

local function Circle(parent, size, layer)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND")
    t:SetTexture(CIRCLE)
    t:SetSize(size, size)
    return t
end

-- shared hub dot that rides the edge toward the stick
local function PointDot(dot, hub, x, y, r)
    local len = math.sqrt(x * x + y * y)
    dot:SetShown(len > 0.2)
    if len > 0.2 then
        dot:ClearAllPoints()
        dot:SetPoint("CENTER", hub, "CENTER", x / len * r, y / len * r)
    end
end

-- select wheel ------------------------------------------------------------------

local wheel
local ws = { pick = nil, active = false, used = false, held = false, t = 0 }

local function BuildWheel()
    wheel = CreateFrame("Frame", "JarStickWheel", UIParent)
    wheel:SetSize(560, 560)
    wheel:SetPoint("CENTER", 0, 30)
    wheel:SetFrameStrata("FULLSCREEN_DIALOG")
    wheel:Hide()
    local bg = Circle(wheel, 2 * R_LABEL + 40)
    bg:SetPoint("CENTER")
    bg:SetVertexColor(0, 0, 0, 0.5)

    wheel.items = {}
    local n = #ITEMS
    for i, it in ipairs(ITEMS) do
        local a = math.rad((i - 1) * 360 / n)
        local f = CreateFrame("Frame", nil, wheel)
        f:SetSize(54, 54)
        f:SetPoint("CENTER", wheel, "CENTER", math.sin(a) * R_ITEM, math.cos(a) * R_ITEM)
        f.disc = Circle(f, 54)
        f.disc:SetPoint("CENTER")
        f.icon = f:CreateTexture(nil, "ARTWORK")
        f.icon:SetSize(34, 34)
        f.icon:SetPoint("CENTER")
        f.icon:SetTexture(it.icon)
        local mask = f:CreateMaskTexture()
        mask:SetTexture(CIRCLE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetAllPoints(f.icon)
        f.icon:AddMaskTexture(mask)
        f.label = wheel:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        local lx, ly = math.sin(a) * R_LABEL, math.cos(a) * R_LABEL
        f.label:SetPoint(math.abs(lx) < 30 and "CENTER" or lx > 0 and "LEFT" or "RIGHT", wheel, "CENTER", lx, ly)
        f.label:SetText(it.name)
        f.label:SetShadowOffset(1, -1)
        wheel.items[i] = f
    end

    wheel.hub = CreateFrame("Frame", nil, wheel)
    wheel.hub:SetSize(132, 132)
    wheel.hub:SetPoint("CENTER")
    local ring = Circle(wheel.hub, 132, "BORDER")
    ring:SetPoint("CENTER")
    ring:SetVertexColor(unpack(PALETTE.accent))
    local hub = Circle(wheel.hub, 126, "ARTWORK")
    hub:SetPoint("CENTER")
    hub:SetVertexColor(0.1, 0.1, 0.12, 0.97)
    wheel.name = wheel.hub:CreateFontString(nil, "OVERLAY", "GameFontNormalLarge")
    wheel.name:SetPoint("CENTER", 0, 8)
    wheel.name:SetWidth(120)
    wheel.hint = wheel.hub:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    wheel.hint:SetPoint("TOP", wheel.name, "BOTTOM", 0, -4)
    wheel.dot = Circle(wheel.hub, 12, "OVERLAY")
    wheel.dot:SetVertexColor(unpack(PALETTE.accent))
end

local function PaintWheel()
    for i, f in ipairs(wheel.items) do
        local on = i == ws.pick
        f.disc:SetVertexColor(on and 1 or 0.08, on and 0.55 or 0.08, on and 0 or 0.1, on and 0.9 or 0.92)
        f:SetScale(on and 1.2 or 1)
        f.label:SetTextColor(on and 1 or 0.75, on and 0.82 or 0.75, on and 0 or 0.75)
    end
    local it = ws.pick and ITEMS[ws.pick]
    wheel.name:SetText(it and it.name or "")
    wheel.hint:SetText(it and ("release " .. ns.Glyph("PADBACK")) or (ns.Glyph("PADRSTICK") .. " to pick"))
    wheel:SetAlpha(ws.active and 1 or 0.45)
end

local function WheelUpdate(_, elapsed)
    if not ws.held then return end
    ws.t = ws.t + elapsed
    local x, y = Stick()
    if x * x + y * y > 0.25 then
        -- springing back to center keeps the last pick
        ws.pick = math.floor(Angle(x, y) / (360 / #ITEMS) + 0.5) % #ITEMS + 1
        ws.active = true
    end
    local show = ws.active or (ws.t > 0.3 and not ws.used)
    if show ~= wheel:IsShown() then wheel:SetShown(show) end
    if show then
        PaintWheel()
        PointDot(wheel.dot, wheel.hub, x, y, 60)
    end
end

local function OpenItem(it)
    -- PanelShown in JarStick.lua turns the cursor on for whatever opens now
    ns.wheelOpening = true
    -- if it.fn then it.fn() else RunBinding(it.cmd) end
    it.fn()
    ns.wheelOpening = nil
end

local driverFrame = CreateFrame("Frame")

-- the list menu in Menus.lua uses the same items
ns.MenuItems = ITEMS
ns.OpenMenuItem = OpenItem

-- tap Select = the menu (Menus.lua). holding it still pages the face buttons and zooms,
-- so a hold that pressed a slot or a trigger doesnt count as a tap. the wheel is retired
local TAP = 0.35

-- hold select 2s with nothing else pressed: chat windows off / on.
-- only what was up comes back, and blizzards own Show calls get undone while its off
local CHAT_HOLD = 2
local chatHidden, chatShown, chatHooked = false, {}, {}

local function ChatParts()
    local list = {}
    local function Add(f) if f then list[#list + 1] = f end end
    Add(GeneralDockManager)
    Add(ChatFrameMenuButton)
    Add(ChatFrameChannelButton)
    Add(QuickJoinToastButton)
    for i = 1, NUM_CHAT_WINDOWS do
        Add(_G["ChatFrame" .. i])
        Add(_G["ChatFrame" .. i .. "Tab"])
    end
    return list
end

local function ToggleChat()
    chatHidden = not chatHidden
    for _, f in ipairs(ChatParts()) do
        if chatHidden then
            chatShown[f] = f:IsShown()
            if not chatHooked[f] then
                chatHooked[f] = true
                f:HookScript("OnShow", function(self) if chatHidden then self:Hide() end end)
            end
            f:Hide()
        elseif chatShown[f] then
            f:Show()
        end
    end
    if not chatHidden then wipe(chatShown) end
    -- the quest list goes minimized while chat is away
    if jf.SetChatHidden then jf.SetChatHidden(chatHidden) end
end
ns.ToggleChat = ToggleChat
ns.ChatHidden = function() return chatHidden end

-- select + Y: what the chat windows show. talk only, loot / system / xp always come through,
-- and whispers always show. a message filter, so your chat tabs themselves never change
local CHAT_FILTERS = {
    { name = "All chat" },
    { name = "Group chat", keep = { GUILD = true, OFFICER = true, PARTY = true, PARTY_LEADER = true, RAID = true,
        RAID_LEADER = true, RAID_WARNING = true, INSTANCE_CHAT = true, INSTANCE_CHAT_LEADER = true } },
    { name = "Guild chat", keep = { GUILD = true, OFFICER = true } },
    { name = "Tells only", keep = {} },
}
local TALK = { "SAY", "YELL", "EMOTE", "TEXT_EMOTE", "CHANNEL", "COMMUNITIES_CHANNEL", "GUILD", "OFFICER",
    "PARTY", "PARTY_LEADER", "RAID", "RAID_LEADER", "RAID_WARNING", "INSTANCE_CHAT", "INSTANCE_CHAT_LEADER",
    "MONSTER_SAY", "MONSTER_YELL", "MONSTER_EMOTE", "MONSTER_PARTY" }

local function ChatFilter(_, event)
    local f = CHAT_FILTERS[ns.db.chatFilter or 1]
    if not f or not f.keep then return false end
    return not f.keep[event:sub(10)]
end
for _, e in ipairs(TALK) do
    ChatFrameUtil.AddMessageEventFilter("CHAT_MSG_" .. e, ChatFilter)
end

ns.ChatFilterName = function()
    local f = CHAT_FILTERS[ns.db.chatFilter or 1]
    return f and f.name or ""
end

ns.CycleChatFilter = function()
    ns.db.chatFilter = (ns.db.chatFilter or 1) % #CHAT_FILTERS + 1
    ns.Print("chat: " .. ns.ChatFilterName())
end

-- ns.WheelSelect = function(down)
--     if not wheel then BuildWheel() end
--     if down and ns.BookShown and ns.BookShown() then return end
--     if down then
--         ws.pick, ws.active, ws.used, ws.held, ws.t = nil, false, false, true, 0
--         driverFrame:SetScript("OnUpdate", WheelUpdate)
--         SetCapture("wheel", true)
--         return
--     end
--     ws.held = false
--     driverFrame:SetScript("OnUpdate", nil)
--     SetCapture("wheel", false)
--     wheel:Hide()
--     local it = ws.active and ws.pick and ITEMS[ws.pick]
--     if it then OpenItem(it) end
-- end
ns.WheelSelect = function(down)
    -- with the book up, select is just the page you are placing on
    if down and ns.BookShown and ns.BookShown() then return end
    if down then
        ws.used, ws.held, ws.t = false, true, GetTime()
        driverFrame:SetScript("OnUpdate", function()
            if IsShiftKeyDown() or IsControlKeyDown() then ws.used = true end
            -- chat is select + X now, no more holding
            -- if not ws.used and GetTime() - ws.t >= CHAT_HOLD then
            --     ws.used = true
            --     ToggleChat()
            -- end
        end)
        return
    end
    if not ws.held then return end
    ws.held = false
    driverFrame:SetScript("OnUpdate", nil)
    if not ws.used and GetTime() - ws.t < TAP and ns.ToggleSelMenu then ns.ToggleSelMenu() end
end

-- start or a slot press while select is down: not a tap
local function WheelCancel()
    if ws.held then
        ws.active, ws.pick, ws.used = false, nil, true
        if wheel then wheel:Hide() end
    end
end

ns.SelectUsed = WheelCancel

-- JarStickSelect binds start to this while select is down
local cancelBtn = CreateFrame("Button", "JarStickWheelCancel", UIParent)
cancelBtn:RegisterForClicks("AnyDown")
cancelBtn:SetScript("OnClick", WheelCancel)

-- R1 layer --------------------------------------------------------------------------
-- tap R1 = target friend. held: dpad targets party 2-5, L1 targets yourself.
-- R1 is a plain binding, blizzards alt emulation kept dropping out on it

local ctl

local function BuildR1()
    if ctl then return end
    ctl = CreateFrame("Frame", "JarStickR1Ctl", UIParent, "SecureHandlerStateTemplate")

    -- the button name is the unit
    local pick = CreateFrame("Button", "JarStickR1Pick", UIParent, "SecureActionButtonTemplate")
    pick:RegisterForClicks("AnyDown")
    pick:SetAttribute("type", "target")
    pick:SetAttribute("useOnKeyDown", true)
    SecureHandlerWrapScript(pick, "OnClick", ctl, [[
        owner:SetAttribute("r1used", 1)
        self:SetAttribute("unit", button)
        return "LeftButton"
    ]])

    -- up: back to normal, and /targetfriend if nothing got used while it was held
    local r1 = CreateFrame("Button", "JarStickR1", UIParent, "SecureActionButtonTemplate")
    r1:RegisterForClicks("AnyDown", "AnyUp")
    r1:SetAttribute("type", "macro")
    r1:SetAttribute("macrotext", "/targetfriend")
    r1:SetAttribute("useOnKeyDown", false)
    SecureHandlerWrapScript(r1, "OnClick", ctl, [[
        if down then
            owner:SetAttribute("r1used", 0)
            -- plain keys only, L2/R2 + dpad keep switching bars
            self:SetBindingClick(true, "PADDUP", "JarStickR1Pick", "party1")
            self:SetBindingClick(true, "PADDRIGHT", "JarStickR1Pick", "party2")
            self:SetBindingClick(true, "PADDLEFT", "JarStickR1Pick", "party3")
            self:SetBindingClick(true, "PADDDOWN", "JarStickR1Pick", "party4")
            self:SetBindingClick(true, "PADLSHOULDER", "JarStickR1Pick", "player")
            owner:SetAttribute("held", 1)
            return false
        end
        self:ClearBindings()
        owner:SetAttribute("held", 0)
        if owner:GetAttribute("r1used") == 1 then return false end
    ]])

    ctl:HookScript("OnAttributeChanged", function(_, name, value)
        if name ~= "held" then return end
        if ns.debug or ns.padWatch then ns.Log("R1 " .. (value == 1 and "down" or "up")) end
        -- used to wait 0.4s so taps didnt flash the labels, too slow
        ns.r1Layer = value == 1
        if ns.UpdateOverlay then ns.UpdateOverlay() end
    end)
    pick:HookScript("OnClick", function(self)
        if ns.debug or ns.padWatch then ns.Log("R1 pick " .. tostring(self:GetAttribute("unit"))) end
    end)
end
ns.InitR1 = BuildR1

-- init ----------------------------------------------------------------------------

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    -- a slot pressed while select is held means you are using the page, no wheel
    for _, b in ipairs(ns.buttons or {}) do
        b:HookScript("OnClick", function()
            if ws.held then WheelCancel() end
        end)
    end
end)

end
