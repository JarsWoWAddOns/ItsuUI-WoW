-- Itsu:UI error trap, was Jar's Error Trap
-- catches lua errors quietly and lists them in a window. first in the toc so its handler
-- is in before Core and the modules run. the ui waits for PLAYER_LOGIN

local ADDON, ns = ...

-- standalone one still on, leave it be. /jf cleanup turns it off
if C_AddOns.IsAddOnLoaded("JarsErrorTrap") then return end

local issecretvalue = issecretvalue or function() return false end

local DEFAULTS = {
    maxErrors = 1000,
    minimapAngle = 0.6,
    passToPrevious = false,
    session = 0,
    minimap = true,
}

local TEXT = { 0.90, 0.90, 0.92 }
local DIM = { 0.55, 0.55, 0.58 }
local WARM = { 1, 0.70, 0.36 }
local RED = { 1, 0.45, 0.45 }
local PREFIX = "|cffff8c00Itsu:UI|r "

local DB

local function InitDB()
    if type(ItsuUIErrorsDB) ~= "table" then ItsuUIErrorsDB = {} end
    DB = ItsuUIErrorsDB
    for k, v in pairs(DEFAULTS) do
        if DB[k] == nil then DB[k] = v end
    end
    if type(DB.errors) ~= "table" then DB.errors = {} end
end

-- Error storage. this is just a buffer until ADDON_LOADED, then it becomes the DB table
local errorLog = {}
local seen = {}          -- dedupe key -> entry
local sessionCount = 0   -- new errors this session, the cap counts these
local session = 0
local MAX_ERRORS = 1000  -- Hard limit on total errors captured

local iconFrame
local errorFrame

local function GetCap()
    return DB and DB.maxErrors or MAX_ERRORS
end

local function LimitReached()
    return sessionCount >= GetCap()
end

-- msg + first stack line
local function KeyOf(msg, stack)
    return msg .. "\n" .. (stack and stack:match("^[^\n]*") or "")
end

-- drop oldest when full
local function TrimLog()
    local cap = GetCap()
    while #errorLog > cap do
        local old = table.remove(errorLog, 1)
        seen[KeyOf(old.message, old.stack)] = nil
    end
end

local function Label(parent, size, color)
    local fs = parent:CreateFontString(nil, "OVERLAY")
    fs:SetFont(ns.GetFont(), size, "")
    fs:SetTextColor(unpack(color))
    fs.size = size
    return fs
end

-------------------------------------------------------------------------------
-- minimap button: glass circle with the count in it
-------------------------------------------------------------------------------

local function UpdateIconCount()
    if not iconFrame then return end
    local n = #errorLog
    iconFrame.count:SetText(tostring(n))
    -- if LimitReached() then iconFrame.count:SetTextColor(1, 0, 0) else iconFrame.count:SetTextColor(1, 1, 1) end
    local c = LimitReached() and RED or n > 0 and WARM or DIM
    iconFrame.count:SetTextColor(unpack(c))
    if n > 0 then
        iconFrame.ring:SetVertexColor(1, 0.55, 0, 0.7)
    else
        iconFrame.ring:SetVertexColor(1, 1, 1, 0.15)
    end
end

local function FlashIcon()
    if not iconFrame then return end
    if not iconFrame.flashAnim then
        iconFrame.flashAnim = iconFrame:CreateAnimationGroup()
        local fadeOut = iconFrame.flashAnim:CreateAnimation("Alpha")
        fadeOut:SetFromAlpha(1)
        fadeOut:SetToAlpha(0.3)
        fadeOut:SetDuration(0.3)
        fadeOut:SetOrder(1)
        local fadeIn = iconFrame.flashAnim:CreateAnimation("Alpha")
        fadeIn:SetFromAlpha(0.3)
        fadeIn:SetToAlpha(1)
        fadeIn:SetDuration(0.3)
        fadeIn:SetOrder(2)
    end
    if not iconFrame.flashAnim:IsPlaying() then
        iconFrame.flashAnim:Play()
    end
end

-- batch ui updates so an error storm doesnt redraw every time
local refreshQueued = false
local function RefreshUI()
    refreshQueued = false
    UpdateIconCount()
    FlashIcon()
    if errorFrame and errorFrame:IsShown() then
        errorFrame:Update()
    end
end

local function ScheduleRefresh()
    if refreshQueued then return end
    refreshQueued = true
    C_Timer.After(0.2, RefreshUI)
end

