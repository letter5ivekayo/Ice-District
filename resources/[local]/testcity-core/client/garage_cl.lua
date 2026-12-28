local QBCore = exports['qb-core']:GetCoreObject()

RegisterCommand('garage', function()
    QBCore.Functions.TriggerCallback('testcity-core:garage:list', function(cars)
        if #cars == 0 then return QBCore.Functions.Notify('No parked cars', 'error') end
        local menu = { { header = 'My Garage', isMenuHeader = true } }
        for _, car in ipairs(cars) do
            menu[#menu + 1] = {
                header = car.vehicle,
                txt = car.plate,
                params = { event = 'testcity-core:garage:spawn', args = { plate = car.plate } }
            }
        end
        exports['qb-menu']:openMenu(menu)
    end)
end, false)

AddEventHandler('testcity-core:garage:spawn', function(data)
    QBCore.Functions.TriggerCallback('testcity-core:garage:take', function(car)
        if not car then return QBCore.Functions.Notify('Car not available', 'error') end
        local ped = PlayerPedId()
        local c, h = GetEntityCoords(ped), GetEntityHeading(ped)
        QBCore.Functions.SpawnVehicle(car.vehicle, function(veh)
            QBCore.Functions.SetVehicleProperties(veh, json.decode(car.mods or '{}') or {})
            SetVehicleNumberPlateText(veh, car.plate)
            SetEntityHeading(veh, h)
            SetPedIntoVehicle(ped, veh, -1)
            TriggerEvent('vehiclekeys:client:SetOwner', car.plate)
        end, vector4(c.x, c.y, c.z, h), true)
    end, data.plate)
end)

RegisterCommand('park', function()
    local veh = GetVehiclePedIsIn(PlayerPedId(), false)
    if veh == 0 then return QBCore.Functions.Notify('Sit in your car first', 'error') end
    local plate = QBCore.Functions.GetPlate(veh)
    local mods = QBCore.Functions.GetVehicleProperties(veh)
    QBCore.Functions.TriggerCallback('testcity-core:garage:park', function(ok)
        if not ok then return QBCore.Functions.Notify('You do not own this car', 'error') end
        QBCore.Functions.DeleteVehicle(veh)
        QBCore.Functions.Notify('Car parked', 'success')
    end, plate, mods)
end, false)
