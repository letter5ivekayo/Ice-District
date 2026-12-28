local QBCore = exports['qb-core']:GetCoreObject()

local GARAGE = 'pillboxgarage' -- where the given car is stored

local function makePlate()
    local plate
    repeat
        plate = ('TC%06d'):format(math.random(0, 999999))
    until not exports.oxmysql:scalar_async('SELECT plate FROM player_vehicles WHERE plate = ?', { plate })
    return plate
end

QBCore.Commands.Add('givecar', 'Give a player an owned vehicle (dev)', {
    { name = 'id', help = 'Player server ID' },
    { name = 'model', help = 'Vehicle model name' }
}, true, function(src, args)
    if not QBCore.Functions.HasPermission(src, Config.AllowedGroup) then return end

    local player = QBCore.Functions.GetPlayer(tonumber(args[1]))
    if not player then
        return TriggerClientEvent('QBCore:Notify', src, 'Player not found', 'error')
    end

    local model = (args[2] or ''):lower()
    if not QBCore.Shared.Vehicles[model] then
        return TriggerClientEvent('QBCore:Notify', src, 'Unknown vehicle model', 'error')
    end

    local plate = makePlate()
    exports.oxmysql:insert_async(
        'INSERT INTO player_vehicles (license, citizenid, vehicle, hash, mods, plate, garage, state) VALUES (?, ?, ?, ?, ?, ?, ?, ?)',
        { player.PlayerData.license, player.PlayerData.citizenid, model, GetHashKey(model), '{}', plate, GARAGE, 1 }
    )

    TriggerClientEvent('QBCore:Notify', src, ('Gave %s (%s)'):format(model, plate), 'success')
    TriggerClientEvent('QBCore:Notify', player.PlayerData.source, ('A %s is waiting at Pillbox Garage'):format(model), 'success')
end, Config.AllowedGroup)