local function AddEntry(msg, stack)
    if issecretvalue(msg) then
        msg = "<secret error message>"
    else
        msg = tostring(msg)
    end
    local key = KeyOf(msg, stack)
    local now = date("%Y-%m-%d %H:%M:%S")
    local entry = seen[key]

    if entry then
        entry.counter = (entry.counter or 1) + 1
        entry.time = now
        -- old session repeat, bump it back to the top
        if entry.session ~= session then
            for i = #errorLog, 1, -1 do
                if errorLog[i] == entry then
                    table.remove(errorLog, i)
                    break
                end
            end
            table.insert(errorLog, entry)
            entry.session = session
        end
    else
        entry = { message = msg, stack = stack, time = now, counter = 1, session = session }
        table.insert(errorLog, entry)
        seen[key] = entry
        sessionCount = sessionCount + 1
        TrimLog()
    end

    ScheduleRefresh()
end

local function ClearErrors()
    DB.errors = {}
    errorLog = DB.errors
    wipe(seen)
    sessionCount = 0
    UpdateIconCount()
    if errorFrame then
        wipe(errorFrame.expandedErrors)
        errorFrame:Update()
    end
end

local function PositionIcon(icon, angle)
    -- square minimap module puts it on the map edge instead
    if ns.SquareMinimapIcon then return ns.SquareMinimapIcon(icon, angle) end
    local radius = Minimap:GetWidth() / 2 + 5
    icon:ClearAllPoints()
    icon:SetPoint("CENTER", Minimap, "CENTER", math.cos(angle) * radius, math.sin(angle) * radius)
end

local function CreateIcon()
    local icon = CreateFrame("Button", "JET_MinimapButton", Minimap)
    icon:SetSize(28, 28)
    icon:SetFrameStrata("MEDIUM")
    icon:SetFrameLevel(8)
    icon:EnableMouse(true)
    icon:RegisterForDrag("LeftButton")
    icon:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    PositionIcon(icon, DB.minimapAngle)

    icon.bg = ns.Shape(icon, "circle", "BACKGROUND", 0.06, 0.06, 0.075, 0.9)
    icon.bg:SetAllPoints()
    icon.ring = ns.Shape(icon, "ring", "BORDER", 1, 1, 1, 0.15)
    icon.ring:SetAllPoints()
    icon.count = Label(icon, 12, DIM)
    icon.count:SetPoint("CENTER", 0, 0)
    icon.count:SetText("0")

    icon:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Itsu:UI errors")
        GameTooltip:AddLine(#errorLog .. " errors in log, " .. sessionCount .. " new this session", 1, 1, 1)
        if LimitReached() then
            GameTooltip:AddLine("LIMIT REACHED this session", 1, 0, 0)
            GameTooltip:AddLine("Oldest errors are being dropped", 1, 0.5, 0)
        end
        GameTooltip:AddLine("Click to view errors", 0.5, 0.5, 1)
        GameTooltip:AddLine("Right-click to clear", 1, 0.5, 0.5)
        GameTooltip:AddLine("Drag to move", 0.7, 0.7, 0.7)
        GameTooltip:Show()
    end)
    icon:SetScript("OnLeave", function()
        GameTooltip:Hide()
    end)

    icon:SetScript("OnClick", function(self, button)
        if button == "LeftButton" then
            if errorFrame then
                errorFrame:SetShown(not errorFrame:IsShown())
            end
        elseif button == "RightButton" then
            ClearErrors()
        end
    end)

    icon:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function(s)
            local mx, my = Minimap:GetCenter()
            local px, py = GetCursorPosition()
            local scale = Minimap:GetEffectiveScale()
            local angle = math.atan2(py / scale - my, px / scale - mx)
            PositionIcon(s, angle)
            DB.minimapAngle = angle
        end)
    end)
    icon:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
    end)

    icon:SetShown(DB.minimap)
    return icon
end

-------------------------------------------------------------------------------
-- windows. glass + a 48px title bar, same as the config window
-------------------------------------------------------------------------------

