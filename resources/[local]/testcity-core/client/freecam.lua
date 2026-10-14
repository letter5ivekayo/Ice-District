local QBCore = exports['qb-core']:GetCoreObject()

local FreeCam = { active = false, cam = nil, speed = 8.0 }
local saved = {}

local function rotToDir(rot)
    local z, x = math.rad(rot.z), math.rad(rot.x)
    local c = math.abs(math.cos(x))
    return vector3(-math.sin(z) * c, math.cos(z) * c, math.sin(x))
end

local function stopFreecam()
    if not FreeCam.active then return end
    FreeCam.active = false
    RenderScriptCams(false, false, 0, true, false)
    if FreeCam.cam then
        DestroyCam(FreeCam.cam, false)
        FreeCam.cam = nil
    end
    ClearFocus()
    FreezeEntityPosition(PlayerPedId(), false)
    if saved.veh and DoesEntityExist(saved.veh) then FreezeEntityPosition(saved.veh, false) end
    SetPlayerInvincible(PlayerId(), saved.invincible or false)
    saved = {}
end

local function startFreecam()
    local ped = PlayerPedId()
    saved.invincible = GetPlayerInvincible(PlayerId())

    -- Hold the character (and car) completely in place
    local veh = GetVehiclePedIsIn(ped, false)
    if veh ~= 0 then
        saved.veh = veh
        FreezeEntityPosition(veh, true)
    end
    FreezeEntityPosition(ped, true)
    SetPlayerInvincible(PlayerId(), true)

    local pos = GetGameplayCamCoord()
    local rot = GetGameplayCamRot(2)
    local cam = CreateCam('DEFAULT_SCRIPTED_CAMERA', true)
    SetCamCoord(cam, pos.x, pos.y, pos.z)
    SetCamRot(cam, rot.x, 0.0, rot.z, 2)
    SetCamFov(cam, 60.0)
    SetCamActive(cam, true)
    RenderScriptCams(true, false, 0, true, false)
    FreeCam.cam, FreeCam.active = cam, true

    CreateThread(function()
        local yaw, pitch = rot.z, rot.x
        while FreeCam.active do
            DisableAllControlActions(0)   -- nothing reaches the character

            -- Look
            yaw = yaw - GetDisabledControlNormal(0, 1) * 8.0
            pitch = math.max(-89.0, math.min(89.0, pitch - GetDisabledControlNormal(0, 2) * 8.0))

            -- Scroll wheel changes base speed
            if IsDisabledControlJustPressed(0, 241) then FreeCam.speed = math.min(60.0, FreeCam.speed * 1.25) end
            if IsDisabledControlJustPressed(0, 242) then FreeCam.speed = math.max(1.0, FreeCam.speed * 0.8) end

            local dir = rotToDir(vector3(pitch, 0.0, yaw))
            local right = vector3(math.cos(math.rad(yaw)), math.sin(math.rad(yaw)), 0.0)
            local move = vector3(0.0, 0.0, 0.0)
            if IsDisabledControlPressed(0, 32) then move = move + dir end                        -- W
            if IsDisabledControlPressed(0, 33) then move = move - dir end                        -- S
            if IsDisabledControlPressed(0, 35) then move = move + right end                      -- D
            if IsDisabledControlPressed(0, 34) then move = move - right end                      -- A
            if IsDisabledControlPressed(0, 22) then move = move + vector3(0.0, 0.0, 1.0) end     -- Space
            if IsDisabledControlPressed(0, 36) then move = move - vector3(0.0, 0.0, 1.0) end     -- Ctrl

            local mult = 1.0
            if IsDisabledControlPressed(0, 21) then mult = 4.0 end    -- Shift = fast
            if IsDisabledControlPressed(0, 19) then mult = 0.25 end   -- Alt = slow

            pos = pos + move * FreeCam.speed * mult * GetFrameTime()
            SetCamCoord(cam, pos.x, pos.y, pos.z)
            SetCamRot(cam, pitch, 0.0, yaw, 2)
            SetFocusPosAndVel(pos.x, pos.y, pos.z, 0.0, 0.0, 0.0)   -- keeps the world streaming where the camera is

            if IsEntityDead(PlayerPedId()) then
                stopFreecam()
                break
            end
            Wait(0)
        end
    end)
end

RegisterNetEvent('testcity-core:client:toggleFreecam', function()
    if FreeCam.active then
        stopFreecam()
        QBCore.Functions.Notify('Freecam off', 'primary')
    else
        startFreecam()
        QBCore.Functions.Notify('Freecam on - WASD move, Space/Ctrl up/down, Shift fast, Alt slow, scroll = speed', 'success', 7000)
    end
end)

-- Key (F6) goes through the server command so the permission check still applies
RegisterCommand('tc_freecamkey', function() ExecuteCommand('tc_freecam') end, false)
RegisterKeyMapping('tc_freecamkey', 'Toggle freecam (dev)', 'keyboard', 'F6')

-- Never leave the player frozen if the resource restarts
AddEventHandler('onResourceStop', function(res)
    if res == GetCurrentResourceName() then stopFreecam() end
end)

RegisterCommand('freecam', function()
    TriggerEvent('testcity-core:client:toggleFreecam')
end, false)
