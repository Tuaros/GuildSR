-- GuildSR - informácie o SR v tooltipe itemov (dá sa vypnúť v Settings)
local _, ns = ...

local Tip = {}
ns.Tooltip = Tip

-- množina itemov inštancie (GetItems prechádza celú loot tabuľku, tooltip sa volá často)
local sets, setsAt = {}, 0
local function InInstance(inst, id)
    if GetTime() - setsAt > 15 then sets, setsAt = {}, GetTime() end
    local s = sets[inst]
    if not s then
        s = {}
        for _, e in ipairs(ns.Loot:GetItems(inst) or {}) do s[e.id] = true end
        sets[inst] = s
    end
    return s[id] == true
end

local function Enabled()
    local v = GuildSRDB and GuildSRDB.ui and GuildSRDB.ui.itemTooltip
    return v ~= false
end

local function FirstName(n) return (n and n:match("^(%S+)")) or n end

-- najbližší otvorený raid, kde item padá alebo ho niekto má v SR
local function RaidFor(itemID)
    local best
    for _, r in ipairs(ns:OpenRaids()) do
        local has = InInstance(r.instance, itemID)
        if not has then
            for _, list in pairs(r.sr or {}) do
                for _, id in ipairs(list) do if id == itemID then has = true break end end
                if has then break end
            end
        end
        if has and (not best or (ns.RaidDate(r) or 0) < (ns.RaidDate(best) or 0)) then best = r end
    end
    return best
end

local function Add(tt, itemID)
    if not Enabled() or not itemID or not GuildSRDB or not GuildSRDB.guilds then return end
    local H = (ns.UI and ns.UI.W and ns.UI.W.HEX) or {}
    local green, muted, yellow, white = H.green or "|cff4ade80", H.muted or "|cff8790a6", H.yellow or "|cfff3d38a", H.white or "|cffffffff"
    local me = ns.PlayerName()

    -- PUG: SR zo softres.it
    if ns.Pug and ns.Pug:Active() then
        local holders = ns.Pug:Holders(itemID)
        local names = {}
        for n in pairs(holders) do names[#names + 1] = FirstName(n) end
        if #names > 0 then
            table.sort(names)
            tt:AddLine(" ")
            tt:AddLine(yellow .. "GuildSR PUG|r  " .. white .. #names .. " SR|r " .. muted .. "(" .. table.concat(names, ", ", 1, math.min(#names, 5)) .. (#names > 5 and ", ..." or "") .. ")|r")
            tt:Show()
        end
        return
    end

    local st = ns:S()
    local raid = RaidFor(itemID)
    if raid then
        local holders = ns.Points.Holders(st, raid, itemID)
        local n, topName, topB = 0, nil, -1
        for name, b in pairs(holders) do
            n = n + 1
            if b > topB then topName, topB = name, b end
        end
        local myB = ns.Points.Get(st, me, raid.instance, itemID)
        local mine = holders[me] ~= nil
        if n == 0 and myB == 0 then
            tt:AddLine(" ")
            tt:AddLine(yellow .. "GuildSR|r  " .. muted .. "no SR yet  ·  " .. ns.Loot:InstanceName(raid.instance) .. " " .. date("%d.%m.", ns.RaidDate(raid) or 0) .. "|r")
            tt:Show()
            return
        end
        tt:AddLine(" ")
        tt:AddLine(yellow .. "GuildSR|r  " .. white .. n .. " SR|r  " .. muted .. "·  " .. ns.Loot:InstanceName(raid.instance) .. " " .. date("%d.%m.", ns.RaidDate(raid) or 0) .. "|r")
        if mine then
            tt:AddLine("Your SR  " .. green .. "+" .. myB .. " bonus|r")
        elseif myB > 0 then
            tt:AddLine("Your bonus  " .. green .. "+" .. myB .. "|r  " .. muted .. "(not reserved for this raid)|r")
        end
        if topName and topB > 0 then
            if mine and ns.SameName(topName, me) then
                if n > 1 then tt:AddLine(muted .. "You have the highest bonus.|r") end
            else
                tt:AddLine("Highest bonus  " .. white .. FirstName(topName) .. "|r " .. green .. "+" .. topB .. "|r")
            end
        end
        tt:Show()
        return
    end

    -- bez naplánovaného raidu: aspoň môj bonus, ak nejaký mám
    local p = st.players[me]
    if p and p.bonus then
        for inst, list in pairs(p.bonus) do
            local b = type(list) == "table" and list[itemID]
            if b and b > 0 then
                tt:AddLine(" ")
                tt:AddLine(yellow .. "GuildSR|r  Your bonus " .. green .. "+" .. b .. "|r  " .. muted .. "(" .. ns.Loot:InstanceName(inst) .. ")|r")
                tt:Show()
                return
            end
        end
    end
end

local function ItemID(tt)
    if not tt.GetItem then return nil end
    local _, link = tt:GetItem()
    return link and tonumber(link:match("item:(%d+)"))
end

local function OnItem(tt)
    if tt.gsrDone then return end
    local okI, id = pcall(ItemID, tt)
    if not okI or not id then return end
    tt.gsrDone = true
    local ok = pcall(Add, tt, id)
    if not ok then tt.gsrDone = nil end
end

local function Hook(tt)
    if not tt or tt.gsrHooked then return end
    tt.gsrHooked = true
    tt:HookScript("OnTooltipCleared", function(self) self.gsrDone = nil end)
    if not (TooltipDataProcessor and Enum and Enum.TooltipDataType) then
        tt:HookScript("OnTooltipSetItem", OnItem)
    end
end

ns:On("GSR_READY", function()
    for _, tt in ipairs({ GameTooltip, ItemRefTooltip }) do Hook(tt) end
    if TooltipDataProcessor and Enum and Enum.TooltipDataType and Enum.TooltipDataType.Item then
        TooltipDataProcessor.AddTooltipPostCall(Enum.TooltipDataType.Item, function(tt)
            if tt == GameTooltip or tt == ItemRefTooltip then OnItem(tt) end
        end)
    end
end)
