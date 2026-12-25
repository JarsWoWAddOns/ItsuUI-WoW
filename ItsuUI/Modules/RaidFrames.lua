-- Itsu:UI: raid frames, started from JarsRaid
-- a secure group header owns the roster so people joining mid fight still get a frame.
-- auras are AuraContainers, the 4 middle slots match exact spell IDs (renewing mist etc)

local _, ns = ...

ns.RegisterModule("raid", "Raid Frames", function()

-- local GROUP = "Unit Frames"
local GROUP = "Raid Frames"
local FLAT = "Interface\\Buttons\\WHITE8X8"
local MAX_ICONS = 10
local issecret = issecretvalue

local DEFAULTS = {
    width = 90,
    height = 32,
    border = 6,
    names = true,
    classColors = true,
    roleIcon = true,
    itsuTexture = false,
    nameSpot = "MIDDLE",    -- TOP, MIDDLE, BOTTOM
    nameJustify = "CENTER",
    nameLimit = false,
    nameLetters = 4,
    nameSize = 10,
    nameOutline = "",
    pct = true,
    pctSize = 10,
    pctOutline = false,
    perRow = 5,
    padding = 4,
    fill = "rows",       -- rows or cols
    sortBy = "ROLE",     -- ROLE, CLASS, GROUP, NAME
    byName = true,
    useInParty = true,
    hideBlizzard = true,
    threat = false,
    rangeFade = true,
    rangeAlpha = 30,
    hotSize = 14,
    -- hotSpacing = 30,
    hotSpacing = 4,
    boss = false,
    bossAttach = "LEFT",
    bossWidth = 90,
    bossHeight = 32,
    bossCount = 5,
    mine = false,
    pos = { point = "CENTER", x = 0, y = 100 },
    slots = {
        { on = true,  pos = "BOTTOM_RIGHT", count = 6, filter = "HELPFUL|RAID",   size = 14 },
        { on = true,  pos = "BOTTOM_LEFT",  count = 3, filter = "HARMFUL|RAID",   size = 14 },
        { on = false, pos = "TOP_RIGHT",    count = 4, filter = "HELPFUL|PLAYER", size = 12 },
        { on = false, pos = "TOP_LEFT",     count = 4, filter = "HELPFUL",        size = 12 },
        { on = false, pos = "CENTER",       count = 3, filter = "HARMFUL|RAID",   size = 12 },
    },
    mySlots = {
        { on = true,  pos = "BOTTOM_RIGHT", count = 4, filter = "HELPFUL|PLAYER", size = 14 },
        { on = false, pos = "BOTTOM_LEFT",  count = 3, filter = "HARMFUL|RAID",   size = 14 },
        { on = false, pos = "TOP_RIGHT",    count = 3, filter = "HELPFUL",        size = 12 },
        { on = false, pos = "TOP_LEFT",     count = 3, filter = "HELPFUL",        size = 12 },
        { on = false, pos = "CENTER",       count = 3, filter = "HARMFUL|RAID",   size = 12 },
    },
}

local function Fill(dst, src)
    for k, v in pairs(src) do
        if type(v) == "table" then
            dst[k] = dst[k] or {}
            Fill(dst[k], v)
        elseif dst[k] == nil then
            dst[k] = v
        end
    end
end

ns.db.raid = ns.db.raid or {}
local DB = ns.db.raid
-- name position used to be one corner setting, split it in two
if DB.nameAnchor then
    local v, h = DB.nameAnchor:match("^(%a+)_(%a+)$")
    DB.nameSpot, DB.nameJustify, DB.nameAnchor = v or "MIDDLE", h or "CENTER", nil
end
Fill(DB, DEFAULTS)
-- old default was 30, way past what fits so the slider looked dead
if DB.hotSpacing > 20 then DB.hotSpacing = 4 end

-- hot slots are per character, theyre class stuff anyway
ns.char.raid = ns.char.raid or {}
local CDB = ns.char.raid
CDB.hots = CDB.hots or {}
-- 2 to 6 slots, spells in the ones past the count are kept, just not shown
local MAX_HOTS = 6
CDB.hotCount = CDB.hotCount or 4
for s = 1, MAX_HOTS do
    CDB.hots[s] = CDB.hots[s] or { spells = {} }
    -- always my own casts now
    CDB.hots[s].mine = nil
end

-- unit frames asks this before drawing its own party
function ns.RaidOwnsParty()
    return DB.useInParty
end

-------------------------------------------------------------------------------
-- Spell lists for the hot slot picker. buff (aura) IDs, not cast IDs.
-- anything your class casts that leaves a buff on you or a group member. the
-- containers match these by ID even while secret, so no whitelist needed.
-- checked against the 12.1.7 game data. no procs, passives, forms, or hidden
-- auras (windfury / flametongue imbues never show)
-------------------------------------------------------------------------------
local CLASS_HOTS = {
    PRIEST = {
        { 17, "All specs" }, { 10060, "All specs" }, { 121557, "All specs" }, { 111759, "All specs" },
        { 21562, "Raid buff" }, { 19236, "Self" }, { 586, "Self" },
        { 194384, "Disc" }, { 33206, "Disc" }, { 81782, "Disc" }, { 1253593, "Disc" },
        { 1300008, "Unfolding Vision" }, { 1300009, "Unfolding Vision" }, { 1246768, "Assured Safety" },
        { 421453, "Disc, self" }, { 472433, "Disc, self" },
        { 139, "Holy" }, { 41635, "Holy" }, { 77489, "Holy" }, { 47788, "Holy" }, { 64844, "Holy" },
        { 200183, "Holy, self" }, { 453112, "Archon, self" },
        { 47585, "Shadow, self" }, { 15286, "Shadow, self" }, { 194249, "Shadow, self" },
    },
    DRUID = {
        { 774, "All specs" }, { 8936, "All specs" }, { 106898, "All specs" }, { 1126, "Raid buff" },
        { 305497, "PvP" }, { 22812, "Self" }, { 1850, "Self" }, { 252216, "Self" },
        { 155777, "Resto" }, { 33763, "Resto" }, { 48438, "Resto" }, { 102342, "Resto" }, { 29166, "Resto" },
        { 1236573, "Resto" }, { 474750, "Resto" }, { 474754, "Resto, self" }, { 132158, "Resto, self" },
        { 117679, "Resto, self" },
        { 5217, "Feral, self" }, { 102543, "Feral, self" }, { 61336, "Feral/Guardian, self" },
        { 192081, "Guardian, self" }, { 22842, "Guardian, self" }, { 50334, "Guardian, self" },
        { 102558, "Guardian, self" }, { 204066, "Guardian, self" }, { 155835, "Guardian, self" },
    },
    SHAMAN = {
        { 974, "All specs" }, { 546, "All specs" }, { 2825, "All specs" }, { 32182, "All specs" },
        { 462854, "Raid buff" }, { 192082, "Totem" }, { 383018, "Totem" }, { 383020, "Totem" },
        { 207498, "Totem" }, { 192106, "Self" }, { 108271, "Self" }, { 79206, "Self" }, { 58875, "Self" },
        { 378081, "Self" }, { 108281, "Self" }, { 443454, "Farseer, self" },
        { 61295, "Resto" }, { 383648, "Resto, self" }, { 382024, "Resto" }, { 207400, "Resto" },
        { 444490, "Resto" }, { 382022, "Resto, imbue" }, { 325174, "Resto, totem" }, { 52127, "Resto, self" }, { 73685, "Resto, self" },
        { 114052, "Resto, self" },
        { 327942, "Enhance, totem" }, { 114051, "Enhance, self" }, { 466772, "Enhance, self" },
        { 1219480, "Elemental, self" }, { 191634, "Elemental, self" }, { 210714, "Elemental, self" },
    },
    MONK = {
        { 115175, "All specs" }, { 116841, "All specs" }, { 120954, "Self" }, { 122783, "Self" },
        { 198533, "Mistweaver, statue" }, { 119611, "Mistweaver" }, { 124682, "Mistweaver" },
        { 325209, "Mistweaver" }, { 116849, "Mistweaver" }, { 450769, "Master of Harmony" },
        { 1292922, "Master of Harmony" }, { 116680, "Mistweaver, self" },
        { 322507, "Brewmaster, self" }, { 1241059, "Brewmaster, self" },
        { 125174, "Windwalker, self" }, { 1249625, "Windwalker, self" },
    },
    PALADIN = {
        { 1022, "All specs" }, { 6940, "All specs" }, { 1044, "All specs" },
        { 465, "Aura" }, { 32223, "Aura" }, { 317920, "Aura" }, { 183435, "Aura" },
        { 642, "Self" }, { 221883, "Self" }, { 31884, "Self" },
        { 53563, "Holy" }, { 156910, "Holy" }, { 200025, "Holy" }, { 1244893, "Holy" },
        { 156322, "Herald of the Sun" }, { 431381, "Herald of the Sun" }, { 200654, "Holy" },
        { 432496, "Lightsmith" }, { 432502, "Lightsmith" }, { 31821, "Holy" },
        { 210294, "Holy, self" }, { 414273, "Holy, self" }, { 216331, "Holy, self" }, { 498, "Holy, self" },
        { 204018, "Protection" }, { 31850, "Prot, self" }, { 86659, "Prot, self" }, { 389539, "Prot, self" },
        { 132403, "Prot, self" },
        { 403876, "Ret, self" }, { 184662, "Ret, self" }, { 205191, "Ret, self" }, { 231895, "Ret, self" },
    },
    EVOKER = {
        { 409895, "All specs" }, { 369459, "All specs" }, { 374227, "All specs" }, { 390386, "All specs" },
        { 381748, "Raid buff" }, { 406789, "All specs" },
        { 363916, "Self" }, { 374348, "Self" }, { 374349, "Self, HoT" }, { 370553, "Self" }, { 358267, "Self" },
        { 406732, "Self" },
        { 355941, "Preservation" }, { 376788, "Preservation, echo" }, { 363502, "Preservation" },
        { 364343, "Preservation" }, { 366155, "Preservation" }, { 367364, "Preservation, echo" },
        { 373267, "Preservation" }, { 357170, "Preservation" }, { 373862, "Preservation" },
        { 370537, "Preservation, self" },
        { 375087, "Devastation, self" },
        { 360827, "Augmentation" }, { 395152, "Augmentation" }, { 395296, "Augmentation, self" },
        { 410089, "Augmentation" }, { 413984, "Augmentation" }, { 410263, "Augmentation" },
        { 410686, "Augmentation" }, { 404977, "Augmentation, self" },
    },
    WARRIOR = {
        { 6673, "Raid buff" }, { 97463, "All specs" }, { 147833, "All specs" }, { 1244091, "Arms/Fury" },
        { 23920, "Self" }, { 18499, "Self" }, { 384100, "Self" }, { 107574, "Self" },
        { 118038, "Arms, self" }, { 1277297, "Arms, self" }, { 227847, "Arms/Fury, self" },
        { 1719, "Fury, self" }, { 184364, "Fury, self" },
        { 871, "Prot, self" }, { 12975, "Prot, self" }, { 132404, "Prot, self" }, { 190456, "Prot, self" },
    },
    DEATHKNIGHT = {
        { 145629, "All specs" }, { 48707, "Self" }, { 48792, "Self" }, { 49039, "Self" }, { 48265, "Self" },
        { 212552, "Self" },
        { 55233, "Blood, self" }, { 81256, "Blood, self" }, { 1263569, "Blood, self" },
        { 51271, "Frost, self" }, { 1249658, "Frost, self" }, { 196770, "Frost, self" },
    },
    DEMONHUNTER = {
        { 209426, "All specs" }, { 212800, "Self" }, { 162264, "Havoc, self" }, { 1217607, "Devourer, self" },
        { 203819, "Vengeance, self" }, { 187827, "Vengeance, self" },
    },
    HUNTER = {
        { 53480, "All specs" }, { 34477, "All specs" }, { 35079, "Redirecting" }, { 466904, "Marksmanship" },
        { 186265, "Self" }, { 264735, "Self" },
        { 288613, "Marksmanship, self" }, { 19574, "Beast Mastery, self" }, { 1250646, "Survival, self" },
    },
    ROGUE = {
        { 57934, "All specs" }, { 59628, "Redirecting" }, { 115834, "All specs" },
        { 5277, "Self" }, { 31224, "Self" }, { 1966, "Self" }, { 185311, "Self" }, { 11327, "Self" },
        { 13750, "Outlaw, self" }, { 121471, "Subtlety, self" }, { 185313, "Subtlety, self" },
        { 2823, "Poison" }, { 8679, "Poison" }, { 315584, "Poison" }, { 381664, "Poison" },
        { 3408, "Poison" }, { 5761, "Poison" }, { 381637, "Poison" },
    },
    MAGE = {
        { 1459, "Raid buff" }, { 80353, "All specs" }, { 414664, "All specs" },
        { 45438, "Self" }, { 414658, "Self" }, { 342246, "Self" }, { 55342, "Self" }, { 110960, "Self" },
        { 235450, "Arcane, self" }, { 365362, "Arcane, self" }, { 235313, "Fire, self" }, { 190319, "Fire, self" },
        { 11426, "Frost, self" },
    },
    WARLOCK = {
        { 20707, "All specs" }, { 104773, "Self" }, { 108416, "Self" }, { 111400, "Self" },
    },
}

local function SpellLabel(id, tag)
    local name = C_Spell.GetSpellName(id) or ("Spell " .. id)
    return tag and (name .. "  (" .. tag .. ")") or name
end

-- just this class, nothing else can be tracked in combat
local function PickList()
    local _, cls = UnitClass("player")
    local list = {}
    for _, e in ipairs(CLASS_HOTS[cls] or {}) do
        -- skip IDs the game doesnt know, a patch can pull a spell
        if C_Spell.GetSpellName(e[1]) then
            list[#list + 1] = { id = e[1], name = SpellLabel(e[1], e[2]) }
        end
    end
    return list
end

-- drop anything saved that isnt on the list anymore (shared buffs, typed in IDs)
do
    local ok = {}
    for _, e in ipairs(PickList()) do ok[e.id] = true end
    for s = 1, MAX_HOTS do
        local keep = {}
        for _, id in ipairs(CDB.hots[s].spells) do
            if ok[id] then keep[#keep + 1] = id end
        end
        CDB.hots[s].spells = keep
    end
end

local function Has(list, id)
    for i, v in ipairs(list) do
        if v == id then return i end
    end
end

-------------------------------------------------------------------------------
-- Small helpers
-------------------------------------------------------------------------------
local function ClassOf(unit)
    local _, cls = UnitClass(unit)
    if issecret(cls) then return nil end
    return cls
end

local function RoleOf(unit)
    local role = UnitGroupRolesAssigned(unit)
    if issecret(role) then return "NONE" end
    return role or "NONE"
end

local function IsMe(unit)
    local r = UnitIsUnit(unit, "player")
    if issecret(r) then return unit == "player" end
    return r
end

local function AurasSecret()
    return C_Secrets and C_Secrets.ShouldAurasBeSecret()
end

-- probe once, no containers = frames without auras
local useAuras = pcall(function()
    CreateFrame("AuraContainer", nil, UIParent, "CustomAuraContainerTemplate"):Hide()
end)

local DISPEL_RGB = {
    Magic   = { 0.4, 0.7, 1.0 },
    Curse   = { 0.8, 0.2, 1.0 },
    Poison  = { 0.2, 1.0, 0.2 },
    Disease = { 0.8, 0.6, 0.0 },
}
local DISPEL_TYPES = { Magic = true, Curse = true, Poison = true, Disease = true }

local function ColorMap(alpha)
    local map = {}
    for k, c in pairs(DISPEL_RGB) do map[k] = CreateColor(c[1], c[2], c[3], alpha) end
    return map
end

-- 4 edge textures, for the frame border, threat border and dispel border
local function Edges(parent, layer)
    local e = {}
    e.top = parent:CreateTexture(nil, layer)
    e.top:SetPoint("TOPLEFT")
    e.top:SetPoint("TOPRIGHT")
    e.bottom = parent:CreateTexture(nil, layer)
    e.bottom:SetPoint("BOTTOMLEFT")
    e.bottom:SetPoint("BOTTOMRIGHT")
    e.left = parent:CreateTexture(nil, layer)
    e.left:SetPoint("TOPLEFT")
    e.left:SetPoint("BOTTOMLEFT")
    e.right = parent:CreateTexture(nil, layer)
    e.right:SetPoint("TOPRIGHT")
    e.right:SetPoint("BOTTOMRIGHT")
    return e
end

local function SizeEdges(e, bs)
    e.top:SetHeight(bs)
    e.bottom:SetHeight(bs)
    e.left:SetWidth(bs)
    e.right:SetWidth(bs)
end

local function ColorEdges(e, r, g, b, a)
    for _, t in pairs(e) do t:SetColorTexture(r, g, b, a) end
end

local function NameAnchor(fs)
    local v, h = DB.nameSpot, DB.nameJustify
    -- room for the role icon, and for the % when the name sits right on it
    local l, r = DB.roleIcon and 16 or 2, 2
    if h == "RIGHT" and v == "MIDDLE" and DB.pct then r = math.ceil(DB.pctSize * 2.8) + 4 end
    -- short names get a true center, full ones need the width
    if h == "CENTER" and DB.nameLimit then r = l end
    local p = v == "MIDDLE" and "" or v
    local y = v == "TOP" and -2 or v == "BOTTOM" and 2 or 0
    fs:ClearAllPoints()
    fs:SetPoint(p .. "LEFT", l, y)
    fs:SetPoint(p .. "RIGHT", -r, y)
    fs:SetJustifyH(h)
    fs:SetJustifyV(v)
end

-- first few letters, boss names stay whole
local function SetName(f, name)
    local n = DB.nameLimit and f.kind ~= "boss" and DB.nameLetters
    if not n then
        f.name:SetText(name)
    elseif issecret(name) then
        -- cant cut a secret in lua, the format can
        f.name:SetFormattedText("%." .. n .. "s", name)
    else
        -- by letter not byte, accents are 2+ bytes
        f.name:SetText(name and name:match("^" .. ("[%z\1-\127\194-\244][\128-\191]*"):rep(n)) or name)
    end
end

-- hotCount icons spread evenly across the middle, gap squeezes down if they dont fit
-- local function HotSpot(s)
--     local size, gap = DB.hotSize, DB.hotSpacing
--     if 4 * size + 3 * gap > DB.width then gap = math.max(0, (DB.width - 4 * size) / 3) end
--     local total = 4 * size + 3 * gap
--     return size, -total / 2 + size / 2 + (s - 1) * (size + gap)
-- end
local function HotSpot(s)
    local n, size, gap = CDB.hotCount, DB.hotSize, DB.hotSpacing
    if n * size + (n - 1) * gap > DB.width then gap = math.max(0, (DB.width - n * size) / (n - 1)) end
    local total = n * size + (n - 1) * gap
    return size, -total / 2 + size / 2 + (s - 1) * (size + gap)
end

local function PlaceHot(f, s, region)
    local size, x = HotSpot(s)
    region:SetSize(size, size)
    region:ClearAllPoints()
    region:SetPoint("CENTER", f, "CENTER", x, 0)
end

-- local function HotFilter(s)
--     return CDB.hots[s].mine and "HELPFUL|PLAYER" or "HELPFUL"
-- end
local function HotFilter()
    return "HELPFUL|PLAYER"
end

local function HotSet(s)
    local set = {}
    for _, id in ipairs(CDB.hots[s].spells) do set[id] = true end
    return set
end

local function HotOn(s)
    return s <= CDB.hotCount and #CDB.hots[s].spells > 0
end

-------------------------------------------------------------------------------
-- Aura containers. buttons only get styled in initializeFrame, blizz locks them
-- while auras are secret
-------------------------------------------------------------------------------
-- anchor, x, y, flow anchor, grow x, grow y
local BOX_ANCHORS = {
    CENTER       = { "CENTER",       0,  0, "TOPLEFT",      1, -1 },
    TOP_LEFT     = { "TOPLEFT",      2, -2, "TOPLEFT",      1, -1 },
    TOP_RIGHT    = { "TOPRIGHT",    -2, -2, "TOPRIGHT",    -1, -1 },
    BOTTOM_LEFT  = { "BOTTOMLEFT",   2,  2, "BOTTOMLEFT",   1,  1 },
    BOTTOM_RIGHT = { "BOTTOMRIGHT", -2,  2, "BOTTOMRIGHT", -1,  1 },
}

local function PlaceBox(f, box, pos)
    local a = BOX_ANCHORS[pos] or BOX_ANCHORS.BOTTOM_RIGHT
    box:ClearAllPoints()
    box:SetPoint(a[1], f, a[1], a[2], a[3])
    box:SetFlowLayoutAnchorPoint(a[4])
    box:SetFlowLayoutGrowthDirection(a[5], a[6])
end

local function SortFor(filter)
    if filter:find("HARMFUL") then return AuraContainerSortMethod.UnitFrameDebuff end
    return AuraContainerSortMethod.Default
end

local function StyleIcon(btn, size)
    btn:SetSize(size, size)
    btn:EnableMouse(false)
    local bg = btn:CreateTexture(nil, "BACKGROUND")
    bg:SetAllPoints()
    bg:SetColorTexture(0, 0, 0, 0.8)
    local icon = btn:CreateTexture(nil, "ARTWORK")
    icon:SetAllPoints()
    icon:SetTexCoord(0.1, 0.9, 0.1, 0.9)
    btn:SetIcon(icon)
    local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
    cd:SetAllPoints()
    cd:SetDrawEdge(false)
    cd:SetHideCountdownNumbers(true)
    cd:SetReverse(true)
    btn:SetDurationCooldown(cd)
    -- count above the swipe
    local top = CreateFrame("Frame", nil, btn)
    top:SetAllPoints()
    top:SetFrameLevel(cd:GetFrameLevel() + 1)
    local count = top:CreateFontString(nil, "OVERLAY")
    count:SetPoint("BOTTOMRIGHT", 1, 0)
    count:SetFont(ns.GetFont(), 8, "OUTLINE")
    btn:SetApplicationCount(count, {})
end

local BORDER_COLORS

-- frame sized, the edges (and a faint glow) take the debuff type color.
-- types not in our map (bleed, none) keep blizzards color at full alpha, that was
-- the whole frame going solid red / green. the glow's own alpha caps it now
local function StyleBorder(f, btn, glow)
    BORDER_COLORS = BORDER_COLORS or ColorMap(1)
    local style = Enum.CustomAuraButtonDispelTypeTextureStyle.PreserveAsset
    btn:SetAllPoints(f)
    btn:EnableMouse(false)
    local e = Edges(btn, "OVERLAY")
    SizeEdges(e, DB.border)
    f.dispelEdges[#f.dispelEdges + 1] = e
    for _, t in pairs(e) do
        t:SetColorTexture(1, 1, 1, 1)
        btn:AddDispelTypeTexture(t, { style = style, showWhenHarmful = true, customDispelColorMap = BORDER_COLORS })
    end
    if glow then
        btn:SetFrameLevel(btn:GetFrameLevel() + 1)
        -- local tex = btn:CreateTexture(nil, "ARTWORK")
        -- tex:SetAlpha(0.15)
        -- the container sets the texture's own alpha from the color map, so 0.15 on the
        -- texture got stomped and the frame went solid. the holder's alpha sticks
        local holder = CreateFrame("Frame", nil, btn)
        holder:SetAllPoints()
        holder:SetAlpha(0.15)
        local tex = holder:CreateTexture(nil, "ARTWORK")
        tex:SetAllPoints()
        tex:SetColorTexture(1, 1, 1, 1)
        btn:AddDispelTypeTexture(tex, { style = style, showWhenHarmful = true, customDispelColorMap = BORDER_COLORS })
    end
end

local function NewBox(f, level)
    local box = CreateFrame("AuraContainer", nil, f, "CustomAuraContainerTemplate")
    box:SetFrameLevel(f:GetFrameLevel() + level)
    return box
end

local function SlotList(f)
    return f.mine and DB.mySlots or DB.slots
end

-- only re-push config when something changed, its all secure-ish container calls
local function Sig(f)
    local t = { tostring(f.mine), DB.width, DB.border, DB.hotSize, DB.hotSpacing, CDB.hotCount }
    for _, c in ipairs(SlotList(f)) do
        t[#t + 1] = table.concat({ tostring(c.on), c.pos, c.count, c.filter, c.size }, ",")
    end
    for s = 1, MAX_HOTS do
        t[#t + 1] = table.concat(CDB.hots[s].spells, ",")
    end
    return table.concat(t, ";")
end

local function BuildAuras(f, boss)
    f.dispelEdges = {}
    f.boxes = {}
    for s, c in ipairs(DB.slots) do
        local box = NewBox(f, 14)
        box:AddAuraGroup("slot", c.filter, {
            maxFrameCount = math.min(c.count, MAX_ICONS),
            sortMethod = SortFor(c.filter),
            layout = { elementSpacing = 2 },
            -- read live, buttons get made whenever a new aura needs one
            initializeFrame = function(btn) StyleIcon(btn, SlotList(f)[s].size) end,
        })
        PlaceBox(f, box, c.pos)
        box:SetEnabled(c.on)
        f.boxes[s] = box
    end

    -- single aura stuff: debuff border + hot slots
    local sb = NewBox(f, 11)
    sb:SetAllPoints()
    f.slotBox = sb
    local debuffSort = AuraContainerSortMethod.UnitFrameDebuff
    sb:AddAuraSlot("anydebuff", "HARMFUL", {
        candidateFilters = { includeDispelTypes = DISPEL_TYPES },
        sortMethod = debuffSort,
        initializeFrame = function(btn) StyleBorder(f, btn, false) end,
    })
    sb:AddAuraSlot("dispel", "HARMFUL|RAID_PLAYER_DISPELLABLE", {
        sortMethod = debuffSort,
        initializeFrame = function(btn) StyleBorder(f, btn, true) end,
    })

    if boss then return end
    f.hots = {}
    for s = 1, MAX_HOTS do
        f.hots[s] = sb:AddAuraSlot("hot" .. s, HotFilter(), {
            candidateFilters = { includeSpellIDs = HotSet(s) },
            initializeFrame = function(btn)
                StyleIcon(btn, DB.hotSize)
                PlaceHot(f, s, btn)
            end,
        })
        sb:SetAuraSlotEnabled("hot" .. s, HotOn(s))
    end
    f.sig = Sig(f)
end

local function ApplyAuras(f)
    if not f.boxes then return end
    local sig = Sig(f)
    if f.sig == sig then return end
    f.sig = sig
    for s, c in ipairs(SlotList(f)) do
        local box = f.boxes[s]
        box:SetAuraGroupFilterString("slot", c.filter)
        box:SetAuraGroupMaxFrameCount("slot", math.min(c.count, MAX_ICONS))
        box:SetAuraGroupSortMethod("slot", SortFor(c.filter), AuraContainerSortDirection.Normal)
        for i = 1, box:GetAuraGroupFrameCount("slot") do
            box:GetAuraGroupFrame("slot", i):SetSize(c.size, c.size)
        end
        box:SetAuraGroupLayout("slot", { elementSpacing = 2, elementWidth = c.size, elementHeight = c.size })
        PlaceBox(f, box, c.pos)
        box:SetEnabled(c.on)
    end
    for _, e in ipairs(f.dispelEdges) do SizeEdges(e, DB.border) end
    if not f.hots then return end
    for s = 1, MAX_HOTS do
        local key = "hot" .. s
        f.slotBox:SetAuraSlotFilterString(key, HotFilter())
        f.slotBox:SetAuraSlotCandidateFilters(key, { includeSpellIDs = HotSet(s) })
        f.slotBox:SetAuraSlotEnabled(key, HotOn(s))
        PlaceHot(f, s, f.hots[s])
    end
end

local function SetBoxUnit(f, unit)
    if not f.boxes then return end
    for _, box in ipairs(f.boxes) do box:SetUnit(unit) end
    f.slotBox:SetUnit(unit)
end

local function UpdateBoxes(f)
    if not f.boxes then return end
    for _, box in ipairs(f.boxes) do box:UpdateAllAuras() end
    f.slotBox:UpdateAllAuras()
end

-------------------------------------------------------------------------------
-- Frame look + contents. fine in combat, nothing secure in here
-------------------------------------------------------------------------------
local buttons, bossFrames, tests = {}, {}, {}

local function Color(f, cls)
    local c = DB.classColors and cls and RAID_CLASS_COLORS[cls]
    if c then
        f.hp:SetStatusBarColor(c.r, c.g, c.b)
    else
        f.hp:SetStatusBarColor(0, 1, 0)
    end
end

local ROLE_COORDS = {
    TANK    = { 0, 19 / 64, 22 / 64, 41 / 64 },
    HEALER  = { 20 / 64, 39 / 64, 1 / 64, 20 / 64 },
    DAMAGER = { 20 / 64, 39 / 64, 22 / 64, 41 / 64 },
}

local function Role(f, role)
    local c = DB.roleIcon and ROLE_COORDS[role]
    if c then f.role:SetTexCoord(c[1], c[2], c[3], c[4]) end
    f.role:SetShown(c and true or false)
end

local function Threat(f)
    local lvl = DB.threat and f.unit and UnitThreatSituation(f.unit)
    if issecret(lvl) then lvl = nil end
    f.threat:SetShown((lvl or 0) >= 3)
end

local function Health(f)
    local unit = f.unit
    f.hp:SetMinMaxValues(0, UnitHealthMax(unit))
    f.hp:SetValue(UnitHealth(unit))
    f.pct:SetFormattedText("%.0f%%", UnitHealthPercent(unit, false, CurveConstants.ScaleTo100))
end

local function Refresh(f)
    local unit = f.unit
    if not unit or not UnitExists(unit) then return end
    -- f.name:SetText(UnitName(unit))
    SetName(f, (UnitName(unit)))
    Health(f)
    Color(f, ClassOf(unit))
    Role(f, RoleOf(unit))
    Threat(f)
end

local function Style(f)
    local bs = DB.border
    SizeEdges(f.border, bs)
    SizeEdges(f.threat.edges, bs)
    f.hp:ClearAllPoints()
    f.hp:SetPoint("TOPLEFT", bs, -bs)
    f.hp:SetPoint("BOTTOMRIGHT", -bs, bs)
    f.hp:SetStatusBarTexture(DB.itsuTexture and ns.GetTexture() or FLAT)
    local font = ns.GetFont()
    f.name:SetFont(font, DB.nameSize, DB.nameOutline)
    f.pct:SetFont(font, DB.pctSize, DB.pctOutline and "OUTLINE" or "")
    NameAnchor(f.name)
    f.name:SetShown(DB.names)
    f.pct:SetShown(DB.pct)
end

local UNIT_EVENTS = { "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_CONNECTION", "UNIT_NAME_UPDATE", "UNIT_THREAT_SITUATION_UPDATE" }

-- events go to a plain helper frame, the button itself is protected
local function OnUnitEvent(ev, event)
    local f = ev.owner
    if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" then
        Health(f)
    elseif event == "UNIT_THREAT_SITUATION_UPDATE" then
        Threat(f)
    else
        Refresh(f)
    end
end

local function WatchUnit(f, unit)
    f.ev:UnregisterAllEvents()
    if not unit then return end
    for _, e in ipairs(UNIT_EVENTS) do f.ev:RegisterUnitEvent(e, unit) end
end

-- kind: raid, boss or test
local function Decorate(f, kind)
    f.kind = kind
    f.bg = f:CreateTexture(nil, "BACKGROUND")
    f.bg:SetAllPoints()
    f.bg:SetColorTexture(0.1, 0.1, 0.1, 0.9)
    f.border = Edges(f, "BORDER")
    ColorEdges(f.border, 0, 0, 0, 1)

    f.hp = CreateFrame("StatusBar", nil, f)
    f.hp:SetFrameLevel(f:GetFrameLevel() + 1)
    f.hp:SetMinMaxValues(0, 100)
    f.hp:SetValue(100)
    f.hp.bg = f.hp:CreateTexture(nil, "BACKGROUND")
    f.hp.bg:SetAllPoints()
    f.hp.bg:SetColorTexture(0.2, 0.2, 0.2, 0.8)

    f.name = f.hp:CreateFontString(nil, "OVERLAY")
    f.name:SetWordWrap(false)
    f.name:SetTextColor(1, 1, 1)
    f.pct = f.hp:CreateFontString(nil, "OVERLAY")
    f.pct:SetPoint("RIGHT", -2, 0)
    f.pct:SetJustifyH("RIGHT")
    f.pct:SetTextColor(1, 1, 1)

    -- was on the button under the health bar, so the bar covered it
    -- f.roleIcon = frame:CreateTexture(nil, "ARTWORK")
    f.role = f.hp:CreateTexture(nil, "OVERLAY")
    f.role:SetSize(14, 14)
    f.role:SetPoint("LEFT", 2, 0)
    f.role:SetTexture("Interface\\LFGFrame\\UI-LFG-ICON-PORTRAITROLES")
    f.role:Hide()

    -- threat sits above the dispel borders so it wins
    f.threat = CreateFrame("Frame", nil, f)
    f.threat:SetAllPoints()
    f.threat:SetFrameLevel(f:GetFrameLevel() + 15)
    f.threat.edges = Edges(f.threat, "OVERLAY")
    ColorEdges(f.threat.edges, 1, 0.05, 0.05, 1)
    f.threat:Hide()

    if kind == "test" then
        f.fake = {}
        for s = 1, MAX_HOTS do
            local t = f.hp:CreateTexture(nil, "OVERLAY", nil, 2)
            t:SetTexCoord(0.1, 0.9, 0.1, 0.9)
            t:Hide()
            f.fake[s] = t
        end
    else
        f.ev = CreateFrame("Frame")
        f.ev.owner = f
        f.ev:SetScript("OnEvent", OnUnitEvent)
        if useAuras then BuildAuras(f, kind == "boss") end
    end
    Style(f)
end

-------------------------------------------------------------------------------
-- Aura config queue: out of combat and only while auras arent secret
-------------------------------------------------------------------------------
local aurasPending = false

local function ApplyAllAuras()
    for _, f in ipairs(buttons) do ApplyAuras(f) end
    for _, f in ipairs(bossFrames) do ApplyAuras(f) end
end

local function TryAuras()
    if not aurasPending or InCombatLockdown() or AurasSecret() then return end
    aurasPending = false
    ApplyAllAuras()
end

local function QueueAuras()
    aurasPending = true
    TryAuras()
end

local function Mine(f)
    return (DB.mine and f.unit and IsMe(f.unit)) and true or false
end

-- header moved a unit onto this button, can happen mid fight
local function OnUnitChanged(f, name, unit)
    if name ~= "unit" or unit == f.unit then return end
    f.unit = unit
    WatchUnit(f, unit)
    SetBoxUnit(f, unit or "none")
    Refresh(f)
    local mine = Mine(f)
    if mine ~= f.mine then
        f.mine = mine
        QueueAuras()
    end
end

-------------------------------------------------------------------------------
-- Container + header
-------------------------------------------------------------------------------
local container = CreateFrame("Frame", "ItsuUIRaid", UIParent)
container:SetMovable(true)
container:SetClampedToScreen(true)
container:SetScript("OnDragStop", function(self)
    self:StopMovingOrSizing()
    local x, y = self:GetLeft(), self:GetTop() - UIParent:GetTop()
    self:ClearAllPoints()
    self:SetPoint("TOPLEFT", UIParent, "TOPLEFT", x, y)
    DB.pos = { point = "TOPLEFT", x = x, y = y }
end)

local header = CreateFrame("Frame", "ItsuUIRaidHeader", container, "SecureGroupHeaderTemplate")
header:SetPoint("TOPLEFT", container, "TOPLEFT")
header:SetAttribute("template", "SecureUnitButtonTemplate")
header:SetAttribute("initialConfigFunction", [[
    local header = self:GetParent()
    self:SetWidth(header:GetAttribute("itsu-w"))
    self:SetHeight(header:GetAttribute("itsu-h"))
    self:SetAttribute("*type1", "target")
    self:SetAttribute("*type2", "togglemenu")
    header:CallMethod("InitChild", self:GetName())
]])

function header:InitChild(name)
    local f = _G[name]
    if not InCombatLockdown() then f:RegisterForClicks("AnyUp") end
    Decorate(f, "raid")
    f:HookScript("OnAttributeChanged", OnUnitChanged)
    buttons[#buttons + 1] = f
end

local SORTS = {
    ROLE  = { "ASSIGNEDROLE", "TANK,HEALER,DAMAGER,NONE" },
    CLASS = { "CLASS", "WARRIOR,DEATHKNIGHT,PALADIN,MONK,PRIEST,SHAMAN,DRUID,ROGUE,MAGE,WARLOCK,HUNTER,DEMONHUNTER,EVOKER" },
    GROUP = { "GROUP", "1,2,3,4,5,6,7,8" },
}

local testN

local function DoLayout()
    local w, h, pad, per = DB.width, DB.height, DB.padding, DB.perRow
    container:ClearAllPoints()
    container:SetPoint(DB.pos.point, UIParent, DB.pos.point, DB.pos.x, DB.pos.y)
    container:SetSize(w, h)
    for _, f in ipairs(buttons) do f:SetSize(w, h) end

    header:SetAttribute("_ignore", "attributeChanges")
    -- no leading _ on these, restricted code gets nil for those
    header:SetAttribute("itsu-w", w)
    header:SetAttribute("itsu-h", h)
    header:SetAttribute("showRaid", true)
    header:SetAttribute("showParty", DB.useInParty)
    header:SetAttribute("showPlayer", DB.useInParty)
    if DB.fill == "rows" then
        header:SetAttribute("point", "LEFT")
        header:SetAttribute("xOffset", pad)
        header:SetAttribute("yOffset", 0)
        header:SetAttribute("columnAnchorPoint", "TOP")
    else
        header:SetAttribute("point", "TOP")
        header:SetAttribute("xOffset", 0)
        header:SetAttribute("yOffset", -pad)
        header:SetAttribute("columnAnchorPoint", "LEFT")
    end
    header:SetAttribute("columnSpacing", pad)
    header:SetAttribute("maxColumns", math.ceil(40 / per))
    local sort = SORTS[DB.sortBy]
    header:SetAttribute("groupBy", sort and sort[1] or nil)
    header:SetAttribute("groupingOrder", sort and sort[2] or nil)
    header:SetAttribute("sortMethod", (DB.sortBy == "NAME" or DB.byName) and "NAME" or "INDEX")
    header:SetAttribute("_ignore", nil)
    -- last one kicks the header update
    header:SetAttribute("unitsPerColumn", per)
    header:SetShown(not testN)
end

local function Layout()
    ns.RunWhenSafe("raidLayout", DoLayout)
end

-- make all 40 buttons now, the header cant build new ones in combat without
-- leaving them half set up
local function PreCreate()
    header:SetAttribute("showSolo", true)
    header:SetAttribute("startingIndex", -39)
    header:Show()
    header:SetAttribute("startingIndex", 1)
    header:SetAttribute("showSolo", false)
end

-------------------------------------------------------------------------------
-- Boss frames: fixed boss1-5, unit watch shows them when bosses show up
-------------------------------------------------------------------------------
local bossBox = CreateFrame("Frame", nil, UIParent)

local function NewBoss(i)
    local f = CreateFrame("Button", "ItsuUIRaidBoss" .. i, bossBox, "SecureUnitButtonTemplate")
    f:RegisterForClicks("AnyUp")
    f:SetAttribute("*type1", "target")
    f:SetAttribute("*type2", "togglemenu")
    f.unit = "boss" .. i
    f:SetAttribute("unit", f.unit)
    Decorate(f, "boss")
    WatchUnit(f, f.unit)
    SetBoxUnit(f, f.unit)
    f:Hide()
    return f
end

local function DoBoss()
    if not DB.boss and not bossFrames[1] then return end
    local w, h, pad, n = DB.bossWidth, DB.bossHeight, DB.padding, DB.bossCount
    bossBox:ClearAllPoints()
    bossBox:SetSize(w, n * (h + pad) - pad)
    if DB.bossAttach == "TOP" then
        bossBox:SetPoint("BOTTOMLEFT", container, "TOPLEFT", 0, pad)
    else
        bossBox:SetPoint("TOPRIGHT", container, "TOPLEFT", -pad, 0)
    end
    for i = 1, 5 do
        bossFrames[i] = bossFrames[i] or NewBoss(i)
        local f = bossFrames[i]
        f:SetSize(w, h)
        f:ClearAllPoints()
        f:SetPoint("TOPLEFT", bossBox, "TOPLEFT", 0, -(i - 1) * (h + pad))
        Style(f)
        if DB.boss and i <= n then
            RegisterUnitWatch(f)
            Refresh(f)
        else
            UnregisterUnitWatch(f)
            f:Hide()
        end
    end
    QueueAuras()
end

local function Boss()
    ns.RunWhenSafe("raidBoss", DoBoss)
end

-------------------------------------------------------------------------------
-- Test mode: plain frames in the same spots, the header steps aside
-------------------------------------------------------------------------------
local TEST_CLASSES = { "WARRIOR", "PALADIN", "HUNTER", "ROGUE", "PRIEST", "DEATHKNIGHT", "SHAMAN",
    "MAGE", "WARLOCK", "MONK", "DRUID", "DEMONHUNTER", "EVOKER" }

local function FakeFill(f, i, n)
    local cls = TEST_CLASSES[(i * 7) % #TEST_CLASSES + 1]
    local role = (i <= 2 and "TANK") or (i <= 2 + math.ceil(n / 5) and "HEALER") or "DAMAGER"
    local hp = 20 + (i * 37) % 81
    SetName(f, "Raider " .. i)
    f.hp:SetMinMaxValues(0, 100)
    f.hp:SetValue(hp)
    f.pct:SetText(hp .. "%")
    Color(f, cls)
    Role(f, role)
    for s = 1, MAX_HOTS do
        local id, t = s <= CDB.hotCount and CDB.hots[s].spells[1], f.fake[s]
        if id then
            t:SetTexture(C_Spell.GetSpellTexture(id))
            PlaceHot(f, s, t)
        end
        t:SetShown(id and true or false)
    end
end

local function DrawTests()
    local n = testN or 0
    local w, h, pad, per = DB.width, DB.height, DB.padding, DB.perRow
    for i = 1, math.max(n, #tests) do
        local f = tests[i]
        if i <= n then
            if not f then
                f = CreateFrame("Frame", nil, container)
                Decorate(f, "test")
                tests[i] = f
            end
            local col, row = (i - 1) % per, math.floor((i - 1) / per)
            if DB.fill ~= "rows" then col, row = row, col end
            f:SetSize(w, h)
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", container, "TOPLEFT", col * (w + pad), -row * (h + pad))
            Style(f)
            FakeFill(f, i, n)
            f:Show()
        elseif f then
            f:Hide()
        end
    end
end

local function Test(n)
    testN = n
    DrawTests()
    Layout()
end

-------------------------------------------------------------------------------
-- Blizzard frames. raid ones always, party only when we draw the party.
-- coming back needs a /reload
-------------------------------------------------------------------------------
local function Block(f)
    if not f then return end
    f:UnregisterAllEvents()
    f:SetRolesets("alwaysBlocked")
end

local blockedRaid, blockedParty
local function HideBlizzard()
    if not DB.hideBlizzard then return end
    ns.RunWhenSafe("raidBlizz", function()
        if not blockedRaid then
            blockedRaid = true
            Block(CompactRaidFrameManager)
            Block(CompactRaidFrameContainer)
        end
        if DB.useInParty and not blockedParty then
            blockedParty = true
            Block(CompactPartyFrame)
            for i = 1, 5 do Block(_G["CompactPartyFrameMember" .. i]) end
            if PartyFrame then
                Block(PartyFrame)
                for f in PartyFrame.PartyMemberFramePool:EnumerateActive() do Block(f) end
            end
        end
    end)
end

-------------------------------------------------------------------------------
-- Refresh paths for the config
-------------------------------------------------------------------------------
local function ForAll(fn)
    for _, f in ipairs(buttons) do fn(f) end
    for _, f in ipairs(bossFrames) do fn(f) end
end

local function Restyle()
    ForAll(Style)
    ForAll(Refresh)
    if testN then DrawTests() end
    QueueAuras()
end
ns.OnShared(Restyle)

local function Relayout()
    Layout()
    Boss()
    if testN then DrawTests() end
    QueueAuras()
end

local function PartyChanged()
    Relayout()
    HideBlizzard()
    if ns.UnitFramesSetup then ns.UnitFramesSetup() end
end

-------------------------------------------------------------------------------
-- Events
-------------------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("GROUP_ROSTER_UPDATE")
ev:RegisterEvent("PLAYER_ROLES_ASSIGNED")
ev:RegisterEvent("PLAYER_REGEN_ENABLED")
ev:RegisterEvent("ENCOUNTER_END")
ev:RegisterEvent("INSTANCE_ENCOUNTER_ENGAGE_UNIT")
ev:SetScript("OnEvent", function(_, event)
    if event == "PLAYER_LOGIN" then
        ns.RunWhenSafe("raidSetup", function()
            DoLayout()
            PreCreate()
            DoLayout()
            DoBoss()
        end)
        HideBlizzard()
        ns.AddDragTab(container, "Raid Frames")
        QueueAuras()
    elseif event == "GROUP_ROSTER_UPDATE" then
        if testN then Test(nil) end
        -- same token can be a new person now
        for _, f in ipairs(buttons) do
            if f.unit then
                Refresh(f)
                UpdateBoxes(f)
            end
        end
    elseif event == "PLAYER_ROLES_ASSIGNED" then
        ForAll(Refresh)
    elseif event == "INSTANCE_ENCOUNTER_ENGAGE_UNIT" then
        for _, f in ipairs(bossFrames) do Refresh(f) end
    elseif event == "PLAYER_REGEN_ENABLED" then
        ForAll(Threat)
        TryAuras()
    else
        TryAuras()
    end
end)

-- range fade, UnitInRange is secret so the alpha comes from the boolean
local tick = 0
ev:SetScript("OnUpdate", function(_, elapsed)
    tick = tick + elapsed
    if tick < 0.2 then return end
    tick = 0
    local out = DB.rangeAlpha / 100
    for _, f in ipairs(buttons) do
        if f.unit and f:IsShown() then
            if DB.rangeFade and not IsMe(f.unit) then
                f:SetAlphaFromBoolean(UnitInRange(f.unit), 1, out)
            else
                f:SetAlpha(1)
            end
        end
    end
end)

-------------------------------------------------------------------------------
-- Config
-------------------------------------------------------------------------------
local CORNERS = {
    { "Center", "CENTER" }, { "Top left", "TOP_LEFT" }, { "Top right", "TOP_RIGHT" },
    { "Bottom left", "BOTTOM_LEFT" }, { "Bottom right", "BOTTOM_RIGHT" },
}
local FILTERS = {
    { "Raid buffs", "HELPFUL|RAID" },
    { "My buffs", "HELPFUL|PLAYER" },
    { "My raid buffs", "HELPFUL|RAID|PLAYER" },
    { "Everyone else's buffs", "HELPFUL|!PLAYER" },
    { "All buffs", "HELPFUL" },
    { "Raid debuffs", "HARMFUL|RAID" },
    { "Debuffs from others", "HARMFUL|!PLAYER" },
    { "All debuffs", "HARMFUL" },
}

local function Label(list, value)
    for _, o in ipairs(list) do
        if o[2] == value then return o[1] end
    end
    return tostring(value)
end

local function Opt(key, after)
    return function() return DB[key] end,
        function(v)
            DB[key] = v
            after()
        end
end

local function Radios(b, list, get, set)
    return function(_, root)
        for _, o in ipairs(list) do
            root:CreateRadio(o[1], function() return get() == o[2] end, function()
                set(o[2])
                b:Refresh()
            end)
        end
    end
end

ns.RegisterPanel(45.1, "Frames", function(b)
    b:Text("Raid frames, from JarsRaid. Corner auras are on the Auras page, the 4 middle slots on HoT Slots.")

    b:Header("Position")
    b:Check("Unlock frames", function() return ns.db.general.unlocked end, function(v)
        ns.db.general.unlocked = v
        -- ns.SyncDragTabs()
        -- same as the main unlock box, prog auras recheck their loads off this
        ns.ApplyShared()
        ns.SyncDragTabs()
    end)
    b:Note("Drag the + Raid Frames tab. The frames grow right and down from there.")
    b:Buttons({
        { "Test 5", function() Test(5) end, 100 },
        { "Test 20", function() Test(20) end, 100 },
        { "Test 40", function() Test(40) end, 100 },
        { "Stop test", function() Test(nil) end, 110 },
    })

    b:Header("Layout")
    b:Slider("Width", 50, 200, 1, Opt("width", Relayout))
    b:Slider("Height", 16, 80, 1, Opt("height", Relayout))
    b:Slider("Border", 1, 10, 1, Opt("border", Restyle))
    b:Slider("Gap", 0, 20, 1, Opt("padding", Relayout))
    b:Toggle("Fill", { { "Rows", "rows" }, { "Columns", "cols" } }, Opt("fill", Relayout))
    b:Slider("Frames per row / column", 1, 40, 1, Opt("perRow", Relayout))
    b:Toggle("Sort by", { { "Role", "ROLE" }, { "Class", "CLASS" }, { "Group", "GROUP" }, { "Name", "NAME" } },
        Opt("sortBy", Relayout))
    b:Check("Then by name", Opt("byName", Relayout))

    b:Header("Look")
    b:Check("Show names", Opt("names", Restyle))
    b:Check("Class colors", Opt("classColors", Restyle))
    b:Check("Role icon", Opt("roleIcon", Restyle))
    b:Check("Use the Itsu:UI bar texture", Opt("itsuTexture", Restyle))
    b:Toggle("Name position", { { "Top", "TOP" }, { "Middle", "MIDDLE" }, { "Bottom", "BOTTOM" } }, Opt("nameSpot", Restyle))
    b:Toggle("Justify name", { { "Left", "LEFT" }, { "Center", "CENTER" }, { "Right", "RIGHT" } }, Opt("nameJustify", Restyle))
    b:Check("Limit name length", Opt("nameLimit", Restyle))
    b:Slider("Letters to show", 1, 12, 1, Opt("nameLetters", Restyle))
    b:Slider("Name size", 6, 18, 1, Opt("nameSize", Restyle))
    b:Toggle("Name outline", { { "None", "" }, { "Outline", "OUTLINE" }, { "Thick", "THICKOUTLINE" } },
        Opt("nameOutline", Restyle))
    b:Check("Show health %", Opt("pct", Restyle))
    b:Slider("Health % size", 6, 18, 1, Opt("pctSize", Restyle))
    b:Check("Outline health %", Opt("pctOutline", Restyle))

    b:Header("Behavior")
    b:Check("Use for parties too", Opt("useInParty", PartyChanged))
    b:Note("Turns off the Itsu:UI party frames while it's on.")
    b:Check("Hide Blizzard raid frames", Opt("hideBlizzard", HideBlizzard))
    b:Note("Getting them back after this needs a /reload.")
    b:Check("Red border on high threat", Opt("threat", function() ForAll(Threat) end))
    b:Check("Fade when out of range", Opt("rangeFade", function() end))
    local aget, aset = Opt("rangeAlpha", function() end)
    b:Slider("Faded alpha", 0, 100, 5, aget, aset, function(v) return string.format("%d%%", v) end)

    b:Header("Boss frames")
    b:Check("Show boss frames", Opt("boss", Boss))
    b:Toggle("Sit", { { "Left", "LEFT" }, { "Above", "TOP" } }, Opt("bossAttach", Boss))
    b:Slider("Boss width", 40, 200, 1, Opt("bossWidth", Boss))
    b:Slider("Boss height", 16, 80, 1, Opt("bossHeight", Boss))
    b:Slider("How many", 1, 5, 1, Opt("bossCount", Boss))
end, GROUP)

local editMine = false

ns.RegisterPanel(45.2, "Auras", function(b)
    b:Text("Five corner slots on every frame. Each shows the auras its filter lets through.")
    b:Toggle("Editing", { { "Everyone", false }, { "My frame", true } },
        function() return editMine end,
        function(v)
            editMine = v
            b:Refresh()
        end)
    b:Check("My frame uses its own slots", Opt("mine", function()
        ForAll(function(f) f.mine = Mine(f) end)
        QueueAuras()
    end))
    b:Note("Changes land once you're out of combat.")

    local function C(s) return (editMine and DB.mySlots or DB.slots)[s] end
    local function Set(s, key)
        return function() return C(s)[key] end,
            function(v)
                C(s)[key] = v
                QueueAuras()
            end
    end
    for s = 1, 5 do
        b:Header("Slot " .. s)
        b:Check("Show", Set(s, "on"))
        local cget, cset = Set(s, "pos")
        b:Dropdown("Corner", function() return Label(CORNERS, C(s).pos) end, Radios(b, CORNERS, cget, cset))
        local fget, fset = Set(s, "filter")
        b:Dropdown("Shows", function() return Label(FILTERS, C(s).filter) end, Radios(b, FILTERS, fget, fset))
        b:Slider("Max icons", 1, MAX_ICONS, 1, Set(s, "count"))
        b:Slider("Icon size", 8, 30, 1, Set(s, "size"))
    end
end, GROUP)

-- search box at the top of a dropdown. one edit box we own, parked on a blank row
-- whenever that menu shows, typing rebuilds the open menu around it.
-- eb.dd is the dropdown whose menu is showing it, refreshes of the others leave it be
local searchBox, searchQ, searchTyping = nil, "", false

local function SearchFor(dd)
    if not searchBox then
        local ok, eb = pcall(CreateFrame, "EditBox", nil, UIParent, "SearchBoxTemplate")
        if not ok then return end
        eb:SetAutoFocus(false)
        eb:Hide()
        eb:SetScript("OnTextChanged", function(self, user)
            SearchBoxTemplate_OnTextChanged(self)
            if not user or not self.dd then return end
            searchQ = self:GetText()
            searchTyping = true
            self.dd:GenerateMenu()
        end)
        eb:SetScript("OnEnterPressed", eb.ClearFocus)
        searchBox = eb
    end
    -- park it again when the menu goes away so it cant ride a pooled row
    if not dd.itsuSearch then
        dd.itsuSearch = true
        dd:RegisterCallback(DropdownButtonMixin.Event.OnMenuClose, function()
            if searchBox.dd ~= dd then return end
            searchBox.dd, searchQ, searchTyping = nil, "", false
            searchBox:ClearFocus()
            searchBox:SetText("")
            searchBox:Hide()
            searchBox:SetParent(UIParent)
        end, searchBox)
    end
    return searchBox
end

-- returns the lowercase filter for this dropdown
local function AddSearch(dd, root)
    if not (dd.RegisterCallback and DropdownButtonMixin and DropdownButtonMixin.Event) then return "" end
    local eb = SearchFor(dd)
    if not eb then return "" end
    root:CreateFrame():AddInitializer(function(row)
        row:SetHeight(30)
        eb.dd = dd
        eb:SetParent(row)
        eb:SetFrameStrata(row:GetFrameStrata())
        eb:SetFrameLevel(row:GetFrameLevel() + 5)
        eb:ClearAllPoints()
        eb:SetPoint("TOPLEFT", 12, -4)
        eb:SetPoint("BOTTOMRIGHT", -6, 4)
        eb:Show()
        if eb:GetText() ~= searchQ then eb:SetText(searchQ) end
        if searchTyping then
            searchTyping = false
            -- row isnt shown yet when this runs so focus wont stick, wait a frame
            -- eb:SetFocus()
            -- eb:SetCursorPosition(#searchQ)
            C_Timer.After(0, function()
                if eb.dd ~= dd or not eb:IsVisible() then return end
                eb:SetFocus()
                eb:SetCursorPosition(#searchQ)
            end)
        end
    end)
    return eb.dd == dd and searchQ:lower() or ""
end

ns.RegisterPanel(45.3, "HoT Slots", function(b)
    b:Text("2 to 6 slots spaced evenly across the middle of each frame: [1] [2] [3] [4]. Tick which buffs light up each slot.")
    b:Note("Saved per character. Only your class's buffs are listed and only your own casts show up. They're the buff's spell ID, which isn't always the one you cast (Renewing Mist casts 115151, the buff is 119611).")

    local function HotsChanged()
        QueueAuras()
        if testN then DrawTests() end
    end
    b:Slider("Number of slots", 2, MAX_HOTS, 1, function() return CDB.hotCount end, function(v)
        CDB.hotCount = v
        HotsChanged()
        b:Refresh()
    end)
    b:Slider("Icon size", 8, 30, 1, Opt("hotSize", HotsChanged))
    b:Slider("Gap between icons", 0, 20, 1, Opt("hotSpacing", HotsChanged))
    b:Note("The row never gets wider than the frame, a big gap just squeezes back to fit.")

    local parts, ends = {}, {}
    for s = 1, MAX_HOTS do
        local hs = CDB.hots[s]
        local head = b:Header("Slot " .. s)
        local card = b.card
        local drop = b:Dropdown("Buffs", function()
            if s > CDB.hotCount then return "Not used, raise Number of slots" end
            if #hs.spells == 0 then return "Empty" end
            local names = {}
            for i, id in ipairs(hs.spells) do names[i] = SpellLabel(id) end
            return table.concat(names, ", ")
        end, function(dd, root)
            -- 12 buffs at most, no scroll needed (scroll mode errors in 12.1.7)
            local q = AddSearch(dd, root)
            for _, e in ipairs(PickList()) do
                if q == "" or e.name:lower():find(q, 1, true) then
                    root:CreateCheckbox(e.name, function() return Has(hs.spells, e.id) ~= nil end, function()
                        local i = Has(hs.spells, e.id)
                        if i then table.remove(hs.spells, i) else hs.spells[#hs.spells + 1] = e.id end
                        HotsChanged()
                        b:Refresh()
                    end)
                end
            end
        end)
        local clear = b:Buttons({ { "Clear slot " .. s, function()
            wipe(hs.spells)
            HotsChanged()
            b:Refresh()
        end, 140 } })
        parts[s], ends[s] = { card, head, drop, clear }, b.y
    end
    b:CloseCard()

    -- only the slots in use get a card, theyre last on the page so it just gets shorter
    local function ShowSlots()
        for s, list in ipairs(parts) do
            for _, p in ipairs(list) do p:SetShown(s <= CDB.hotCount) end
        end
        b.content:SetHeight(math.abs(ends[CDB.hotCount]) + 30)
    end
    b:OnRefresh(ShowSlots)
    ShowSlots()
end, GROUP)

end)