local function Window(name, w, h, strata)
    local f = CreateFrame("Frame", name, UIParent)
    f:SetSize(w, h)
    f:SetFrameStrata(strata)
    f:SetMovable(true)
    f:EnableMouse(true)
    f:RegisterForDrag("LeftButton")
    f:SetScript("OnDragStart", f.StartMoving)
    f:SetScript("OnDragStop", f.StopMovingOrSizing)
    f:SetClampedToScreen(true)
    f:Hide()
    ns.Glass(f, 0.88, "round", true)
    tinsert(UISpecialFrames, name)

    local bar = CreateFrame("Frame", nil, f)
    bar:SetHeight(48)
    bar:SetPoint("TOPLEFT")
    bar:SetPoint("TOPRIGHT")
    local rule = bar:CreateTexture(nil, "BORDER")
    rule:SetHeight(1)
    rule:SetPoint("BOTTOMLEFT", 1, 0)
    rule:SetPoint("BOTTOMRIGHT", -1, 0)
    rule:SetColorTexture(1, 1, 1, 0.06)

    local halo = ns.Shape(bar, "circle", "ARTWORK", 1, 0.55, 0, 0.35)
    halo:SetSize(30, 30)
    halo:SetPoint("LEFT", 14, 0)
    local icon = bar:CreateTexture(nil, "ARTWORK", nil, 2)
    icon:SetSize(22, 22)
    icon:SetPoint("CENTER", halo, "CENTER")
    icon:SetTexture("Interface\\DialogFrame\\UI-Dialog-Icon-AlertNew")

    f.title = Label(bar, 17, { 0.95, 0.95, 0.96 })
    f.title:SetPoint("LEFT", halo, "RIGHT", 10, 0)
    f.sub = Label(bar, 12, DIM)
    f.sub:SetPoint("BOTTOMLEFT", f.title, "BOTTOMRIGHT", 8, 1)

    local close = ns.CloseButton(bar, function() f:Hide() end)
    close:SetPoint("RIGHT", -12, 0)
    return f
end

local function CreateErrorDetailFrame()
    local detailFrame = Window("JET_ErrorDetailFrame", 650, 450, "DIALOG")
    detailFrame:SetPoint("LEFT", "JET_ErrorFrame", "RIGHT", 10, 0)
    detailFrame.title:SetText("Error Details")

    -- dark well around the text
    local well = CreateFrame("Frame", nil, detailFrame)
    well:SetPoint("TOPLEFT", 16, -62)
    well:SetPoint("BOTTOMRIGHT", -16, 16)
    local wf = ns.Shape(well, "round", "BACKGROUND", 0, 0, 0, 0.30)
    wf:SetAllPoints()
    local wl = ns.Shape(well, "roundline", "BORDER", 1, 1, 1, 0.08)
    wl:SetAllPoints()

    local scrollFrame = CreateFrame("ScrollFrame", "JET_DetailScrollFrame", well, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 10, -10)
    scrollFrame:SetPoint("BOTTOMRIGHT", -28, 10)

    local editBox = CreateFrame("EditBox", nil, scrollFrame)
    editBox:SetMultiLine(true)
    editBox:SetMaxLetters(0)
    editBox:SetFont(ns.GetFont(), 12, "")
    editBox:SetTextColor(unpack(TEXT))
    editBox:SetWidth(570)
    editBox:SetAutoFocus(false)
    editBox:EnableMouse(true)
    editBox:SetScript("OnEscapePressed", function() detailFrame:Hide() end)

    scrollFrame:SetScrollChild(editBox)
    detailFrame.editBox = editBox
    detailFrame.scrollFrame = scrollFrame

    -- show text pre-selected so ctrl+c just works
    detailFrame.ShowText = function(self, title, sub, text)
        self.title:SetText(title)
        self.sub:SetText(sub or "")
        self.editBox:SetFont(ns.GetFont(), 12, "")
        self.editBox:SetText(text)
        self:Show()
        self.scrollFrame:SetVerticalScroll(0)
        self.editBox:SetFocus()
        self.editBox:HighlightText()
    end

    detailFrame.ShowError = function(self, error)
        local errorText = string.format("Time: %s\nCount: %d\n\nError Message:\n%s\n\nStack Trace:\n%s",
            error.time, error.counter or 1, error.message, error.stack or "No stack trace available")
        self:ShowText("Error Details", "Ctrl+C to copy", errorText)
    end

    return detailFrame
end

local function AddLines(lines, text)
    for line in (tostring(text or "") .. "\n"):gmatch("(.-)\n") do
        table.insert(lines, line)
    end
end

