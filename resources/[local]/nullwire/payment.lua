local function count(item)
    if type(item) ~= 'table' or item.name ~= 'markedbills' then return 0 end
    local n = tonumber(item.amount)
    if n and n > 0 and n % 1 == 0 then return n end
    return 0
end

local function total(items)
    local sum = 0
    for _, item in pairs(items) do sum = sum + count(item) end
    return sum
end

exports('chargeAlias', function(src, price)
    local id = tonumber(src)
    if not id or price ~= 5 then return 'offline' end
    if GetResourceState('qb-core') ~= 'started' or GetResourceState('qb-inventory') ~= 'started' then return 'offline' end
    local player = exports['qb-core']:GetPlayer(id)
    if not player or type(player.PlayerData.items) ~= 'table' then return 'offline' end
    local items = player.PlayerData.items
    local balance = total(items)
    if balance < price then return 'funds' end

    -- Stage the entire deduction before committing the inventory once.
    local updated, remaining = {}, price
    local slots = {}
    for slot in pairs(items) do slots[#slots+1] = slot end
    table.sort(slots, function(a,b) return tonumber(a) < tonumber(b) end)
    for _,slot in ipairs(slots) do
        local item = items[slot]
        local value = count(item)
        if remaining == 0 or value == 0 then
            updated[slot] = item
        elseif value <= remaining then
            remaining = remaining - value
        else
            local copy = {}
            for k,v in pairs(item) do copy[k] = v end
            copy.amount = value - remaining
            updated[slot], remaining = copy, 0
        end
    end
    if remaining ~= 0 or total(updated) ~= balance - price then return 'offline' end
    exports['qb-inventory']:SetInventory(id, updated, 'nullwire-alias')
    local after = exports['qb-core']:GetPlayer(id)
    if not after or total(after.PlayerData.items) ~= balance - price then return 'offline' end
    TriggerClientEvent('qb-inventory:client:updateInventory', id)
    return 'paid'
end)
