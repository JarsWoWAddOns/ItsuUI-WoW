-- Itsu:UI: /way waypoints. uses blizzards own map pin + the on screen arrow
-- /way 45.2 60.1   /way #2248 45.2 60.1 desc   /way Stormwind City 45 60   /way clear

local _, ns = ...

ns.RegisterModule("waypoint", "/way Waypoints", function()

local TAG = "|cffff8c00Itsu:UI|r "
-- zones before continents before the little sub maps
local RANK = { [3] = 1, [2] = 2, [4] = 3, [5] = 4, [6] = 5, [1] = 6, [0] = 7 }

local names
local function FindMap(name)
    if not names then
        names = {}
        for id = 1, 3000 do
            local info = C_Map.GetMapInfo(id)
            if info and info.name and info.name ~= "" then
                local key = info.name:lower()
                local had = names[key]
                local r = RANK[info.mapType] or 9
                -- same name twice (dalaran etc), newest map wins on a tie
                if not had or r < had.r or (r == had.r and id > had.id) then
                    names[key] = { id = id, r = r }
                end
            end
        end
    end
    name = name:lower()
    if names[name] then return names[name].id end
    local best
    for key, m in pairs(names) do
        if key:find(name, 1, true) == 1 and (not best or m.r < best.r) then best = m end
    end
    return best and best.id
end

-- some maps (cities, caves) wont take a pin, walk up til one does
local function Pinnable(map, x, y)
    while map and not C_Map.CanSetUserWaypointOnMap(map) do
        local info = C_Map.GetMapInfo(map)
        local parent = info and info.parentMapID
        if not parent or parent == 0 then return end
        local minX, maxX, minY, maxY = C_Map.GetMapRectOnMap(map, parent)
        if not minX or maxX == minX then return end
        x = minX + x * (maxX - minX)
        y = minY + y * (maxY - minY)
        map = parent
    end
    return map, x, y
end

local function MapName(map)
    local info = C_Map.GetMapInfo(map)
    return info and info.name or ("map " .. map)
end

local function Here()
    local map = C_Map.GetBestMapForUnit("player")
    local pos = map and C_Map.GetPlayerMapPosition(map, "player")
    if not pos then
        print(TAG .. "no map position here")
        return
    end
    local x, y = pos:GetXY()
    print(TAG .. ("you are at |cff00ffff/way #%d %.1f %.1f|r  (%s)"):format(map, x * 100, y * 100, MapName(map)))
    print(TAG .. "/way x y [note], /way #mapID x y, /way Zone Name x y, /way clear")
end

local function Way(msg)
    msg = (msg or ""):trim()
    local low = msg:lower()
    if low == "" then return Here() end
    if low == "clear" or low == "reset" or low == "off" then
        C_Map.ClearUserWaypoint()
        print(TAG .. "waypoint cleared")
        return
    end

    -- "45.2, 60.1" -> "45.2 60.1"
    msg = msg:gsub("(%d)%s*,%s*(%d)", "%1 %2")
    local words = {}
    for w in msg:gmatch("%S+") do words[#words + 1] = w end

    local at
    for i = 1, #words - 1 do
        if tonumber(words[i]) and tonumber(words[i + 1]) then at = i break end
    end
    if not at then
        print(TAG .. "need x and y, like |cff00ffff/way 45.2 60.1|r")
        return
    end

    local zone = table.concat(words, " ", 1, at - 1)
    local map
    if zone == "" then
        map = C_Map.GetBestMapForUnit("player")
    elseif zone:match("^#%d+$") then
        map = tonumber(zone:sub(2))
    else
        map = FindMap(zone)
    end
    if not map or not C_Map.GetMapInfo(map) then
        print(TAG .. "dont know the zone " .. (zone ~= "" and zone or "youre in"))
        return
    end

    local x, y = tonumber(words[at]) / 100, tonumber(words[at + 1]) / 100
    if x < 0 or x > 1 or y < 0 or y > 1 then
        print(TAG .. "x and y go from 0 to 100")
        return
    end
    local note = table.concat(words, " ", at + 2)

    local pinMap, px, py = Pinnable(map, x, y)
    if not pinMap then
        print(TAG .. "blizzard wont put a pin on " .. MapName(map))
        return
    end
    C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(pinMap, px, py))
    C_SuperTrack.SetSuperTrackedUserWaypoint(true)
    print(TAG .. ("%s %.1f, %.1f%s  %s"):format(MapName(map), x * 100, y * 100,
        note ~= "" and ("  " .. note) or "", C_Map.GetUserWaypointHyperlink() or ""))
end

-- tomtom has its own /way, leave it alone if its on. it loads after us so check at login
local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_LOGIN")
f:SetScript("OnEvent", function()
    SLASH_ITSUWAY1 = "/iway"
    if not C_AddOns.IsAddOnLoaded("TomTom") then
        SLASH_ITSUWAY2 = "/way"
    end
    SlashCmdList["ITSUWAY"] = Way
end)

end)
