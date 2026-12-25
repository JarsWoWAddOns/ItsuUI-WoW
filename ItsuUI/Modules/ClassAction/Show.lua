-- Show alerts: buffs we cant see in combat, so blizzard's 12.1 aura container draws them.
-- one group per alert, each only lets its own aura id through. our code never sees
-- the buff, the container shows / hides the icon itself

local _, ns = ...

-- runs from the ClassAction module in Options.lua, only when its turned on
ns.caFiles = ns.caFiles or {}
ns.caFiles[#ns.caFiles + 1] = function(ca)


local box, broken, pending
local made = {}  -- group key (r.dsig) -> true once added
local parts = {} -- every button we dressed, for resizing

-- the buttons are dressed once, so a different set of icons means a new group
local function InitFrame(r)
    local press, buff, stacks = r.press, r.buff, r.a.stacks
    return function(b)
        local p = ca.Dress(b, press, buff)
        -- blizzard takes one swipe + one count, they go on the first icon
        b:SetDurationCooldown(p.slots[1].cd)
        if stacks then b:SetApplicationCount(p.slots[1].count) end
        b:AddAuraShownAnimation(p.pop)
        parts[#parts + 1] = p
    end
end

-- unproven api, so one try and a single line in chat if blizzard says no
local function Flush()
    if not box then
        box = CreateFrame("AuraContainer", "ItsuUIClassActionShow", ca.anchor, "CustomAuraContainerTemplate")
        box:SetPoint("TOPLEFT", ca.anchor, "BOTTOMLEFT", 0, -6)
        box:SetUnit("player")
    end
    local want = {}
    for _, r in ipairs(pending) do
        want[r.dsig] = true
        if not made[r.dsig] then
            box:AddAuraGroup(r.dsig, "HELPFUL", {
                maxFrameCount = 1,
                candidateFilters = { includeSpellIDs = { [r.a.aura] = true } },
                initializeFrame = InitFrame(r),
                layout = { elementSpacing = ca.GAP, groupSpacing = ca.GAP * 3 },
            })
            made[r.dsig] = true
        end
    end
    -- old groups (other spec, unticked icons, switched off) just get turned off
    for key in pairs(made) do box:SetAuraGroupEnabled(key, want[key] or false) end
end

function ca.FlushShows()
    if not pending or broken or InCombatLockdown() then return end
    local ok, err = pcall(Flush)
    pending = nil
    if not ok then
        broken = true
        print("|cffff8c00Itsu:UI ClassAction:|r couldn't set up the buff row, those alerts are off. " .. tostring(err))
    end
end

-- buttons are locked while auras are secret, so this waits for the end of combat
function ca.SetShows(list)
    pending = list
    ca.FlushShows()
end

function ca.ResizeShows()
    if not box or broken or InCombatLockdown() then return end
    for _, p in ipairs(parts) do ca.Size(p, ca.db.size) end
end

end
