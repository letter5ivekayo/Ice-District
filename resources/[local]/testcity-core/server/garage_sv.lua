local QBCore = exports['qb-core']:GetCoreObject()

local function allowedPlayer(src)
    if not QBCore.Functions.HasPermission(src, Config.AllowedGroup) then return nil end
    return QBCore.Functions.GetPlayer(src)
end

-- List the caller's parked cars
QBCore.Functions.CreateCallback('testcity-core:garage:list', function(src, cb)
    local player = allowedPlayer(src)
    if not player then return cb({}) end
    cb(exports.oxmysql:query_async(
        'SELECT vehicle, plate FROM player_vehicles WHERE citizenid = ? AND state = 1',
        { player.PlayerData.citizenid }) or {})
end)

-- Mark a parked car as out, only if the caller owns it
QBCore.Functions.CreateCallback('testcity-core:garage:take', function(src, cb, plate)
    local player = allowedPlayer(src)
    if not player then return cb(nil) end
    local row = exports.oxmysql:single_async(
        'SELECT vehicle, plate, mods FROM player_vehicles WHERE plate = ? AND citizenid = ? AND state = 1',
        { plate, player.PlayerData.citizenid })
    if not row then return cb(nil) end
    local changed = exports.oxmysql:update_async(
        'UPDATE player_vehicles SET state = 0 WHERE plate = ? AND state = 1', { plate })
    cb(changed == 1 and row or nil)
end)

-- Park a car the caller owns and save its mods
QBCore.Functions.CreateCallback('testcity-core:garage:park', function(src, cb, plate, mods)
    local player = allowedPlayer(src)
    if not player then return cb(false) end
    local changed = exports.oxmysql:update_async(
        'UPDATE player_vehicles SET state = 1, mods = ? WHERE plate = ? AND citizenid = ?',
        { json.encode(mods), plate, player.PlayerData.citizenid })
    cb((changed or 0) > 0)
end)
