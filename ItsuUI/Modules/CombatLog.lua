-- Itsu:UI: keeps combat logging on across logins + reloads

local _, ns = ...

-- game drops logging on relog, so turn it back on each time we land
local function TurnOn(say)
    if LoggingCombat() then return end
    LoggingCombat(true)
    if say then print("|cffff8c00Itsu:UI|r Combat logging on.") end
end

local f = CreateFrame("Frame")
f:RegisterEvent("PLAYER_ENTERING_WORLD")
f:SetScript("OnEvent", function(_, _, isLogin, isReload)
    if ns.db and ns.db.general.autoLog then TurnOn(isLogin or isReload) end
end)

ns.RegisterPanel(90.15, "Combat Log", function(b)
    b:Header("Combat Log")
    b:Check("Automatic combat logging  (turns it on every login and reload)",
        function() return ns.db.general.autoLog end,
        function(v)
            ns.db.general.autoLog = v
            LoggingCombat(v and true or false)
            b:Refresh()
        end)
    b:Text(function()
        return LoggingCombat() and "Logging right now, to Logs\\WoWCombatLog-*.txt" or "Not logging right now"
    end)
    b:Note("The game turns logging back off when you log out. With this on it gets turned back on whenever you log in, reload or zone. Unchecking it stops logging.")
end, "Tools")
