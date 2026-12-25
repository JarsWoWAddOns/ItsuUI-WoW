-- Itsu:UI: global profiles. snapshots of the settings, one category per module.
-- account wide so any character can load them. export is cbor > deflate > base64

local _, ns = ...
local UI = ns.UI

local PREFIX = "!ITSU:1!"

-- where each category keeps its stuff. anything not listed here is just ns.db[key]
local WHERE = {
    general    = { db = { "general" } },
    bars       = { db = { "bars" }, char = { "bars" } },
    controller = { db = { "controller" }, char = { "controller" } },
    mouseBars  = { char = { "mouseBars" } },
    progAuras  = { char = { "progAuras" } },
    raid       = { db = { "raid" }, char = { "raid" } },
}
local function Where(key)
    return WHERE[key] or { db = { key } }
end

-- bars vs controller is the mode switch on General, swapping it here would skip the slot swap
local NO_TOGGLE = { general = true, bars = true, controller = true }

-- general first, then the modules a-z like the General page
local function Categories()
    local list = { { key = "general", label = "General  (font, bar texture, opacity, window scale)" } }
    local mods = {}
    for _, m in ipairs(ns.moduleList) do mods[#mods + 1] = m end
    table.sort(mods, function(a, b) return a.label < b.label end)
    for _, m in ipairs(mods) do list[#list + 1] = { key = m.key, label = m.label } end
    return list
end

-- checkboxes, all on every session
local picked = setmetatable({}, { __index = function() return true end })

local function Store() return ns.db.globalProfiles end

local function Snapshot(onlyPicked)
    local p = { v = 1, saved = time(), build = (select(4, GetBuildInfo())), parts = {} }
    for _, c in ipairs(Categories()) do
        if not onlyPicked or picked[c.key] then
            local w, part = Where(c.key), {}
            if not NO_TOGGLE[c.key] then part.on = ns.db.modules[c.key] ~= false end
            for _, k in ipairs(w.db or {}) do
                if type(ns.db[k]) == "table" then
                    part.db = part.db or {}
                    part.db[k] = CopyTable(ns.db[k])
                end
            end
            for _, k in ipairs(w.char or {}) do
                if type(ns.char[k]) == "table" then
                    part.char = part.char or {}
                    part.char[k] = CopyTable(ns.char[k])
                end
            end
            -- unlock is a right now thing, the pad logs are just noise
            if part.db and part.db.general then part.db.general.unlocked = nil end
            if part.db and part.db.controller then part.db.controller.debugLog, part.db.controller.padReport = nil, nil end
            p.parts[c.key] = part
        end
    end
    return p
end

-- only the keys a category owns get written, an import cant touch anything else
local function Apply(p)
    for _, c in ipairs(Categories()) do
        local part = p.parts[c.key]
        if picked[c.key] and type(part) == "table" then
            if type(part.on) == "boolean" and not NO_TOGGLE[c.key] then ns.db.modules[c.key] = part.on end
            local w = Where(c.key)
            for _, k in ipairs(w.db or {}) do
                local t = type(part.db) == "table" and part.db[k]
                if type(t) == "table" then
                    t = CopyTable(t)
                    if k == "general" then t.unlocked = ns.db.general.unlocked end
                    if k == "controller" then t.debugLog, t.padReport = ns.db.controller.debugLog, ns.db.controller.padReport end
                    ns.db[k] = t
                end
            end
            for _, k in ipairs(w.char or {}) do
                local t = type(part.char) == "table" and part.char[k]
                if type(t) == "table" then ns.char[k] = CopyTable(t) end
            end
        end
    end
end

-- save over a name. unchecked categories keep what that profile had before
local function Save(name)
    local snap = Snapshot(true)
    local old = Store()[name]
    if old then
        for k, part in pairs(old.parts) do
            if not snap.parts[k] then snap.parts[k] = part end
        end
    end
    Store()[name] = snap
    ns.char.globalProfile = name
end

local function Names()
    local list = {}
    for name in pairs(Store()) do list[#list + 1] = name end
    table.sort(list)
    return list
end

-- export / import --------------------------------------------------------------

local function Same(a, b)
    if type(a) ~= "table" or type(b) ~= "table" then return a == b end
    for k, v in pairs(a) do
        if not Same(v, b[k]) then return false end
    end
    for k in pairs(b) do
        if a[k] == nil then return false end
    end
    return true
end

local function Decode(str)
    local body = (str or ""):gsub("%s", ""):match("^" .. PREFIX:gsub("%p", "%%%0") .. "(.+)")
    if not body then return nil end
    local ok, p = pcall(function()
        return C_EncodingUtil.DeserializeCBOR(C_EncodingUtil.DecompressString(C_EncodingUtil.DecodeBase64(body)))
    end)
    if ok and type(p) == "table" and type(p.parts) == "table" then return p end
end

-- second value false = it didnt read back the same, the string may be missing bits
local function Encode(p)
    local ok, out = pcall(function()
        return C_EncodingUtil.EncodeBase64(C_EncodingUtil.CompressString(C_EncodingUtil.SerializeCBOR(p)))
    end)
    if not ok or not out then return nil end
    local str = PREFIX .. out
    return str, Same(p, Decode(str))
end

local function FreeName(name)
    if not Store()[name] then return name end
    local i = 2
    while Store()[name .. " " .. i] do i = i + 1 end
    return name .. " " .. i
end

-- first login: whatever is set up now becomes Default ----------------------------

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:SetScript("OnEvent", function()
    ns.db.globalProfiles = ns.db.globalProfiles or {}
    if not Store().Default then Store().Default = Snapshot(false) end
    if not ns.char.globalProfile then ns.char.globalProfile = "Default" end
end)

StaticPopupDialogs["ITSUUI_LOAD_PROFILE"] = {
    text = "Load profile \"%s\" and reload?",
    button1 = YES,
    button2 = NO,
    OnAccept = function(_, name)
        local p = Store()[name]
        if not p then return end
        Apply(p)
        ns.char.globalProfile = name
        ReloadUI()
    end,
    timeout = 0,
    whileDead = true,
    hideOnEscape = true,
}

-- page -----------------------------------------------------------------------------

ns.RegisterPanel(11, "Global Profiles", function(b)
    b:Header("Profile")
    b:Text(function()
        local cur = ns.char.globalProfile
        local p = cur and Store()[cur]
        if not p then return "Current: none" end
        return "Current: " .. cur .. "   (saved " .. date("%Y-%m-%d %H:%M", p.saved) .. ")"
    end, UI.text)
    local row = b:Input("Profile name", function() return ns.char.globalProfile end)
    local msg = b:Text("")
    b:Buttons({
        { "Save", function()
            local name = row.box:GetText():trim()
            if name == "" then
                msg.label:SetText("Type a name first.")
                return
            end
            Save(name)
            msg.label:SetText("Saved \"" .. name .. "\".")
            b:Refresh()
        end, 120 },
        { "Delete", function()
            local name = row.box:GetText():trim()
            if not Store()[name] then
                msg.label:SetText("No profile called \"" .. name .. "\".")
                return
            end
            Store()[name] = nil
            if ns.char.globalProfile == name then ns.char.globalProfile = nil end
            msg.label:SetText("Deleted \"" .. name .. "\".")
            b:Refresh()
        end, 120 },
    })
    b:Dropdown("Load a profile", function() return "Pick one..." end, function(_, root)
        local names = Names()
        if #names == 0 then
            root:CreateTitle("No saved profiles")
            return
        end
        for _, name in ipairs(names) do
            root:CreateButton(name, function() StaticPopup_Show("ITSUUI_LOAD_PROFILE", name, nil, name) end)
        end
    end)
    b:Note("Save writes what you have set up now into the named profile and makes it current. Load puts a profile back and reloads. Both only use the checked categories below, unchecked ones are left alone on either side. Profiles are shared by all your characters.")

    b:Header("Categories")
    b:Buttons({
        { "Check all", function()
            for _, c in ipairs(Categories()) do picked[c.key] = true end
            b:Refresh()
        end, 120 },
        { "Uncheck all", function()
            for _, c in ipairs(Categories()) do picked[c.key] = false end
            b:Refresh()
        end, 120 },
    })
    for _, c in ipairs(Categories()) do
        b:Check(c.label, function() return picked[c.key] end, function(v) picked[c.key] = v end)
    end
    b:Note("Action Bars and Controller save their settings but not which one is on, that's the Bars are for switch on General. Action slot contents never go in a profile.")

    b:Header("Export")
    b:Note("Your current settings, checked categories only, as one string to paste somewhere.")
    local outRow = b:Custom(34)
    local out = b:NewEditBox(outRow, b:W(), 26)
    out:SetPoint("LEFT", 0, 0)
    out:SetMaxLetters(0)
    out:SetScript("OnEditFocusGained", function(s) s:HighlightText() end)
    b:OnRefresh(function() out:SetText("") end)
    local outMsg = b:Text("")
    b:Buttons({ { "Export", function()
        local p = Snapshot(true)
        p.name = ns.char.globalProfile or "Exported"
        local str, same = Encode(p)
        if not str then
            outMsg.label:SetText("Couldn't build the string.")
            return
        end
        outMsg.label:SetText(same and string.format("%d characters. Ctrl+C to copy.", #str)
            or "Built it, but it didn't read back the same. Something may get lost on import.")
        out:SetText(str)
        out:SetFocus()
        out:HighlightText()
    end, 140 } })

    b:Header("Import")
    b:Note("Paste an Itsu:UI profile string. It gets saved as a profile, load it from the list above to use it.")
    local inRow = b:Custom(34)
    local inBox = b:NewEditBox(inRow, b:W(), 26)
    inBox:SetPoint("LEFT", 0, 0)
    inBox:SetMaxLetters(0)
    local inMsg = b:Text("")
    b:Buttons({ { "Import", function()
        local p = Decode(inBox:GetText())
        if not p then
            inMsg.label:SetText("That didn't read as an Itsu:UI profile, it might be cut off.")
            return
        end
        local name = FreeName(type(p.name) == "string" and p.name ~= "" and p.name or "Imported")
        p.name, p.saved = nil, time()
        Store()[name] = p
        inBox:SetText("")
        inMsg.label:SetText("Saved as \"" .. name .. "\".")
        b:Refresh()
    end, 140 } })
end)