-- one block per unique error, repeats are allready merged w/ a counter
local function BuildExportLines()
    local version, build, _, iface = GetBuildInfo()
    local lines = {
        "Itsu:UI error export - " .. date("%Y-%m-%d %H:%M:%S"),
        string.format("Client %s (%s) interface %s", version, build, iface),
        #errorLog .. " unique errors",
    }

    -- versions of addons that show up in the stacks
    local addons = {}
    for _, e in ipairs(errorLog) do
        for name in ((e.stack or "") .. "\n" .. (e.message or "")):gmatch("AddOns[/\\]([^/\\]+)[/\\]") do
            addons[name] = true
        end
    end
    local names = {}
    for name in pairs(addons) do table.insert(names, name) end
    table.sort(names)
    if #names > 0 then
        table.insert(lines, "Addons in stacks:")
        for _, name in ipairs(names) do
            local ok, v = pcall(C_AddOns.GetAddOnMetadata, name, "Version")
            table.insert(lines, "  " .. name .. " " .. tostring(ok and v or "?"))
        end
    end

    for i, e in ipairs(errorLog) do
        table.insert(lines, "")
        table.insert(lines, string.format("[%d] x%d  last seen %s", i, e.counter or 1, e.time or "?"))
        AddLines(lines, e.message)
        AddLines(lines, e.stack or "No stack trace available")
        table.insert(lines, "----")
    end
    return lines
end

