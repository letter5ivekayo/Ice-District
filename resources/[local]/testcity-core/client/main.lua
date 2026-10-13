local QBCore = exports['qb-core']:GetCoreObject()

RegisterNetEvent('testcity-core:client:spawnCar', function(model)
    local hash = joaat(model)
    if not IsModelInCdimage(hash) or not IsModelAVehicle(hash) then
        return QBCore.Functions.Notify('Invalid vehicle model', 'error')
    end
    RequestModel(hash)
    local timeout = GetGameTimer() + 5000
    while not HasModelLoaded(hash) and GetGameTimer() < timeout do Wait(0) end
    local ped = PlayerPedId()
    local c, h = GetEntityCoords(ped), GetEntityHeading(ped)
    local veh = CreateVehicle(hash, c.x, c.y, c.z, h, true, false)
    SetPedIntoVehicle(ped, veh, -1)
    SetModelAsNoLongerNeeded(hash)
end)

RegisterNetEvent('testcity-core:client:heal', function()
    local ped = PlayerPedId()
    SetEntityHealth(ped, GetEntityMaxHealth(ped))
    SetPedArmour(ped, 100)
    TriggerServerEvent('consumables:server:addHunger', 100)
    TriggerServerEvent('consumables:server:addThirst', 100)
    QBCore.Functions.Notify('Healed', 'success')
end)

RegisterNetEvent('testcity-core:client:tp', function(x, y, z)
    SetEntityCoords(PlayerPedId(), x + 0.0, y + 0.0, z + 0.0, false, false, false, false)
end)

RegisterNetEvent('testcity-core:client:coords', function()
    local ped = PlayerPedId()
    local c = GetEntityCoords(ped)
    local text = ('vector4(%.2f, %.2f, %.2f, %.2f)'):format(c.x, c.y, c.z, GetEntityHeading(ped))
    print(text)
    QBCore.Functions.Notify(text, 'primary', 8000)
end)

RegisterCommand('clothing', function()
    TriggerEvent('illenium-appearance:client:openClothingShop', true)
end, false)
