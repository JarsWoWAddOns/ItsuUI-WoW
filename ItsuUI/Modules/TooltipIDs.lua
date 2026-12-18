-- Itsu:UI: spell + item ids on tooltips, from JarsSpellIDTooltip
-- (its ilvl / M+ bits stayed behind)

local _, ns = ...

ns.RegisterModule("tooltipIds", "Spell + item IDs on tooltips", function()

local function AddLine(label)
    return function(tooltip, data)
        if not data then return end
        local id = data.id
        -- aura ids can be secret in 12.x, just skip the line then
        if issecretvalue(id) or not id then return end
        tooltip:AddLine("|cff00ff00" .. label .. ":|r " .. id)
    end
end

TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Spell, AddLine("Spell ID"))
TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.UnitAura, AddLine("Spell ID"))
TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, AddLine("Item ID"))

end)