local function ExportErrors()
    local lines = BuildExportLines()
    -- ends up in WTF\Account\<acct>\SavedVariables\ItsuUI.lua after /reload or logout
    DB.lastExport = lines
    if not errorFrame then return end
    if not errorFrame.errorDetailFrame then
        errorFrame.errorDetailFrame = CreateErrorDetailFrame()
    end
    errorFrame.errorDetailFrame:ShowText("Export", "Ctrl+C to copy, /reload saves it to disk", table.concat(lines, "\n"))
    print(PREFIX .. "Exported " .. #errorLog .. " errors. /reload to write it to SavedVariables.")
end

local ROW_W = 596

local function CreateErrorFrame()
    local frame = Window("JET_ErrorFrame", 650, 600, "HIGH")
    frame:SetPoint("CENTER")
    frame.title:SetText("Errors")

    frame:SetScript("OnShow", function(self)
        self:Update()
    end)

    frame.UpdateTitle = function(self)
        if LimitReached() then
            self.sub:SetText(#errorLog .. " in log, limit reached, dropping oldest")
            self.sub:SetTextColor(unpack(RED))
        else
            self.sub:SetText(#errorLog .. " in log, " .. sessionCount .. " new this session")
            self.sub:SetTextColor(unpack(DIM))
        end
    end
    frame:UpdateTitle()

    local scrollFrame = CreateFrame("ScrollFrame", "JET_ScrollFrame", frame, "UIPanelScrollFrameTemplate")
    scrollFrame:SetPoint("TOPLEFT", 16, -60)
    scrollFrame:SetPoint("BOTTOMRIGHT", -34, 56)

    local content = CreateFrame("Frame", nil, scrollFrame)
    content:SetSize(ROW_W, 1)
    scrollFrame:SetScrollChild(content)

    frame.content = content
    frame.scrollFrame = scrollFrame
    -- keyed by entry table so it survives the oldest getting dropped
    frame.expandedErrors = setmetatable({}, { __mode = "k" })

    local clearBtn = ns.Button(frame, "Clear All", 110, 28, ClearErrors)
    clearBtn:SetPoint("BOTTOMLEFT", 16, 16)
    local exportBtn = ns.Button(frame, "Export", 110, 28, ExportErrors)
    exportBtn:SetPoint("LEFT", clearBtn, "RIGHT", 8, 0)
    local hint = Label(frame, 11, DIM)
    hint:SetPoint("BOTTOMRIGHT", -20, 25)
    hint:SetText("Click an error to see its stack")

    frame.errorDetailFrame = nil

    -- a card per error, built once, Update fills it in. the whole card toggles the stack
    local function CreateRow()
        local row = CreateFrame("Button", nil, content)
        row:SetSize(ROW_W, 32)
        row.fill = ns.Shape(row, "round", "BACKGROUND", 1, 1, 1, 0.035)
        row.fill:SetAllPoints()
        row.line = ns.Shape(row, "roundline", "BORDER", 1, 1, 1, 0.06)
        row.line:SetAllPoints()
        row:SetScript("OnEnter", function(self) self.fill:SetVertexColor(1, 1, 1, 0.07) end)
        row:SetScript("OnLeave", function(self) self.fill:SetVertexColor(1, 1, 1, 0.035) end)
        row:SetScript("OnClick", function(self)
            local e = self.entry
            frame.expandedErrors[e] = not frame.expandedErrors[e] or nil
            frame:Update()
        end)

        row.toggle = Label(row, 14, WARM)
        row.toggle:SetPoint("TOPLEFT", 12, -8)

        row.time = Label(row, 11, DIM)
        row.time:SetPoint("TOPLEFT", 30, -10)

        row.openBtn = ns.Button(row, "Open", 52, 20, function()
            if not frame.errorDetailFrame then
                frame.errorDetailFrame = CreateErrorDetailFrame()
            end
            frame.errorDetailFrame:ShowError(row.entry)
        end, 11)
        row.openBtn:SetPoint("TOPRIGHT", -8, -6)

        row.countText = Label(row, 12, WARM)
        row.countText:SetPoint("RIGHT", row.openBtn, "LEFT", -10, 0)

        row.message = Label(row, 13, RED)
        row.message:SetPoint("TOPLEFT", row.time, "TOPRIGHT", 10, 1)
        row.message:SetPoint("RIGHT", row.countText, "LEFT", -10, 0)
        row.message:SetJustifyH("LEFT")
        row.message:SetJustifyV("TOP")

        row.stack = Label(row, 11, { 0.75, 0.75, 0.78 })
        row.stack:SetPoint("TOP", row.message, "BOTTOM", 0, -8)
        row.stack:SetPoint("LEFT", row, "LEFT", 30, 0)
        row.stack:SetPoint("RIGHT", row, "RIGHT", -12, 0)
        row.stack:SetJustifyH("LEFT")
        row.stack:SetJustifyV("TOP")

        return row
    end

    frame._errorBoxPool = frame._errorBoxPool or {}
    frame.Update = function(self)
        self:UpdateTitle()
        local pool = self._errorBoxPool

        local yOffset = -2
        local n = 0
        for i = #errorLog, 1, -1 do  -- newest first
            local errEntry = errorLog[i]
            n = n + 1
            local row = pool[n]
            if not row then
                row = CreateRow()
                pool[n] = row
            end
            row.entry = errEntry
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", 0, yOffset)
            row:Show()

            local isExpanded = self.expandedErrors[errEntry] or false
            row.toggle:SetText(isExpanded and "-" or "+")
            row.time:SetText(errEntry.time)
            if (errEntry.counter or 1) > 1 then
                row.countText:SetText("#" .. i .. "  x" .. errEntry.counter)
            else
                row.countText:SetText("#" .. i)
            end
            row.message:SetText(errEntry.message)
            row.message:SetMaxLines(isExpanded and 0 or 1)

            if isExpanded then
                row.stack:SetText(errEntry.stack or "No stack trace available")
                row.stack:Show()
                row:SetHeight(10 + row.message:GetStringHeight() + 8 + row.stack:GetStringHeight() + 12)
            else
                row.stack:Hide()
                row:SetHeight(32)
            end

            yOffset = yOffset - row:GetHeight() - 6
        end

        for i = n + 1, #pool do
            pool[i]:Hide()
            pool[i].entry = nil
        end

        self.content:SetHeight(math.abs(yOffset) + 10)
    end

    return frame
end

-------------------------------------------------------------------------------
-- the handler
-------------------------------------------------------------------------------
local prevHandler
local inHandler = false

local function ErrorHandler(errMsg)
    -- dont recurse if something in here blows up
    if inHandler then return errMsg end
    inHandler = true

    local stack = debugstack(3)  -- Skip error handler frames
    if issecretvalue(stack) then
        stack = "debugstack returned secrets"
    end
    pcall(AddEntry, errMsg, stack)

    inHandler = false

    if DB and DB.passToPrevious and prevHandler then
        prevHandler(errMsg)
    end

    -- Return the error message (suppress display)
    return errMsg
end

local function InstallHandler()
    local cur = geterrorhandler()
    if cur ~= ErrorHandler then
        prevHandler = cur
        seterrorhandler(ErrorHandler)
    end
end

-- go in as early as possible, errors buffer til ADDON_LOADED
InstallHandler()

-- merge saved + early buffered errors
local function MergeEntry(e)
    if type(e) ~= "table" or type(e.message) ~= "string" then return end
    local key = KeyOf(e.message, e.stack)
    local have = seen[key]
    if have == e then return end
    if have then
        have.counter = (have.counter or 1) + (e.counter or 1)
        have.time = e.time
    else
        e.counter = e.counter or 1
        table.insert(errorLog, e)
        seen[key] = e
    end
end

local function ToggleWindow(show)
    if not errorFrame then return end
    if show == nil then show = not errorFrame:IsShown() end
    errorFrame:SetShown(show)
    if show then errorFrame:Raise() end
end
ns.ToggleErrors = ToggleWindow

local function RegisterPanel()
    ns.RegisterPanel(90.2, "Errors", function(b)
        b:Header("Error Trap")
        b:Text(function()
            return #errorLog .. " errors in the log, " .. sessionCount .. " new this session"
        end)
        b:Buttons({
            { "Open Window", function() ToggleWindow(true) end, 130 },
            { "Clear All", function() ClearErrors(); b:Refresh() end, 110 },
            { "Export", ExportErrors, 110 },
        })
        b:Check("Also pass errors on  (BugSack or Blizzard's popup, if one was there first)",
            function() return DB.passToPrevious end,
            function(v) DB.passToPrevious = v end)
        b:Check("Minimap button",
            function() return DB.minimap end,
            function(v)
                DB.minimap = v
                if iconFrame then iconFrame:SetShown(v) end
            end)
        b:Slider("Keep at most", 100, 5000, 100,
            function() return DB.maxErrors end,
            function(v)
                DB.maxErrors = v
                TrimLog()
                ScheduleRefresh()
            end)
        b:Note("/jet opens the window, /jet clear empties it, /jet export makes a copyable export, /jet test throws a test error.")
    end, "Tools")
end

local eventFrame = CreateFrame("Frame")
eventFrame:RegisterEvent("ADDON_LOADED")
eventFrame:RegisterEvent("PLAYER_LOGIN")
eventFrame:RegisterEvent("ADDON_ACTION_BLOCKED")
eventFrame:RegisterEvent("ADDON_ACTION_FORBIDDEN")
eventFrame:RegisterEvent("LUA_WARNING")

eventFrame:SetScript("OnEvent", function(self, event, ...)
    if event == "ADDON_LOADED" then
        local addonName = ...
        if addonName == ADDON then
            InitDB()
            DB.session = DB.session + 1
            session = DB.session

            local early = errorLog
            errorLog = {}
            wipe(seen)
            for _, e in ipairs(DB.errors) do
                MergeEntry(e)
            end
            for _, e in ipairs(early) do
                e.session = session
                MergeEntry(e)
            end
            TrimLog()
            DB.errors = errorLog
            RegisterPanel()
        end
    elseif event == "PLAYER_LOGIN" then
        -- someone may have swapped it out during load
        InstallHandler()
        if BugGrabber then
            print(PREFIX .. "BugGrabber is loaded and owns the error handler, Lua errors will go there (blocked actions + warnings still land here).")
        end
        -- print("|cffff6666Jar's Error Trap|r loaded. " .. #errorLog .. " errors in log.")
        if #errorLog > 0 then
            print(PREFIX .. #errorLog .. " errors in the log. |cff00ffff/jet|r to look.")
        end

        iconFrame = CreateIcon()
        UpdateIconCount()

        errorFrame = CreateErrorFrame()
        errorFrame:Update()
    elseif event == "ADDON_ACTION_BLOCKED" or event == "ADDON_ACTION_FORBIDDEN" then
        local addonName, func = ...
        AddEntry(string.format("%s: %s tried to call %s", event, tostring(addonName or "<name>"), tostring(func or "<func>")))
    elseif event == "LUA_WARNING" then
        local warningText = ...
        AddEntry("LUA_WARNING: " .. tostring(warningText or ""))
    end
end)

SLASH_JARSERRORTRAP1 = "/jet"
SLASH_JARSERRORTRAP2 = "/errorstrap"
SlashCmdList["JARSERRORTRAP"] = function(msg)
    msg = msg:lower():trim()

    if msg == "show" or msg == "" then
        ToggleWindow()
    elseif msg == "clear" then
        ClearErrors()
        print(PREFIX .. "Errors cleared.")
    elseif msg == "export" then
        ExportErrors()
    elseif msg == "chain" then
        DB.passToPrevious = not DB.passToPrevious
        print(PREFIX .. "Pass errors to previous handler: " .. (DB.passToPrevious and "on" or "off"))
    elseif msg == "test" then
        error("This is a test error from Itsu:UI's error trap")
    else
        print(PREFIX .. "error trap commands:")
        print("  /jet - Toggle error window")
        print("  /jet clear - Clear all errors")
        print("  /jet export - Copyable export of all errors, also saved on /reload")
        print("  /jet chain - Toggle passing errors on to the previous handler")
        print("  /jet test - Generate a test error")
    end
end
