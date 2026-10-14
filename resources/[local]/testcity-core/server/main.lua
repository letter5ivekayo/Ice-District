local QBCore = exports['qb-core']:GetCoreObject()

local function isAllowed(src)
    return QBCore.Functions.HasPermission(src, Config.AllowedGroup)
end

QBCore.Commands.Add('tc_money', 'Give yourself cash (dev)', {
    { name = 'amount', help = 'Amount of cash' }
}, true, function(src, args)
    if not isAllowed(src) then return end
    local amount = math.min(tonumber(args[1]) or 0, Config.MaxMoney)
    if amount <= 0 then return end
    local player = QBCore.Functions.GetPlayer(src)
    if player then
        player.Functions.AddMoney('cash', amount, 'testcity-dev')
        TriggerClientEvent('QBCore:Notify', src, ('Added $%d'):format(amount), 'success')
    end
end, Config.AllowedGroup)

QBCore.Commands.Add('tc_car', 'Spawn a vehicle (dev)', {
    { name = 'model', help = 'Vehicle model name' }
}, true, function(src, args)
    if not isAllowed(src) then return end
    TriggerClientEvent('testcity-core:client:spawnCar', src, args[1] or 'adder')
end, Config.AllowedGroup)

QBCore.Commands.Add('tc_heal', 'Heal and refill needs (dev)', {}, false, function(src)
    if not isAllowed(src) then return end
    TriggerClientEvent('testcity-core:client:heal', src)
end, Config.AllowedGroup)

QBCore.Commands.Add('tc_tp', 'Teleport to coords (dev)', {
    { name = 'x', help = 'X' }, { name = 'y', help = 'Y' }, { name = 'z', help = 'Z' }
}, true, function(src, args)
    if not isAllowed(src) then return end
    local x, y, z = tonumber(args[1]), tonumber(args[2]), tonumber(args[3])
    if x and y and z then TriggerClientEvent('testcity-core:client:tp', src, x, y, z) end
end, Config.AllowedGroup)

QBCore.Commands.Add('tc_coords', 'Print current coords (dev)', {}, false, function(src)
    if not isAllowed(src) then return end
    TriggerClientEvent('testcity-core:client:coords', src)
end, Config.AllowedGroup)

QBCore.Commands.Add('tc_freecam', 'Toggle freecam (dev)', {}, false, function(src)
    if not isAllowed(src) then return end
    TriggerClientEvent('testcity-core:client:toggleFreecam', src)
end, Config.AllowedGroup)
