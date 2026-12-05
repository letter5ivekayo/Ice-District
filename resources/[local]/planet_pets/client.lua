local config = {
    orbitRadius = 0.22,    -- distance from the head centre, in metres
    orbitUp = 0.04,        -- height above the head bone, in metres
    orbitPeriodMs = 10000,  -- time for one full lap
    orbitDirection = 1,    -- 1 = counter-clockwise from above, -1 = clockwise
    bobAmplitude = 0.015,
    bobPeriodMs = 3200,
    faceYawOffset = 0.0,   -- 0 = face looks outward, 90 = face looks along its path
    visibleRange = 25.0,
    pollMs = 300,
}

local model = joaat('meshy_hover_planet')
local stateKey = 'meshy_hover_planet:enabled'
local headBone = 31086 -- SKEL_Head
local objects = {}
local targets = {}
local modelHeld = false
local requestStarted = nil
local retryAt = 0

local function removePet(id)
    local object = objects[id]
    if object and DoesEntityExist(object) then DeleteEntity(object) end
    objects[id] = nil
end

local function petPose(ped, id)
    local now = GetGameTimer() + id * 97
    local angle = config.orbitDirection * 2 * math.pi * ((now % config.orbitPeriodMs) / config.orbitPeriodMs)
    local bob = math.sin(2 * math.pi * ((now % config.bobPeriodMs) / config.bobPeriodMs)) * config.bobAmplitude
    local head = GetPedBoneCoords(ped, headBone, 0.0, 0.0, 0.0)
    local shift = GetOffsetFromEntityInWorldCoords(ped, math.cos(angle) * config.orbitRadius, math.sin(angle) * config.orbitRadius, 0.0) - GetEntityCoords(ped)
    local heading = GetEntityHeading(ped) + math.deg(angle) - 90.0 + config.faceYawOffset
    return head.x + shift.x, head.y + shift.y, head.z + config.orbitUp + bob, heading
end

CreateThread(function()
    while true do
        local updated = {}
        local origin = GetEntityCoords(PlayerPedId())
        for _, idx in ipairs(GetActivePlayers()) do
            local id = GetPlayerServerId(idx)
            local ped = GetPlayerPed(idx)
            if id > 0 and ped ~= 0 and DoesEntityExist(ped) and not IsEntityDead(ped)
               and not IsPedInAnyVehicle(ped, false) and IsEntityVisible(ped)
               and #(origin - GetEntityCoords(ped)) <= config.visibleRange
               and Player(id).state[stateKey] == true then
                updated[id] = ped
            end
        end
        targets = updated
        Wait(config.pollMs)
    end
end)

CreateThread(function()
    while true do
        if next(targets) == nil then
            for id in pairs(objects) do removePet(id) end
            if modelHeld then SetModelAsNoLongerNeeded(model) end
            modelHeld, requestStarted, retryAt = false, nil, 0
            Wait(config.pollMs)
        else
            local now = GetGameTimer()
            if not modelHeld and now >= retryAt then
                if IsModelInCdimage(model) and IsModelValid(model) then
                    RequestModel(model)
                    modelHeld, requestStarted = true, now
                else
                    print('[planet_pets] Prop is not mounted; check the stream folder and manifest.')
                    retryAt = now + 10000
                end
            end
            if modelHeld and HasModelLoaded(model) then
                for id in pairs(objects) do
                    if not targets[id] then removePet(id) end
                end
                for id, ped in pairs(targets) do
                    if DoesEntityExist(ped) and not IsEntityDead(ped) and not IsPedInAnyVehicle(ped, false) then
                        local x, y, z, heading = petPose(ped, id)
                        local object = objects[id]
                        if not object or not DoesEntityExist(object) then
                            object = CreateObjectNoOffset(model, x, y, z, false, false, false)
                            if object ~= 0 then
                                objects[id] = object
                                SetEntityAsMissionEntity(object, true, false)
                                SetEntityCollision(object, false, false)
                                FreezeEntityPosition(object, true)
                            end
                        end
                        if object and object ~= 0 and DoesEntityExist(object) then
                            SetEntityCoordsNoOffset(object, x, y, z, false, false, false)
                            SetEntityHeading(object, heading)
                        end
                    else
                        removePet(id)
                    end
                end
                Wait(0)
            else
                if modelHeld and now - requestStarted > 5000 then
                    SetModelAsNoLongerNeeded(model)
                    modelHeld, requestStarted, retryAt = false, nil, now + 5000
                end
                Wait(100)
            end
        end
    end
end)

AddEventHandler('onClientResourceStop', function(resource)
    if resource ~= GetCurrentResourceName() then return end
    for id in pairs(objects) do removePet(id) end
    if modelHeld then SetModelAsNoLongerNeeded(model) end
end)
